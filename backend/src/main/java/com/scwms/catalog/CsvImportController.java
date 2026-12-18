package com.scwms.catalog;

import org.springframework.web.bind.annotation.*;
import org.springframework.web.multipart.MultipartFile;
import java.util.Map;
@RestController @RequestMapping("/api/v1/products")
public class CsvImportController {
    private final CsvImportService svc;public CsvImportController(CsvImportService svc){this.svc=svc;}
    @PostMapping(value="/import",consumes="multipart/form-data") public Map<String,Object> upload(@RequestPart("file") MultipartFile file){return svc.importFile(file);}
}