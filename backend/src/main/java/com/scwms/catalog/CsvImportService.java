package com.scwms.catalog;

import com.scwms.catalog.dto.CatalogRequests.ProductWrite;
import com.scwms.security.Actor;
import com.scwms.common.*;
import com.scwms.common.domain.Role;
import org.apache.commons.csv.*;
import org.springframework.stereotype.Service;
import org.springframework.web.multipart.MultipartFile;
import java.io.*;
import java.nio.charset.StandardCharsets;
import java.util.*;
import static com.scwms.common.Api.*;
@Service
public class CsvImportService {
    private final CatalogService catalog;
    private final Actor actor;
    public CsvImportService(CatalogService catalog,Actor actor) {
        this.catalog=catalog;
        this.actor=actor;
    }
    // Partial success by design. Each row is committed in its own CatalogService transaction.
    public Map<String,Object> importFile(MultipartFile file) {
        actor.require(Role.PO);
        if(file.isEmpty())throw ApiException.bad("CSV file required");
        List<CSVRecord> rows;
        try(var reader=new InputStreamReader(file.getInputStream(),StandardCharsets.UTF_8);var parser=CSVFormat.DEFAULT.builder().setHeader().setSkipHeaderRecord(true).setIgnoreEmptyLines(true).get().parse(reader)) {
            if(!parser.getHeaderMap().keySet().containsAll(Set.of("sku","name","categoryId","unitId","salePrice","status")))throw ApiException.bad("Required CSV headers missing");
            rows=parser.getRecords();
            if(rows.size()>1000)throw ApiException.bad("Maximum 1000 rows");
        }
        catch(IOException|IllegalArgumentException e) {
            throw ApiException.bad("Invalid CSV");
        }
        int imported=0;
        var errors=new ArrayList<Map<String,Object>>();
        for(var r:rows) {
            try {
                catalog.save(null,new ProductWrite(r.get("sku"),r.get("name"),r.get("categoryId"),r.get("unitId"),r.get("salePrice"),r.get("status"),optionalField(r,"lowStockThreshold"),optionalField(r,"description"),optionalField(r,"currency"),null));
                imported++;
            }
            catch(ApiException ex) {
                errors.add(m("row",r.getRecordNumber()+1,"code",ex.code(),"message",ex.getMessage()));
            }
            catch(org.springframework.dao.DataIntegrityViolationException ex) {
                errors.add(m("row",r.getRecordNumber()+1,"code","DUPLICATE_OR_LINKED_RECORD","message","Duplicate SKU or invalid reference"));
            }
            catch(IllegalArgumentException ex) {
                errors.add(m("row",r.getRecordNumber()+1,"code","VALIDATION_ERROR","message","Invalid row"));
            }
        }
        return m("importedCount",imported,"rejectedCount",errors.size(),"errors",errors);
    }
    private String optionalField(CSVRecord r,String name) {
        return r.isMapped(name)&&r.isSet(name)&&!r.get(name).isBlank()?r.get(name):null;
    }
}
