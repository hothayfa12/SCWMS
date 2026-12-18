package com.scwms.sales.entity;

import jakarta.persistence.*;
import java.time.*;
import java.math.BigDecimal;
import lombok.*;
import lombok.experimental.Accessors;
import com.scwms.common.domain.*;
import com.scwms.common.persistence.BaseEntity;
@Getter @Setter @Accessors(fluent=true, chain=true) @NoArgsConstructor
@Entity @Table(name="stock_reservations")
public class StockReservation extends BaseEntity {
    @Column(name="sales_order_item_id") private Long salesOrderItemId;
    @Column(name="product_id") private Long productId;
    @Column(name="warehouse_id") private Long warehouseId;
    @Column(name="quantity", precision=15, scale=3) private BigDecimal qty;
    @Enumerated(EnumType.STRING) @org.hibernate.annotations.JdbcTypeCode(org.hibernate.type.SqlTypes.VARCHAR) @Column(name="status", length=32) private ReservationStatus status;
    @Column(name="closed_at") private Instant closedAt;
}