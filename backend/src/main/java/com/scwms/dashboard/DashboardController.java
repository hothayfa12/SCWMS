package com.scwms.dashboard;

import org.springframework.web.bind.annotation.*;
import java.util.Map;
@RestController @RequestMapping("/api/v1/dashboard")
public class DashboardController {
    private final DashboardService svc;public DashboardController(DashboardService svc){this.svc=svc;}
    @GetMapping public Map<String,Object> dashboard(@RequestParam Map<String,String> q){return svc.dashboard(q);}
}