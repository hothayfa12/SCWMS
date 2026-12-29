package com.scwms.warehouse;

import java.util.Map;

/** Contract for WarehouseService; implemented by Spring-managed WarehouseServiceImpl. */
public interface WarehouseService {
    public record Write(String name,String address,String status,String code,Long expectedVersion) {
    }

    Map<String,Object> list(Map<String,String> q);

    Map<String,Object> get(Long id);

    Map<String,Object> save(Long id,Write r);

}
