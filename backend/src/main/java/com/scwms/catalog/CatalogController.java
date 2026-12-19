package com.scwms.catalog;

import com.scwms.catalog.dto.CatalogRequests.*;
import org.springframework.web.bind.annotation.*;
import org.springframework.http.HttpStatus;
import java.util.Map;
import static com.scwms.common.Api.key;
@RestController @RequestMapping("/api/v1")
public class CatalogController {
    private final CatalogService svc;public CatalogController(CatalogService svc){this.svc=svc;}
    @GetMapping("/products") public Map<String,Object> products(@RequestParam Map<String,String> q){return svc.list(q);}
    @GetMapping("/products/{id}") public Map<String,Object> product(@PathVariable String id){return svc.get(key(id));}
    @PostMapping("/products") @ResponseStatus(HttpStatus.CREATED) public Map<String,Object> create(@RequestBody ProductWrite r){return svc.save(null,r);}
    @PatchMapping("/products/{id}") public Map<String,Object> update(@PathVariable String id,@RequestBody ProductWrite r){return svc.save(key(id),r);}
    @DeleteMapping("/products/{id}") @ResponseStatus(HttpStatus.NO_CONTENT) public void delete(@PathVariable String id){svc.delete(key(id));}
    @GetMapping("/categories") public Map<String,Object> categories(@RequestParam Map<String,String> q){return svc.categories(q);}
    @PostMapping("/categories") @ResponseStatus(HttpStatus.CREATED) public Map<String,Object> category(@RequestBody NamedRecordWrite r){return svc.category(null,r);}
    @PatchMapping("/categories/{id}") public Map<String,Object> categoryUpdate(@PathVariable String id,@RequestBody NamedRecordWrite r){return svc.category(key(id),r);}
    @DeleteMapping("/categories/{id}") @ResponseStatus(HttpStatus.NO_CONTENT) public void categoryDelete(@PathVariable String id){svc.deleteCategory(key(id));}
    @GetMapping("/units") public Map<String,Object> units(@RequestParam Map<String,String> q){return svc.units(q);}
    @PostMapping("/units") @ResponseStatus(HttpStatus.CREATED) public Map<String,Object> unit(@RequestBody NamedRecordWrite r){return svc.unit(null,r);}
    @PatchMapping("/units/{id}") public Map<String,Object> unitUpdate(@PathVariable String id,@RequestBody NamedRecordWrite r){return svc.unit(key(id),r);}
    @DeleteMapping("/units/{id}") @ResponseStatus(HttpStatus.NO_CONTENT) public void unitDelete(@PathVariable String id){svc.deleteUnit(key(id));}
}