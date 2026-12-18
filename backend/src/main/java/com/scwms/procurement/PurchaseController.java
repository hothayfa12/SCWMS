package com.scwms.procurement;

import com.scwms.procurement.dto.PurchaseRequests.*;
import org.springframework.web.bind.annotation.*;
import org.springframework.http.HttpStatus;
import java.util.Map;
import static com.scwms.common.Api.key;
@RestController @RequestMapping("/api/v1/purchase-orders")
public class PurchaseController {
    private final PurchaseService svc;
    private final PurchasePriceQuotes quotes;
    public PurchaseController(PurchaseService svc,PurchasePriceQuotes quotes) {
        this.svc=svc;
        this.quotes=quotes;
    }
    @GetMapping public Map<String,Object> list(@RequestParam Map<String,String> q) {
        return svc.list(q);
    }
    @GetMapping("/{id}") public Map<String,Object> get(@PathVariable String id) {
        return svc.get(key(id));
    }
    @PostMapping @ResponseStatus(HttpStatus.CREATED) public Map<String,Object> create(@RequestBody Write r) {
        return svc.save(null,r,quotes.fetch(r));
    }
    @PatchMapping("/{id}") public Map<String,Object> edit(@PathVariable String id,@RequestBody Write r) {
        svc.get(key(id));
        return svc.save(key(id),r,quotes.fetch(r));
    }
    @PostMapping("/{id}/submit") public Map<String,Object> submit(@PathVariable String id,@RequestBody Version r,@RequestHeader("Idempotency-Key") String k) {
        return svc.command(key(id),"submit",r.expectedVersion(),null,k,r);
    }
    @PostMapping("/{id}/approve") public Map<String,Object> approve(@PathVariable String id,@RequestBody Version r,@RequestHeader("Idempotency-Key") String k) {
        return svc.command(key(id),"approve",r.expectedVersion(),null,k,r);
    }
    @PostMapping("/{id}/reject") public Map<String,Object> reject(@PathVariable String id,@RequestBody Reason r,@RequestHeader("Idempotency-Key") String k) {
        return svc.command(key(id),"reject",r.expectedVersion(),r.reason(),k,r);
    }
    @PostMapping("/{id}/revise") public Map<String,Object> revise(@PathVariable String id,@RequestBody Version r,@RequestHeader("Idempotency-Key") String k) {
        return svc.command(key(id),"revise",r.expectedVersion(),null,k,r);
    }
    @PostMapping("/{id}/mark-in-transit") public Map<String,Object> inTransit(@PathVariable String id,@RequestBody Version r,@RequestHeader("Idempotency-Key") String k) {
        return svc.command(key(id),"mark-in-transit",r.expectedVersion(),null,k,r);
    }
    @PostMapping("/{id}/cancel") public Map<String,Object> cancel(@PathVariable String id,@RequestBody Reason r,@RequestHeader("Idempotency-Key") String k) {
        return svc.command(key(id),"cancel",r.expectedVersion(),r.reason(),k,r);
    }
    @PostMapping("/{id}/confirm-supplier") public Map<String,Object> confirm(@PathVariable String id,@RequestBody Confirmation r,@RequestHeader("Idempotency-Key") String k) {
        return svc.confirm(key(id),r,k);
    }
    @PatchMapping("/{id}/payment") public Map<String,Object> payment(@PathVariable String id,@RequestBody Payment r,@RequestHeader("Idempotency-Key") String k) {
        return svc.payment(key(id),r,k);
    }
    @GetMapping("/{id}/receipts") public Map<String,Object> receipts(@PathVariable String id,@RequestParam Map<String,String> q) {
        return svc.receipts(key(id),q);
    }
    @PostMapping("/{id}/receipts") @ResponseStatus(HttpStatus.CREATED) public Map<String,Object> receive(@PathVariable String id,@RequestBody Receive r,@RequestHeader("Idempotency-Key") String k) {
        return svc.receive(key(id),r,k);
    }
}
