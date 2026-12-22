package com.scwms.report;

import org.springframework.web.bind.annotation.*;
import org.springframework.http.*;
import java.util.Map;
@RestController @RequestMapping("/api/v1/reports")
public class ReportController {
    private final ReportService svc;
    private final CsvExport csv;
    public ReportController(ReportService svc,CsvExport csv) {
        this.svc=svc;
        this.csv=csv;
    }
    @GetMapping("/inventory") public ResponseEntity<?> inventory(@RequestParam Map<String,String> q) {
        return respond("inventory",q);
    }
    @GetMapping("/procurement") public ResponseEntity<?> procurement(@RequestParam Map<String,String> q) {
        return respond("procurement",q);
    }
    @GetMapping("/sales") public ResponseEntity<?> sales(@RequestParam Map<String,String> q) {
        return respond("sales",q);
    }
    @GetMapping("/{type}/export") public ResponseEntity<byte[]> export(@PathVariable String type,@RequestParam Map<String,String> q) {
        var r=svc.report(type,q);
        return ResponseEntity.ok().contentType(MediaType.parseMediaType("text/csv;charset=UTF-8")).header(HttpHeaders.CONTENT_DISPOSITION,"attachment; filename="+type+".csv").body(csv.export(type,r.rows()));
    }
    private ResponseEntity<?> respond(String type,Map<String,String> q) {
        if("csv".equals(q.get("format")))return export(type,q);
        return ResponseEntity.ok(svc.response(type,q));
    }
}
