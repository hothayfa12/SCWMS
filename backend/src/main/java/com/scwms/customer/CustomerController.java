package com.scwms.customer;

import org.springframework.web.bind.annotation.*;
import org.springframework.http.HttpStatus;
import java.util.Map;
import static com.scwms.common.Api.key;
@RestController @RequestMapping("/api/v1/customers")
public class CustomerController {
    private final CustomerService svc;public CustomerController(CustomerService svc){this.svc=svc;}
    @GetMapping public Map<String,Object> list(@RequestParam Map<String,String> q){return svc.list(q);}
    @GetMapping("/{id}") public Map<String,Object> get(@PathVariable String id){return svc.get(key(id));}
    @PostMapping @ResponseStatus(HttpStatus.CREATED) public Map<String,Object> create(@RequestBody CustomerService.Write r){return svc.save(null,r);}
    @PatchMapping("/{id}") public Map<String,Object> update(@PathVariable String id,@RequestBody CustomerService.Write r){return svc.save(key(id),r);}
    @DeleteMapping("/{id}") @ResponseStatus(HttpStatus.NO_CONTENT) public void delete(@PathVariable String id){svc.delete(key(id));}
}