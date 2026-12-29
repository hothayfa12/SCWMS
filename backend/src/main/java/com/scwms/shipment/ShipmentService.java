package com.scwms.shipment;

import com.scwms.sales.dto.SalesRequests.Version;
import java.util.Map;

/** Contract for ShipmentService; implemented by Spring-managed ShipmentServiceImpl. */
public interface ShipmentService {
    Map<String,Object> get(Long id);

    Map<String,Object> list(Map<String,String> q);

    Map<String,Object> command(Long id,String action,Version r,String k);

}
