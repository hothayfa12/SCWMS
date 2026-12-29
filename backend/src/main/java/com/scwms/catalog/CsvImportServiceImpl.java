package com.scwms.catalog;

import com.scwms.catalog.dto.CatalogRequests.ProductWrite;
import com.scwms.security.Actor;
import com.scwms.common.*;
import com.scwms.common.domain.Role;
import org.apache.commons.csv.*;
import org.slf4j.LoggerFactory;
import org.springframework.stereotype.Service;
import org.springframework.web.multipart.MultipartFile;
import java.io.*;
import java.nio.charset.StandardCharsets;
import java.time.Instant;
import java.util.*;
import static com.scwms.common.Api.*;

@Service("csvImportService")
public class CsvImportServiceImpl implements CsvImportService {
    private static final org.slf4j.Logger LOG = LoggerFactory.getLogger(CsvImportService.class);
    private static final int MAX_ROWS = 1000;
    private static final List<String> REQUIRED_HEADERS = List.of("sku", "name", "categoryId", "unitId", "salePrice", "status");
    private static final String TEMPLATE = "sku,name,categoryId,unitId,salePrice,currency,lowStockThreshold,status,description\r\n";
    private final CatalogService catalog;
    private final Actor actor;
    private final ImportJobHistory history;

    public CsvImportServiceImpl(CatalogService catalog, Actor actor, ImportJobHistory history) {
        this.catalog = catalog;
        this.actor = actor;
        this.history = history;
    }

    @Override public byte[] template() {
        actor.require(Role.PO);
        return TEMPLATE.getBytes(StandardCharsets.UTF_8);
    }

    // Advisory, read-only preview: no product writes, audit events or import history.
    @Override public Map<String,Object> preview(MultipartFile file) {
        actor.require(Role.PO);
        if (file.isEmpty()) throw ApiException.bad("CSV file required");
        List<CSVRecord> rows = readRows(file);
        var previewRows = new ArrayList<Map<String,Object>>();
        var errors = new ArrayList<Map<String,Object>>();
        var seenSkus = new HashSet<String>();
        int validCount = 0;
        for (var r : rows) {
            long rowNumber = r.getRecordNumber()+1;
            // Raw CSV values for display; optional empty fields are null.
            var previewRow = m("row", rowNumber,
                    "sku", optionalField(r,"sku"), "name", optionalField(r,"name"),
                    "categoryId", optionalField(r,"categoryId"), "unitId", optionalField(r,"unitId"),
                    "salePrice", optionalField(r,"salePrice"), "status", optionalField(r,"status"),
                    "currency", optionalField(r,"currency"), "lowStockThreshold", optionalField(r,"lowStockThreshold"),
                    "description", optionalField(r,"description"), "valid", false);
            try {
                ProductWrite request = toProductWrite(r);
                catalog.validateNewProduct(request);
                // Only rows passing validation reserve a SKU in this preview.
                String sku = request.sku().strip().toLowerCase(Locale.ROOT);
                if (!seenSkus.add(sku))
                    throw ApiException.conflict("DUPLICATE_SKU", "Duplicate SKU inside CSV file");
                previewRow.put("valid", true);
                validCount++;
            } catch (ApiException ex) {
                // Authentication/authorization failures must not become row-level errors.
                if (ex.status()==401 || ex.status()==403) throw ex;
                errors.add(m("row", rowNumber, "code", ex.code(), "message", ex.getMessage()));
            } catch (IllegalArgumentException ex) {
                errors.add(m("row", rowNumber, "code", "VALIDATION_ERROR", "message", "Invalid row"));
            }
            previewRows.add(previewRow);
        }
        return m("totalCount", rows.size(), "validCount", validCount,
                "rejectedCount", errors.size(), "rows", previewRows, "errors", errors);
    }

