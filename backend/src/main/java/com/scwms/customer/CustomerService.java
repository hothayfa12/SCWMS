package com.scwms.customer;

import java.util.List;
import java.util.Map;

/** Contract for CustomerService; implemented by Spring-managed CustomerServiceImpl. */
public interface CustomerService {
    public record Address(String id,String address,String city,String country,String label) {
    }

    public record Write(String name,String contactPerson,String email,String phone,String status,List<Address> addresses,String notes,Long expectedVersion) {
    }

    Map<String,Object> list(Map<String,String> q);

    Map<String,Object> get(Long id);

    Map<String,Object> save(Long id,Write r);

    void delete(Long id);

}
