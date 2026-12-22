package com.scwms.sales;

import com.scwms.sales.dto.SalesRequests.*;
import org.springframework.web.bind.annotation.*;
import org.springframework.http.HttpStatus;
import java.util.Map;
import static com.scwms.common.Api.key;
@RestController @RequestMapping("/api/v1/sales-orders")
public class SalesController {
    private final SalesService svc;public SalesController(SalesService svc){this.svc=svc;}
    @GetMapping public Map<String,Object> list(@RequestParam Map<String,String> q){return svc.list(q);}
    @GetMapping("/{id}") public Map<String,Object> get(@PathVariable String id){return svc.get(key(id));}
    @PostMapping @ResponseStatus(HttpStatus.CREATED) public Map<String,Object> create(@RequestBody Write r,@RequestHeader("Idempotency-Key") String k){return svc.create(r,k);}
    @PostMapping("/{id}/cancel") public Map<String,Object> cancel(@PathVariable String id,@RequestBody Cancel r,@RequestHeader("Idempotency-Key") String k){return svc.cancel(key(id),r,k);}
}