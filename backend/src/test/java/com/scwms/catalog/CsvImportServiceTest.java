package com.scwms.catalog;

import com.scwms.catalog.dto.CatalogRequests.ProductWrite;
import com.scwms.common.ApiException;
import com.scwms.common.domain.Role;
import com.scwms.security.Actor;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.dao.DataIntegrityViolationException;
import org.springframework.mock.web.MockMultipartFile;

import java.nio.charset.StandardCharsets;
import java.time.Instant;
import java.util.List;
import java.util.Map;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.ArgumentMatchers.*;
import static org.mockito.Mockito.*;

class CsvImportServiceTest {
    private static final String HEADER = "sku,name,categoryId,unitId,salePrice,status\n";
    private static final String VALID = "TEST-01,USB Cable,1,1,5.50,ACTIVE\n";
    private CatalogService catalog;
    private Actor actor;
    private ImportJobHistory history;
    private CsvImportService service;

    @BeforeEach
    void setUp() {
        catalog = mock(CatalogService.class);
        actor = mock(Actor.class);
        history = mock(ImportJobHistory.class);
        when(actor.id()).thenReturn(2L);
        service = new CsvImportServiceImpl(catalog, actor, history);
    }

    private MockMultipartFile file(String content) {
        return new MockMultipartFile("file", "products.csv", "text/csv", content.getBytes(StandardCharsets.UTF_8));
    }

    private void recorded(String status, int rows, int created, int failed) {
        verify(history).record(eq("products.csv"), eq(2L), eq(status), eq(rows), eq(created), eq(failed),
                anyList(), any(Instant.class), any(Instant.class));
    }

    @Test
    void importsValidRowAndKeepsOriginalResponseContract() {
        var result = service.importFile(file(HEADER + VALID));
        assertEquals(Map.of("importedCount", 1, "rejectedCount", 0, "errors", List.of()), result);
        verify(actor).require(Role.PO);
        verify(catalog).save(null, new ProductWrite("TEST-01", "USB Cable", "1", "1", "5.50", "ACTIVE", null, null, null, null));
        recorded("COMPLETED", 1, 1, 0);
    }

    @Test
    void acceptsExcelBomAndQuotedUnicodeFields() {
        var result = service.importFile(file("\uFEFF" + HEADER + "T-01,\"كابل, USB\",1,1,5,ACTIVE\n"));
        assertEquals(1, result.get("importedCount"));
        verify(catalog).save(null, new ProductWrite("T-01", "كابل, USB", "1", "1", "5", "ACTIVE", null, null, null, null));
    }

    @Test
    void preservesOptionalFields() {
        var result = service.importFile(file("sku,name,categoryId,unitId,salePrice,status,currency,lowStockThreshold,description\n"
                + "T-01,Item,1,1,5,ACTIVE,USD,4,\"Text, description\"\n"));
        assertEquals(1, result.get("importedCount"));
        verify(catalog).save(null, new ProductWrite("T-01", "Item", "1", "1", "5", "ACTIVE", "4", "Text, description", "USD", null));
    }

    @Test
    void partialSuccessContinuesAfterValidationAndDuplicateErrors() {
        when(catalog.save(isNull(), any(ProductWrite.class))).thenAnswer(invocation -> {
            ProductWrite row = invocation.getArgument(1);
            if (row.sku().equals("BAD")) throw ApiException.bad("Invalid decimal value");
            if (row.sku().equals("DUP")) throw new DataIntegrityViolationException("duplicate");
            return Map.of();
        });
        var result = service.importFile(file(HEADER + "BAD,Item,1,1,abc,ACTIVE\nDUP,Item,1,1,5,ACTIVE\n" + VALID));
        assertEquals(1, result.get("importedCount"));
        assertEquals(2, result.get("rejectedCount"));
        assertEquals(List.of(
                Map.of("row", 2L, "code", "VALIDATION_ERROR", "message", "Invalid decimal value"),
                Map.of("row", 3L, "code", "DUPLICATE_OR_LINKED_RECORD", "message", "Duplicate SKU or invalid reference")
        ), result.get("errors"));
        verify(catalog, times(3)).save(isNull(), any(ProductWrite.class));
        recorded("COMPLETED_WITH_ERRORS", 3, 1, 2);
    }

