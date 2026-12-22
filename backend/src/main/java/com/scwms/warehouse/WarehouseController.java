package com.scwms.warehouse;

import org.springframework.web.bind.annotation.*;
import org.springframework.http.HttpStatus;
import java.util.Map;
import static com.scwms.common.Api.key;
@RestController @RequestMapping("/api/v1/warehouses")
public class WarehouseController {
    private final WarehouseService svc;public WarehouseController(WarehouseService svc){this.svc=svc;}
    @GetMapping public Map<String,Object> list(@RequestParam Map<String,String> q){return svc.list(q);}
    @GetMapping("/{id}") public Map<String,Object> get(@PathVariable String id){return svc.get(key(id));}
    @PostMapping @ResponseStatus(HttpStatus.CREATED) public Map<String,Object> create(@RequestBody WarehouseService.Write r){return svc.save(null,r);}
    @PatchMapping("/{id}") public Map<String,Object> update(@PathVariable String id,@RequestBody WarehouseService.Write r){return svc.save(key(id),r);}
}