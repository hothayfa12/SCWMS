package com.scwms.procurement.entity;

import jakarta.persistence.*;
import java.time.*;
import java.math.BigDecimal;
import lombok.*;
import lombok.experimental.Accessors;
import com.scwms.common.domain.*;
import com.scwms.common.persistence.BaseEntity;
@Getter @Setter @Accessors(fluent=true, chain=true) @NoArgsConstructor
@Entity @Table(name="receipts")
public class Receipt extends BaseEntity {
    @Column(name="purchase_order_id") private Long poId;
    @Column(name="warehouse_id") private Long warehouseId;
    @Column(name="received_by") private Long receivedBy;
    @Column(name="received_at") private Instant receivedAt;
    @Column(name="receipt_number", length=30) private String receiptNumber;
}