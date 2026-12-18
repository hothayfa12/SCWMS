package com.scwms.shipment;

import com.scwms.sales.dto.SalesRequests.Version;
import org.springframework.web.bind.annotation.*;
import java.util.Map;
import static com.scwms.common.Api.key;
@RestController @RequestMapping("/api/v1/shipments")
public class ShipmentController {
    private final ShipmentService svc;
    public ShipmentController(ShipmentService svc) {
        this.svc=svc;
    }
    @GetMapping public Map<String,Object> list(@RequestParam Map<String,String> q) {
        return svc.list(q);
    }
    @GetMapping("/{id}") public Map<String,Object> get(@PathVariable String id) {
        return svc.get(key(id));
    }
    @PostMapping("/{id}/prepare") public Map<String,Object> prepare(@PathVariable String id,@RequestBody Version r,@RequestHeader("Idempotency-Key") String k) {
        return svc.command(key(id),"prepare",r,k);
    }
    @PostMapping("/{id}/dispatch") public Map<String,Object> dispatch(@PathVariable String id,@RequestBody Version r,@RequestHeader("Idempotency-Key") String k) {
        return svc.command(key(id),"dispatch",r,k);
    }
    @PostMapping("/{id}/deliver") public Map<String,Object> deliver(@PathVariable String id,@RequestBody Version r,@RequestHeader("Idempotency-Key") String k) {
        return svc.command(key(id),"deliver",r,k);
    }
}
