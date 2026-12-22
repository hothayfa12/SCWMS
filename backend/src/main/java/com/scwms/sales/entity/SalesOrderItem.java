package com.scwms.sales.entity;

import jakarta.persistence.*;
import java.time.*;
import java.math.BigDecimal;
import lombok.*;
import lombok.experimental.Accessors;
import com.scwms.common.domain.*;
import com.scwms.common.persistence.BaseEntity;
@Getter @Setter @Accessors(fluent=true, chain=true) @NoArgsConstructor
@Entity @Table(name="sales_order_items")
public class SalesOrderItem extends BaseEntity {
    @Column(name="sales_order_id") private Long orderId;
    @Column(name="product_id") private Long productId;
    @Column(name="quantity", precision=15, scale=3) private BigDecimal qty;
    @Column(name="unit_price", precision=19, scale=4) private BigDecimal unitPrice;
    @Column(name="line_total", insertable=false, updatable=false, precision=19, scale=4) private BigDecimal total;
}