package com.scwms.inventory;

import org.springframework.web.bind.annotation.*;
import java.util.Map;
@RestController @RequestMapping("/api/v1/inventory")
public class InventoryController {
    private final InventoryService svc;public InventoryController(InventoryService svc){this.svc=svc;}
    @GetMapping public Map<String,Object> list(@RequestParam Map<String,String> q){return svc.list(q);}
    @GetMapping("/movements") public Map<String,Object> movements(@RequestParam Map<String,String> q){return svc.movements(q);}
}