    // Partial success by design. Each row is committed in its own CatalogService transaction.
    @Override public Map<String,Object> importFile(MultipartFile file) {
        actor.require(Role.PO);
        Long uploadedBy = actor.id();
        Instant startedAt = Instant.now();
        String fileName = safeFileName(file.getOriginalFilename());
        int imported = 0;
        int rowCount = 0;
        var errors = new ArrayList<Map<String,Object>>();
        String status = "FAILED";
        try {
            if (file.isEmpty()) throw ApiException.bad("CSV file required");
            List<CSVRecord> rows = readRows(file);
            rowCount = rows.size();
            for (var r : rows) {
                try {
                    catalog.save(null, toProductWrite(r));
                    imported++;
                } catch (ApiException ex) {
                    errors.add(m("row", r.getRecordNumber()+1, "code", ex.code(), "message", ex.getMessage()));
                } catch (org.springframework.dao.DataIntegrityViolationException ex) {
                    errors.add(m("row", r.getRecordNumber()+1, "code", "DUPLICATE_OR_LINKED_RECORD", "message", "Duplicate SKU or invalid reference"));
                } catch (IllegalArgumentException ex) {
                    errors.add(m("row", r.getRecordNumber()+1, "code", "VALIDATION_ERROR", "message", "Invalid row"));
                }
            }
            status = errors.isEmpty() ? "COMPLETED" : "COMPLETED_WITH_ERRORS";
            // Existing public API contract remains unchanged.
            return m("importedCount", imported, "rejectedCount", errors.size(), "errors", errors);
        } catch (ApiException ex) {
            // File-level error: row 1 denotes the header/file, not a rejected product.
            errors.add(m("row", 1L, "code", ex.code(), "message", ex.getMessage()));
            throw ex;
        } catch (RuntimeException ex) {
            // Preserve the original exception and committed rows; no blind retries.
            errors.add(m("row", 1L, "code", "IMPORT_FAILED", "message", "Import interrupted; review committed products"));
            throw ex;
        } finally {
            // History is supplementary. MongoDB failure must not turn a committed SQL import into a failed API response.
            try {
                int failedRows = "FAILED".equals(status) ? Math.max(0, rowCount - imported) : errors.size();
                history.record(fileName, uploadedBy, status, rowCount, imported, failedRows, errors, startedAt, Instant.now());
            } catch (RuntimeException ex) {
                LOG.warn("CSV import history could not be saved (employee {}, status {}): {}", uploadedBy, status, ex.getClass().getSimpleName());
            }
        }
    }

    private List<CSVRecord> readRows(MultipartFile file) {
        // Ignore an optional UTF-8 BOM, typically emitted by Excel, before reading headers.
        try (var reader = new BufferedReader(new InputStreamReader(file.getInputStream(), StandardCharsets.UTF_8))) {
            reader.mark(1);
            if (reader.read() != '\uFEFF') reader.reset();
            try (var parser = CSVFormat.DEFAULT.builder().setHeader().setSkipHeaderRecord(true).setIgnoreEmptyLines(true).get().parse(reader)) {
                if (!parser.getHeaderMap().keySet().containsAll(REQUIRED_HEADERS)) throw ApiException.bad("Required CSV headers missing");
                var rows = new ArrayList<CSVRecord>();
                for (var row : parser) {
                    if (rows.size() == MAX_ROWS) throw ApiException.bad("Maximum 1000 rows");
                    rows.add(row);
                }
                return rows;
            }
        } catch (IOException | UncheckedIOException | IllegalArgumentException ex) {
            throw ApiException.bad("Invalid CSV");
        }
    }

    private ProductWrite toProductWrite(CSVRecord r) {
        return new ProductWrite(r.get("sku"), r.get("name"), r.get("categoryId"), r.get("unitId"), r.get("salePrice"), r.get("status"), optionalField(r,"lowStockThreshold"), optionalField(r,"description"), optionalField(r,"currency"), null);
    }

    private String optionalField(CSVRecord r, String name) {
        return r.isMapped(name) && r.isSet(name) && !r.get(name).isBlank() ? r.get(name) : null;
    }

    private String safeFileName(String name) {
        if (name == null) return "products.csv";
        name = name.replace('\\', '/');
        name = name.substring(name.lastIndexOf('/') + 1).replaceAll("[\\p{Cntrl}]", "").strip();
        if (name.isEmpty()) return "products.csv";
        int length = Math.min(200, name.codePointCount(0, name.length()));
        return name.substring(0, name.offsetByCodePoints(0, length));
    }
}
