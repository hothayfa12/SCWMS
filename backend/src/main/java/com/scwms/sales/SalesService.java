package com.scwms.sales;

import com.scwms.sales.dto.SalesRequests.*;
import com.scwms.sales.entity.SalesOrder;
import com.scwms.sales.entity.SalesOrderItem;
import com.scwms.shipment.entity.Shipment;
import java.util.List;
import java.util.Map;

/** Contract for SalesService; implemented by Spring-managed SalesServiceImpl. */
public interface SalesService {
    SalesOrder visible(Long id,boolean lock);

    List<SalesOrderItem> lines(Long id);

    Shipment shipment(Long id);

    Map<String,Object> get(Long id);

    Map<String,Object> list(Map<String,String> q);

    Map<String,Object> create(Write r,String k);

    Map<String,Object> cancel(Long id,Cancel r,String k);

    void dispatch(SalesOrder o);

}
