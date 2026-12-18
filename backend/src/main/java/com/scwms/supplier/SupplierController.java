package com.scwms.supplier;

import com.scwms.supplier.dto.SupplierRequests.*;
import org.springframework.web.bind.annotation.*;
import org.springframework.http.HttpStatus;
import java.util.Map;
import static com.scwms.common.Api.key;
@RestController @RequestMapping("/api/v1")
public class SupplierController {
    private final SupplierService svc;
    public SupplierController(SupplierService svc) {
        this.svc=svc;
    }
    @GetMapping("/suppliers") public Map<String,Object> list(@RequestParam Map<String,String> q) {
        return svc.list(q);
    }
    @GetMapping("/suppliers/{id}") public Map<String,Object> get(@PathVariable String id) {
        return svc.get(key(id));
    }
    @PostMapping("/suppliers") @ResponseStatus(HttpStatus.CREATED) public Map<String,Object> create(@RequestBody Write r) {
        return svc.save(null,r);
    }
    @PatchMapping("/suppliers/{id}") public Map<String,Object> update(@PathVariable String id,@RequestBody Write r) {
        return svc.save(key(id),r);
    }
    @GetMapping("/supplier-products") public Map<String,Object> allOffers(@RequestParam Map<String,String> q) {
        return svc.offers(null,q);
    }
    @GetMapping("/suppliers/{id}/products") public Map<String,Object> offers(@PathVariable String id,@RequestParam Map<String,String> q) {
        return svc.offers(key(id),q);
    }
    @PostMapping("/suppliers/{id}/products") @ResponseStatus(HttpStatus.CREATED) public Map<String,Object> createOffer(@PathVariable String id,@RequestBody Offer r) {
        return svc.saveOffer(key(id),null,r);
    }
    @PatchMapping("/suppliers/{id}/products/{linkId}") public Map<String,Object> editOffer(@PathVariable String id,@PathVariable String linkId,@RequestBody Offer r) {
        return svc.saveOffer(key(id),key(linkId),r);
    }
    @DeleteMapping("/suppliers/{id}/products/{linkId}") @ResponseStatus(HttpStatus.NO_CONTENT) public void deleteOffer(@PathVariable String id,@PathVariable String linkId) {
        svc.deleteOffer(key(id),key(linkId));
    }
}
