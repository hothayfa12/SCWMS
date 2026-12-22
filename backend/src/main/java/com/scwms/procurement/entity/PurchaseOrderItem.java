package com.scwms.procurement.entity;

import jakarta.persistence.*;
import java.time.*;
import java.math.BigDecimal;
import lombok.*;
import lombok.experimental.Accessors;
import com.scwms.common.domain.*;
import com.scwms.common.persistence.BaseEntity;
@Getter @Setter @Accessors(fluent=true, chain=true) @NoArgsConstructor
@Entity @Table(name="purchase_order_items")
public class PurchaseOrderItem extends BaseEntity {
    @Column(name="purchase_order_id") private Long poId;
    @Column(name="product_id") private Long productId;
    @Column(name="quantity", precision=15, scale=3) private BigDecimal quantity;
    @Column(name="unit_price", precision=19, scale=4) private BigDecimal unitPrice;
    @Column(name="line_total", insertable=false, updatable=false, precision=19, scale=4) private BigDecimal lineTotal;
    @Column(name="received_qty", precision=15, scale=3) private BigDecimal acceptedQty;
    @Column(name="damaged_qty", precision=15, scale=3) private BigDecimal damagedQty;
    @Column(name="exchange_rate", precision=20, scale=10) private BigDecimal exchangeRate;
    @Column(name="exchange_rate_at") private Instant exchangeRateAt;
    @Column(name="offer_currency",length=3) private String offerCurrency;
    @Column(name="offer_unit_price",precision=19,scale=4) private BigDecimal offerUnitPrice;
    @Column(name="exchange_rate_source",length=100) private String exchangeRateSource;
}