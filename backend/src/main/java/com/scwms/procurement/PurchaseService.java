package com.scwms.procurement;

import com.scwms.procurement.dto.PurchaseRequests.*;
import java.util.Map;

/** Contract for PurchaseService; implemented by Spring-managed PurchaseServiceImpl. */
public interface PurchaseService {
    Map<String,Object> get(Long id);

    Map<String,Object> list(Map<String,String> q);

    Map<String,Object> save(Long id,Write r,Map<Long,PurchasePriceQuotes.Quote> quotes);

    Map<String,Object> command(Long id,String action,Long version,String reason,String key,Object request);

    Map<String,Object> confirm(Long id,Confirmation r,String k);

    Map<String,Object> payment(Long id,Payment r,String k);

    Map<String,Object> receipts(Long id,Map<String,String> q);

    Map<String,Object> receive(Long id,Receive r,String k);

}
