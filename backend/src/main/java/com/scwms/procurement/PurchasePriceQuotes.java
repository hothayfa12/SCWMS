package com.scwms.procurement;
import com.scwms.procurement.dto.PurchaseRequests.*;
import com.scwms.supplier.entity.SupplierProduct;
import com.scwms.common.domain.Role;
import com.scwms.common.ApiException;
import com.scwms.common.persistence.Store;
import com.scwms.integration.currency.CurrencyService;
import com.scwms.security.Actor;
import org.springframework.stereotype.Service;
import java.util.*;
import java.time.*;
import java.math.*;
import static com.scwms.common.Api.*;
@Service
public class PurchasePriceQuotes {
    public record Quote(Long offerId,Long supplierId,Long productId,String currency,BigDecimal price,BigDecimal rate,Instant rateAt,String source) {
        public BigDecimal usdPrice() {
            return price.multiply(rate).setScale(4,RoundingMode.HALF_UP);
        }
    }
    private final Store db;
    private final CurrencyService fx;
    private final Actor actor;
    public PurchasePriceQuotes(Store db,CurrencyService fx,Actor actor) {
        this.db=db;
        this.fx=fx;
        this.actor=actor;
    }
    public Map<Long,Quote> fetch(Write request) {
        actor.require(Role.PO);
        if(request.warehouseId()!=null)actor.warehouse(key(request.warehouseId()));
        if(request.items()==null)return Map.of();
        var out=new HashMap<Long,Quote>();
        var rates=new HashMap<String,Map<String,Object>>();
        for(var line:items(request.items())) {
            if(line.supplierProductId()==null)continue;
            var offer=db.get(SupplierProduct.class,key(line.supplierProductId()));
            if(!offer.productId().equals(key(line.productId()))||request.supplierId()!=null&&!offer.supplierId().equals(key(request.supplierId())))throw ApiException.bad("Offer does not match product or supplier");
            var rate=rates.computeIfAbsent(offer.currency(),c->fx.rate(c,"USD"));
            var value=new BigDecimal(rate.get("rate").toString()).setScale(10,RoundingMode.HALF_UP);
            if(value.signum()<=0||value.precision()>20)throw ApiException.bad("Invalid exchange rate");
            var at=LocalDate.parse(rate.get("date").toString()).atStartOfDay(ZoneOffset.UTC).toInstant();
            out.put(offer.id(),new Quote(offer.id(),offer.supplierId(),offer.productId(),offer.currency(),offer.unitPrice(),value,at,rate.get("source").toString()));
        }
        return out;
    }
}
