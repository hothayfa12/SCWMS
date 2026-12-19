package com.scwms.user;

import com.scwms.user.dto.EmployeeRequests.*;
import com.scwms.security.SecurityConfig;
import jakarta.servlet.http.HttpServletRequest;
import org.springframework.web.bind.annotation.*;
import org.springframework.http.HttpStatus;
import java.util.Map;
import static com.scwms.common.Api.key;
@RestController @RequestMapping("/api/v1")
public class EmployeeController {
    private final EmployeeService svc;
    public EmployeeController(EmployeeService svc) {
        this.svc=svc;
    }
    @GetMapping("/employees") public Map<String,Object> list(@RequestParam Map<String,String> q) {
        return svc.list(q);
    }
    @GetMapping("/employees/{id}") public Map<String,Object> get(@PathVariable String id) {
        return svc.get(key(id));
    }
    @PostMapping("/employees") @ResponseStatus(HttpStatus.CREATED) public Map<String,Object> create(@RequestBody Create r) {
        return svc.create(r);
    }
    @PatchMapping("/employees/{id}") public Map<String,Object> update(@PathVariable String id,@RequestBody Update r) {
        return svc.update(key(id),r);
    }
    @PutMapping("/employees/{id}/warehouses") public Map<String,Object> assign(@PathVariable String id,@RequestBody Assign r) {
        return svc.assign(key(id),r);
    }
    @PostMapping("/employees/{id}/disable") public Map<String,Object> disable(@PathVariable String id,@RequestBody Disable r) {
        return svc.disable(key(id),r);
    }
    @GetMapping("/warehouses/{id}/employees") public Map<String,Object> warehouseEmployees(@PathVariable String id,@RequestParam Map<String,String> q) {
        return svc.warehouseEmployees(key(id),q);
    }
    @GetMapping("/me") public Map<String,Object> me() {
        return svc.me();
    }
    @PatchMapping("/me") public Map<String,Object> profile(@RequestBody Profile r) {
        return svc.updateMe(r);
    }
    @PostMapping("/me/change-password") @ResponseStatus(HttpStatus.NO_CONTENT) public void password(@RequestBody Password r,HttpServletRequest req) {
        svc.changePassword(r);
        SecurityConfig.invalidate(req);
    }
}
