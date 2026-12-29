package com.scwms.auth;

import com.scwms.user.entity.Employee;
import java.util.Map;

/** Contract for AuthService; implemented by Spring-managed AuthServiceImpl. */
public interface AuthService {
    public record LoginResult(Employee employee,Map<String,Object> profile) {
    }

    LoginResult login(String email,String password);

}
