package com.scwms.auth;

import com.scwms.security.SecurityConfig;
import jakarta.servlet.http.*;
import org.springframework.web.bind.annotation.*;
import org.springframework.security.authentication.UsernamePasswordAuthenticationToken;
import org.springframework.security.core.authority.SimpleGrantedAuthority;
import org.springframework.security.core.context.SecurityContextHolder;
import org.springframework.security.web.context.HttpSessionSecurityContextRepository;
import org.springframework.security.web.csrf.*;
import org.springframework.http.HttpStatus;
import java.util.*;
import static com.scwms.common.Api.*;
@RestController @RequestMapping("/api/v1/auth")
public class AuthController {
    private final LoginLimiter limiter;
    private final AuthService auth;
    private final HttpSessionSecurityContextRepository contexts;
    private final HttpSessionCsrfTokenRepository csrf;
    public AuthController(AuthService auth,HttpSessionSecurityContextRepository contexts,HttpSessionCsrfTokenRepository csrf,LoginLimiter limiter) {
        this.limiter=limiter;
        this.auth=auth;
        this.contexts=contexts;
        this.csrf=csrf;
    }
    public record LoginRequest(String email,String password) {
    }
    @GetMapping("/csrf") public Map<String,Object> csrf(CsrfToken token) {
        return m("token",token.getToken(),"headerName",token.getHeaderName());
    }
    @PostMapping("/login") public Map<String,Object> login(@RequestBody LoginRequest r,HttpServletRequest req,HttpServletResponse res) {
        limiter.check(req.getRemoteAddr());
        var result=auth.login(r.email(),r.password());
        var e=result.employee();
        req.getSession(true);
        req.changeSessionId();
        var a=UsernamePasswordAuthenticationToken.authenticated(id(e.id()),null,List.of(new SimpleGrantedAuthority("ROLE_"+e.role())));
        a.setDetails(SecurityConfig.passwordEpoch(e));
        var c=SecurityContextHolder.createEmptyContext();
        c.setAuthentication(a);
        SecurityContextHolder.setContext(c);
        contexts.saveContext(c,req,res);
        csrf.saveToken(null,req,res);
        return m("user",result.profile());
    }
    @PostMapping("/logout") @ResponseStatus(HttpStatus.NO_CONTENT) public void logout(HttpServletRequest req,HttpServletResponse res) {
        SecurityConfig.invalidate(req);
    }
}
