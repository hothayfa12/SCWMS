package com.scwms.procurement;

import com.scwms.procurement.dto.PurchaseRequests.Write;
import java.math.BigDecimal;
import java.math.RoundingMode;
import java.time.Instant;
import java.util.Map;

/** Contract for PurchasePriceQuotes; implemented by Spring-managed PurchasePriceQuotesImpl. */
public interface PurchasePriceQuotes {
    public record Quote(Long offerId,Long supplierId,Long productId,String currency,BigDecimal price,BigDecimal rate,Instant rateAt,String source) {
        public BigDecimal usdPrice() {
            return price.multiply(rate).setScale(4,RoundingMode.HALF_UP);
        }
    }

    Map<Long,Quote> fetch(Write request);

}
