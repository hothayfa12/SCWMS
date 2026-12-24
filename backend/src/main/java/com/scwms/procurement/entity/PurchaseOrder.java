package com.scwms.procurement.entity;

import jakarta.persistence.*;
import java.time.*;
import java.math.BigDecimal;
import lombok.*;
import lombok.experimental.Accessors;
import com.scwms.common.domain.*;
import com.scwms.common.persistence.BaseEntity;
@Getter @Setter @Accessors(fluent=true, chain=true) @NoArgsConstructor
@Entity @Table(name="purchase_orders")
public class PurchaseOrder extends BaseEntity {
    @Column(name="supplier_id") private Long supplierId;
    @Column(name="warehouse_id") private Long warehouseId;
    @Column(name="created_by") private Long createdBy;
    @Column(name="order_number", length=255) private String orderNumber;
    @Enumerated(EnumType.STRING) @org.hibernate.annotations.JdbcTypeCode(org.hibernate.type.SqlTypes.VARCHAR) @Column(name="status", length=32) private PurchaseStatus status;
    @Column(name="order_date") private LocalDate orderDate;
    @Column(name="expected_arrival") private LocalDate expectedArrival;
    @Column(name="currency", length=255) private String currency;
    @Column(name="total", precision=19, scale=4) private BigDecimal total;
    @Enumerated(EnumType.STRING) @org.hibernate.annotations.JdbcTypeCode(org.hibernate.type.SqlTypes.VARCHAR) @Column(name="payment_status", length=32) private PaymentStatus paymentStatus;
    @Column(name="notes", length=1000) private String notes;
    @Column(name="supplier_reference", length=255) private String supplierReference;
    @Column(name="supplier_confirmed_at") private Instant supplierConfirmedAt;
    @Column(name="email_send_status", length=255) private String emailSendStatus;
    @Version @Column(name="version") private Long version;
    @Column(name="created_at") private Instant createdAt;
    @Column(name="updated_at") private Instant updatedAt;
    @PrePersist void onCreate() { if (createdAt == null) createdAt=Instant.now(); updatedAt=createdAt; }
    @PreUpdate void onUpdate() { updatedAt=Instant.now(); }

    @Column(name="subtotal", precision=19, scale=4) private BigDecimal subtotal=BigDecimal.ZERO;
    @Column(name="total_usd", precision=19, scale=4) private BigDecimal totalUsd=BigDecimal.ZERO;
    @Column(name="submitted_at")
    private Instant submittedAt;

    @Column(name="approved_by")
    private Long approvedBy;

    @Column(name="approved_at")
    private Instant approvedAt;

    @Column(name="rejection_reason", length=500)
    private String rejectionReason;

    @Column(name="received_at")
    private Instant receivedAt;

    @Column(name="cancelled_at")
    private Instant cancelledAt;

}