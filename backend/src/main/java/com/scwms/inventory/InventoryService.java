package com.scwms.inventory;

import com.scwms.catalog.entity.Product;
import com.scwms.inventory.entity.InventoryBalance;
import com.scwms.common.ApiException;
import com.scwms.common.domain.PurchaseStatus;
import java.math.BigDecimal;
import java.time.LocalDate;
import java.util.List;
import java.util.Map;
import java.util.Set;
import static com.scwms.common.Api.m;

/** Contract for InventoryService; implemented by Spring-managed InventoryServiceImpl. */
public interface InventoryService {
    public static final BigDecimal ZERO=BigDecimal.ZERO.setScale(3);

    public static final Set<PurchaseStatus> INCOMING=Set.of(PurchaseStatus.AWAITING_CONFIRMATION,PurchaseStatus.CONFIRMED,PurchaseStatus.IN_TRANSIT,PurchaseStatus.PARTIALLY_RECEIVED);

    void lockWarehouse(Long w);

    InventoryBalance balance(Long w,Long p);

    void change(InventoryBalance b,BigDecimal usable,BigDecimal reserved,BigDecimal damaged,String type,String source,Long sourceId,String eventKey);

    void ensureScale(Product p,BigDecimal q);

    BigDecimal incoming(Long w,Long p);

    List<Map<String,Object>> rows(Map<String,String> q);

    public static Map<String,Object> paginate(List<?> rows,Map<String,String> q) {
        int page,size;
        try {
            page=Integer.parseInt(q.getOrDefault("page","0"));
            size=Integer.parseInt(q.getOrDefault("size","20"));
        }
        catch(Exception ex) {
            throw ApiException.bad("Invalid pagination");
        }
        if(page<0||page>1000000||size<1||size>100)throw ApiException.bad("Invalid pagination");
        int start=Math.min(rows.size(),page*size),end=Math.min(rows.size(),start+size);
        return m("items",rows.subList(start,end),"page",page,"size",size,"totalElements",rows.size(),"totalPages",(rows.size()+size-1)/size);
    }

    Map<String,Object> list(Map<String,String> q);

    Map<String,Object> movements(Map<String,String> q);

    public static LocalDate date(String s) {
        try {
            return LocalDate.parse(s);
        }
        catch(Exception ex) {
            throw ApiException.bad("Invalid date");
        }
    }

}
