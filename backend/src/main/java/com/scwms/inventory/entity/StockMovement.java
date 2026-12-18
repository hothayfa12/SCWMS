package com.scwms.inventory.entity;

import jakarta.persistence.*;
import java.time.*;
import java.math.BigDecimal;
import lombok.*;
import lombok.experimental.Accessors;
import com.scwms.common.domain.*;
import com.scwms.common.persistence.BaseEntity;
@Getter @Setter @Accessors(fluent=true, chain=true) @NoArgsConstructor
@Entity @Table(name="stock_movements")
public class StockMovement extends BaseEntity {
    @Column(name="balance_id") private Long balanceId;
    @Column(name="product_id") private Long productId;
    @Column(name="warehouse_id") private Long warehouseId;
    @Column(name="source_type", length=255) private String sourceType;
    @Column(name="source_id") private Long sourceId;
    @Column(name="movement_type", length=255) private String type;
    @Column(name="usable_delta", precision=15, scale=3) private BigDecimal usableDelta;
    @Column(name="reserved_delta", precision=15, scale=3) private BigDecimal reservedDelta;
    @Column(name="damaged_delta", precision=15, scale=3) private BigDecimal damagedDelta;
    @Column(name="event_key", length=255) private String eventKey;
    @Column(name="actor_id") private Long actorId;
    @Column(name="occurred_at") private Instant at;
    @Column(name="quantity", precision=15, scale=3) private BigDecimal quantity;
    @Column(name="usable_after", precision=15, scale=3) private BigDecimal usableAfter;
}