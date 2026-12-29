package com.scwms.catalog;

import org.springframework.http.HttpHeaders;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.multipart.MultipartFile;
import java.util.Map;

@RestController @RequestMapping("/api/v1/products")
public class CsvImportController {
    private final CsvImportService svc;
    public CsvImportController(CsvImportService svc) { this.svc = svc; }

    @PostMapping(value="/import",consumes="multipart/form-data")
    public Map<String,Object> upload(@RequestPart("file") MultipartFile file) { return svc.importFile(file); }

    @PostMapping(value="/import/preview",consumes="multipart/form-data")
    public Map<String,Object> preview(@RequestPart("file") MultipartFile file) { return svc.preview(file); }

    @GetMapping("/import/template")
    public ResponseEntity<byte[]> template() {
        return ResponseEntity.ok()
                .contentType(MediaType.parseMediaType("text/csv;charset=UTF-8"))
                .header(HttpHeaders.CONTENT_DISPOSITION, "attachment; filename=products-import-template.csv")
                .body(svc.template());
    }
}
