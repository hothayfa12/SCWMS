package com.scwms.shipment.entity;

import jakarta.persistence.*;
import java.time.*;
import java.math.BigDecimal;
import lombok.*;
import lombok.experimental.Accessors;
import com.scwms.common.domain.*;
import com.scwms.common.persistence.BaseEntity;
@Getter @Setter @Accessors(fluent=true, chain=true) @NoArgsConstructor
@Entity @Table(name="shipments")
public class Shipment extends BaseEntity {
    @Column(name="sales_order_id") private Long salesOrderId;
    @Column(name="shipment_number", length=255) private String shipmentNumber;
    @Enumerated(EnumType.STRING) @org.hibernate.annotations.JdbcTypeCode(org.hibernate.type.SqlTypes.VARCHAR) @Column(name="status", length=32) private ShipmentStatus status;
    @Column(name="prepared_by") private Long preparedBy;
    @Column(name="prepared_at") private Instant preparedAt;
    @Column(name="dispatched_by") private Long dispatchedBy;
    @Column(name="dispatched_at") private Instant dispatchedAt;
    @Column(name="delivered_by") private Long deliveredBy;
    @Column(name="delivered_at") private Instant deliveredAt;
    @Version @Column(name="version") private Long version;
    @Column(name="created_at") private Instant createdAt;
    @Column(name="updated_at") private Instant updatedAt;
    @PrePersist void onCreate() { if (createdAt == null) createdAt=Instant.now(); updatedAt=createdAt; }
    @PreUpdate void onUpdate() { updatedAt=Instant.now(); }

    @Column(name="warehouse_id") private Long warehouseId;
}