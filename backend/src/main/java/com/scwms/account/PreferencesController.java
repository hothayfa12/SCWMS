package com.scwms.account;

import org.springframework.web.bind.annotation.*;
import java.util.Map;
@RestController @RequestMapping("/api/v1/me/preferences")
public class PreferencesController {
    private final PreferencesService svc;public PreferencesController(PreferencesService svc){this.svc=svc;}
    @GetMapping public Map<String,Object> get(){return svc.get();}
    @PutMapping public Map<String,Object> put(@RequestBody PreferencesService.Write r){return svc.put(r);}
}