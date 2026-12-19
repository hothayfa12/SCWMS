package com.scwms.security;

import jakarta.servlet.*;
import jakarta.servlet.http.*;
import java.io.IOException;
import java.util.List;
import com.scwms.common.domain.RecordStatus;
import com.scwms.user.entity.Employee;
import com.scwms.common.persistence.Store;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.context.annotation.*;
import org.springframework.security.config.annotation.web.builders.HttpSecurity;
import org.springframework.security.config.annotation.method.configuration.EnableMethodSecurity;
import org.springframework.security.crypto.bcrypt.BCryptPasswordEncoder;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.security.web.SecurityFilterChain;
import org.springframework.security.web.context.*;
import org.springframework.security.web.access.intercept.AuthorizationFilter;
import org.springframework.security.web.csrf.HttpSessionCsrfTokenRepository;
import org.springframework.security.core.context.SecurityContextHolder;
import org.springframework.web.cors.*;
import org.springframework.web.filter.OncePerRequestFilter;
@Configuration @EnableMethodSecurity
public class SecurityConfig {
    @Bean PasswordEncoder passwordEncoder() {
        return new BCryptPasswordEncoder(12);
    }
    @Bean HttpSessionSecurityContextRepository securityContexts() {
        return new HttpSessionSecurityContextRepository();
    }
    @Bean HttpSessionCsrfTokenRepository csrfRepository() {
        return new HttpSessionCsrfTokenRepository();
    }
    @Bean CorsConfigurationSource cors(@Value("${scwms.frontend-origin}") String origin) {
        var c=new CorsConfiguration();
        c.setAllowedOrigins(List.of(origin));
        c.setAllowedMethods(List.of("GET","POST","PATCH","PUT","DELETE","OPTIONS"));
        c.setAllowedHeaders(List.of("Content-Type","X-CSRF-TOKEN","Idempotency-Key","Accept"));
        c.setExposedHeaders(List.of("Content-Disposition"));
        c.setAllowCredentials(true);
        var source=new UrlBasedCorsConfigurationSource();
        source.registerCorsConfiguration("/api/**",c);
        return source;
    }
    @Bean SecurityFilterChain chain(HttpSecurity http,HttpSessionSecurityContextRepository contexts,HttpSessionCsrfTokenRepository csrf,Store store,CorsConfigurationSource cors)throws Exception {
        http.cors(c->c.configurationSource(cors)).csrf(c->c.csrfTokenRepository(csrf)).securityContext(c->c.securityContextRepository(contexts).requireExplicitSave(true))
        .formLogin(c->c.disable()).httpBasic(c->c.disable()).logout(c->c.disable()).requestCache(c->c.disable())
        .exceptionHandling(c->c.authenticationEntryPoint((r,s,e)->error(s,401,"INVALID_SESSION")).accessDeniedHandler((r,s,e)->error(s,403,"ACCESS_DENIED")))
        .authorizeHttpRequests(c->c.requestMatchers("/api/v1/auth/login","/api/v1/auth/csrf","/actuator/health").permitAll().requestMatchers("/v3/api-docs/**","/swagger-ui/**","/swagger-ui.html").hasRole("ADMIN").anyRequest().authenticated());
        http.addFilterBefore(new OncePerRequestFilter() {
            @Override protected void doFilterInternal(HttpServletRequest req,HttpServletResponse res,FilterChain chain)throws ServletException,IOException {
                var a=SecurityContextHolder.getContext().getAuthentication();if(a!=null&&a.isAuthenticated()&&!"anonymousUser".equals(a.getName())) {
                    Employee e;try {
                        e=store.get(Employee.class,Long.valueOf(a.getName()));
                    }
                    catch(com.scwms.common.ApiException|NumberFormatException ex) {
                        invalidate(req);error(res,401,"INVALID_SESSION");return;
                    }
                    if(e.status()!=RecordStatus.ACTIVE||a.getAuthorities().stream().noneMatch(x->x.getAuthority().equals("ROLE_"+e.role().name()))||!(a.getDetails() instanceof Long changed)||!java.util.Objects.equals(changed,passwordEpoch(e))) {
                        invalidate(req);error(res,401,"INVALID_SESSION");return;
                    }
                    if(Boolean.TRUE.equals(e.mustChangePassword())&&!List.of("/api/v1/me","/api/v1/me/change-password","/api/v1/auth/csrf","/api/v1/auth/logout").contains(req.getServletPath())) {
                        error(res,403,"PASSWORD_CHANGE_REQUIRED");return;
                    }
                    if(Boolean.TRUE.equals(e.mustChangePassword())&&req.getServletPath().equals("/api/v1/me")&&!req.getMethod().equals("GET")) {
                        error(res,403,"PASSWORD_CHANGE_REQUIRED");return;
                    }
                }
                chain.doFilter(req,res);
            }
        }
        ,AuthorizationFilter.class);
        return http.build();
    }
    public static Long passwordEpoch(Employee e) {
        return e.lastPasswordChangedAt()==null?0L:e.lastPasswordChangedAt().toEpochMilli();
    }
    public static void invalidate(HttpServletRequest req) {
        var session=req.getSession(false);
        if(session!=null)session.invalidate();
        SecurityContextHolder.clearContext();
    }
    private static void error(HttpServletResponse res,int status,String code)throws IOException {
        res.setStatus(status);
        res.setContentType("application/json");
        res.getWriter().write("{\"code\":\""+code+"\",\"message\":\"Request denied\",\"fieldErrors\":[],\"traceId\":\""+java.util.UUID.randomUUID()+"\"}");
    }
}
