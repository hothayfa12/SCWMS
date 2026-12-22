package com.scwms.procurement.entity;

import jakarta.persistence.*;
import java.time.*;
import java.math.BigDecimal;
import lombok.*;
import lombok.experimental.Accessors;
import com.scwms.common.domain.*;
import com.scwms.common.persistence.BaseEntity;
@Getter @Setter @Accessors(fluent=true, chain=true) @NoArgsConstructor
@Entity @Table(name="purchase_order_events")
public class PurchaseApprovalEvent extends BaseEntity {
    @Column(name="purchase_order_id") private Long poId;
    @Column(name="actor_id") private Long actorId;
    @Column(name="event_type", length=255) private String decision;
    @Column(name="reason", length=1000) private String reason;
    @Column(name="created_at") private Instant at;
    @Column(name="from_status") private String fromStatus;
    @Column(name="to_status") private String toStatus;
}