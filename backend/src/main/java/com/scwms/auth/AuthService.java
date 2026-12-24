package com.scwms.auth;

import com.scwms.common.*;
import com.scwms.common.domain.*;
import com.scwms.common.persistence.Store;
import com.scwms.user.entity.Employee;
import com.scwms.user.EmployeeService;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.security.crypto.password.PasswordEncoder;
import java.util.*;
@Service
public class AuthService {
    private final com.scwms.user.repository.EmployeeRepository employeesRepo;
    private final PasswordEncoder encoder;
    private final EmployeeService employees;
    private final String dummyHash;
    public AuthService(com.scwms.user.repository.EmployeeRepository employeesRepo,PasswordEncoder encoder,EmployeeService employees) {
        this.employeesRepo=employeesRepo;
        this.encoder=encoder;
        this.employees=employees;
        dummyHash=encoder.encode(UUID.randomUUID().toString());
    }
    public record LoginResult(Employee employee,Map<String,Object> profile) {
    }
    @Transactional public LoginResult login(String email,String password) {
        String normalized=email==null?"":email.strip().toLowerCase(Locale.ROOT);
        if(normalized.length()>254||password==null||password.getBytes(java.nio.charset.StandardCharsets.UTF_8).length>72)throw invalid();
        var e=employeesRepo.findByEmail(normalized).orElse(null);
        boolean matches=encoder.matches(password,e==null?dummyHash:e.passwordHash());
        if(!matches||e==null||e.status()!=RecordStatus.ACTIVE)throw invalid();
        e.lastLoginAt(java.time.Instant.now());
        return new LoginResult(e,employees.profile(e));
    }
    private ApiException invalid() {
        return new ApiException(401,"INVALID_CREDENTIALS","Invalid email or password");
    }
}
