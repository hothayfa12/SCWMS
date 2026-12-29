package com.scwms.user;

import com.scwms.user.entity.Employee;
import com.scwms.user.dto.EmployeeRequests.*;
import com.scwms.common.ApiException;
import java.util.Map;

/** Contract for EmployeeService; implemented by Spring-managed EmployeeServiceImpl. */
public interface EmployeeService {
    Map<String,Object> profile(Employee e);

    Map<String,Object> me();

    Map<String,Object> list(Map<String,String> q);

    Map<String,Object> get(Long id);

    public static void passwordPolicy(String password) {
        if(password==null||password.length()<12||password.getBytes(java.nio.charset.StandardCharsets.UTF_8).length>72)throw ApiException.bad("Password must be at least 12 characters and at most 72 UTF-8 bytes");
    }

    Map<String,Object> create(Create r);

    Map<String,Object> update(Long id,Update r);

    Map<String,Object> assign(Long id,Assign r);

    Map<String,Object> disable(Long id,Disable r);

    Map<String,Object> updateMe(Profile r);

    void changePassword(Password r);

    Map<String,Object> warehouseEmployees(Long w,Map<String,String> q);

}