    @Test
    void rejectsMissingHeadersBeforeAnyWrite() {
        var ex = assertThrows(ApiException.class, () -> service.importFile(file("sku,name\n1,Item\n")));
        assertEquals(400, ex.status());
        assertEquals("Required CSV headers missing", ex.getMessage());
        verifyNoInteractions(catalog);
        recorded("FAILED", 0, 0, 0);
    }

    @Test
    void rejectsEmptyUpload() {
        assertEquals("CSV file required", assertThrows(ApiException.class, () -> service.importFile(file(""))).getMessage());
        verifyNoInteractions(catalog);
        recorded("FAILED", 0, 0, 0);
    }

    @Test
    void rejectsMalformedCsvBeforeAnyWrite() {
        var ex = assertThrows(ApiException.class, () -> service.importFile(file(HEADER + VALID + "BROKEN,\"unterminated")));
        assertEquals(400, ex.status());
        verifyNoInteractions(catalog);
        recorded("FAILED", 0, 0, 0);
    }

    @Test
    void rejectsMoreThan1000RowsBeforeAnyWrite() {
        var ex = assertThrows(ApiException.class, () -> service.importFile(file(HEADER + VALID.repeat(1001))));
        assertEquals("Maximum 1000 rows", ex.getMessage());
        verifyNoInteractions(catalog);
        recorded("FAILED", 0, 0, 0);
    }

    @Test
    void acceptsExactly1000Rows() {
        var result = service.importFile(file(HEADER + VALID.repeat(1000)));
        assertEquals(1000, result.get("importedCount"));
        verify(catalog, times(1000)).save(isNull(), any(ProductWrite.class));
        recorded("COMPLETED", 1000, 1000, 0);
    }

    @Test
    void rejectsUnauthorizedImportWithoutHistoryOrWrites() {
        doThrow(ApiException.forbidden()).when(actor).require(Role.PO);
        assertEquals(403, assertThrows(ApiException.class, () -> service.importFile(file(HEADER + VALID))).status());
        verifyNoInteractions(catalog, history);
    }

    @Test
    void historyFailureDoesNotChangeCommittedImportResult() {
        doThrow(new IllegalStateException("Mongo unavailable")).when(history).record(anyString(), anyLong(), anyString(), anyInt(), anyInt(), anyInt(), anyList(), any(), any());
        assertEquals(1, service.importFile(file(HEADER + VALID)).get("importedCount"));
        verify(catalog).save(isNull(), any(ProductWrite.class));
    }

    @Test
    void unexpectedSqlFailureKeepsOriginalExceptionAndRecordsPartialProgress() {
        when(catalog.save(isNull(), any(ProductWrite.class))).thenReturn(Map.of()).thenThrow(new IllegalStateException("database unavailable"));
        assertThrows(IllegalStateException.class, () -> service.importFile(file(HEADER + VALID.repeat(2))));
        recorded("FAILED", 2, 1, 1);
    }

    @Test
    void templateHasExpectedHeadersAndRequiresProcurementRole() {
        var csv = new String(service.template(), StandardCharsets.UTF_8);
        assertEquals("sku,name,categoryId,unitId,salePrice,currency,lowStockThreshold,status,description\r\n", csv);
        verify(actor).require(Role.PO);
        doThrow(ApiException.forbidden()).when(actor).require(Role.PO);
        assertEquals(403, assertThrows(ApiException.class, service::template).status());
    }

    @Test
    void historyKeepsOnlySafeFileName() {
        var upload = new MockMultipartFile("file", "C:\\fakepath\\products.csv", "text/csv", (HEADER + VALID).getBytes(StandardCharsets.UTF_8));
        service.importFile(upload);
        recorded("COMPLETED", 1, 1, 0);
    }

