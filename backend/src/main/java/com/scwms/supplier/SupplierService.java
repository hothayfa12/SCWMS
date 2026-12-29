package com.scwms.supplier;

import com.scwms.supplier.dto.SupplierRequests.*;
import java.util.Map;

/** Contract for SupplierService; implemented by Spring-managed SupplierServiceImpl. */
public interface SupplierService {
    Map<String,Object> list(Map<String,String> q);

    Map<String,Object> get(Long id);

    Map<String,Object> save(Long id,Write r);

    Map<String,Object> offers(Long supplier,Map<String,String> q);

    Map<String,Object> saveOffer(Long supplier,Long link,Offer r);

    void deleteOffer(Long supplier,Long link);

}