    @Test
    void previewReturnsValidAndRejectedRowsWithoutAnyWrites() {
        doThrow(ApiException.conflict("DUPLICATE_SKU", "SKU already exists"))
                .when(catalog).validateNewProduct(argThat(r -> r != null && "EXISTING".equals(r.sku())));
        doThrow(ApiException.bad("Invalid decimal value"))
                .when(catalog).validateNewProduct(argThat(r -> r != null && "BAD".equals(r.sku())));
        var result = service.preview(file(HEADER + VALID
                + "EXISTING,Existing,1,1,5,ACTIVE\nBAD,Invalid,1,1,abc,ACTIVE\n"));
        assertEquals(3, result.get("totalCount"));
        assertEquals(1, result.get("validCount"));
        assertEquals(2, result.get("rejectedCount"));
        var rows = (List<?>) result.get("rows");
        assertEquals(true, ((Map<?,?>) rows.get(0)).get("valid"));
        assertEquals("TEST-01", ((Map<?,?>) rows.get(0)).get("sku"));
        assertEquals("5.50", ((Map<?,?>) rows.get(0)).get("salePrice"));
        assertNull(((Map<?,?>) rows.get(0)).get("currency"));
        assertEquals(false, ((Map<?,?>) rows.get(1)).get("valid"));
        assertEquals(List.of(
                Map.of("row", 3L, "code", "DUPLICATE_SKU", "message", "SKU already exists"),
                Map.of("row", 4L, "code", "VALIDATION_ERROR", "message", "Invalid decimal value")
        ), result.get("errors"));
        verify(catalog, times(3)).validateNewProduct(any(ProductWrite.class));
        verify(catalog, never()).save(any(), any());
        verifyNoInteractions(history);
    }

    @Test
    void previewDetectsRepeatedSkuAfterTrimmingAndCaseNormalization() {
        var result = service.preview(file(HEADER + VALID + " test-01 ,Duplicate,1,1,5,ACTIVE\n"));
        assertEquals(1, result.get("validCount"));
        assertEquals(1, result.get("rejectedCount"));
        assertEquals(List.of(Map.of("row", 3L, "code", "DUPLICATE_SKU", "message", "Duplicate SKU inside CSV file")), result.get("errors"));
        verify(catalog, never()).save(any(), any());
        verifyNoInteractions(history);
    }

    @Test
    void rejectedRowDoesNotReserveSkuInPreview() {
        doThrow(ApiException.bad("Invalid decimal value"))
                .when(catalog).validateNewProduct(argThat(r -> r != null && "abc".equals(r.salePrice())));
        var result = service.preview(file(HEADER + "TEST-01,Invalid,1,1,abc,ACTIVE\n" + VALID));
        assertEquals(1, result.get("validCount"));
        assertEquals(1, result.get("rejectedCount"));
        assertEquals(true, ((Map<?,?>)((List<?>)result.get("rows")).get(1)).get("valid"));
        verify(catalog, never()).save(any(), any());
        verifyNoInteractions(history);
    }

    @Test
    void previewAcceptsBomAndHandlesShortRows() {
        var result = service.preview(file("\uFEFF" + HEADER + VALID + "SHORT,Missing fields\n"));
        assertEquals(2, result.get("totalCount"));
        assertEquals(1, result.get("validCount"));
        assertEquals(1, result.get("rejectedCount"));
        verify(catalog, times(1)).validateNewProduct(any());
        verify(catalog, never()).save(any(), any());
        verifyNoInteractions(history);
    }

    @Test
    void previewRejectsInvalidFilesBeforeValidationOrHistory() {
        assertEquals(400, assertThrows(ApiException.class, () -> service.preview(file(""))).status());
        assertEquals(400, assertThrows(ApiException.class, () -> service.preview(file("sku,name\n1,Item\n"))).status());
        assertEquals(400, assertThrows(ApiException.class, () -> service.preview(file(HEADER + VALID + "BROKEN,\"unterminated"))).status());
        assertEquals("Maximum 1000 rows", assertThrows(ApiException.class, () -> service.preview(file(HEADER + VALID.repeat(1001)))).getMessage());
        verifyNoInteractions(catalog, history);
    }

    @Test
    void previewRejectsUnauthorizedRequests() {
        doThrow(ApiException.forbidden()).when(actor).require(Role.PO);
        assertEquals(403, assertThrows(ApiException.class, () -> service.preview(file(HEADER + VALID))).status());
        verifyNoInteractions(catalog, history);
    }

    @Test
    void confirmationUsesExistingImportAndRechecksDatabaseConflicts() {
        assertEquals(1, service.preview(file(HEADER + VALID)).get("validCount"));
        verifyNoInteractions(history);
        when(catalog.save(isNull(), any(ProductWrite.class))).thenThrow(new DataIntegrityViolationException("duplicate appeared after preview"));
        var result = service.importFile(file(HEADER + VALID));
        assertEquals(0, result.get("importedCount"));
        assertEquals(1, result.get("rejectedCount"));
        recorded("COMPLETED_WITH_ERRORS", 1, 0, 1);
    }
}
