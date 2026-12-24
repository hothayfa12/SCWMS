package com.scwms.sales.entity;

import jakarta.persistence.*;
import java.time.*;
import java.math.BigDecimal;
import lombok.*;
import lombok.experimental.Accessors;
import com.scwms.common.domain.*;
import com.scwms.common.persistence.BaseEntity;
@Getter @Setter @Accessors(fluent=true, chain=true) @NoArgsConstructor
@Entity @Table(name="sales_orders")
public class SalesOrder extends BaseEntity {
    @Column(name="customer_id") private Long customerId;
    @Column(name="warehouse_id") private Long warehouseId;
    @Column(name="created_by") private Long createdBy;
    @Column(name="order_number", length=255) private String orderNumber;
    @Enumerated(EnumType.STRING) @org.hibernate.annotations.JdbcTypeCode(org.hibernate.type.SqlTypes.VARCHAR) @Column(name="status", length=32) private SalesStatus status;
    @Column(name="currency", length=255) private String currency;
    @Column(name="total", precision=19, scale=4) private BigDecimal total;
    public String addressSnapshot() {
        if(deliveryAddressSnapshot==null)return null;
        String address=deliveryAddressSnapshot.get("address");
        if(address!=null)return address;
        return String.join(", ",java.util.stream.Stream.of(deliveryAddressSnapshot.get("line1"),deliveryAddressSnapshot.get("city"),deliveryAddressSnapshot.get("country")).filter(java.util.Objects::nonNull).toList());
    }
    public SalesOrder addressSnapshot(String value) {
        deliveryAddressSnapshot=value==null?null:java.util.Map.of("address",value);
        return this;
    }
    @Column(name="contact_name_snapshot", length=160) private String contactNameSnapshot;
    @Column(name="contact_phone_snapshot", length=40) private String contactPhoneSnapshot;
    @Column(name="notes", length=1000) private String notes;
    @Column(name="cancel_reason", length=1000) private String cancellationReason;
    @Version @Column(name="version") private Long version;
    @Column(name="created_at") private Instant createdAt;
    @Column(name="updated_at") private Instant updatedAt;
    @PrePersist void onCreate() { if (createdAt == null) createdAt=Instant.now(); updatedAt=createdAt; }
    @PreUpdate void onUpdate() { updatedAt=Instant.now(); }

    @Column(name="subtotal", precision=19, scale=4) private BigDecimal subtotal=BigDecimal.ZERO;
    @org.hibernate.annotations.JdbcTypeCode(org.hibernate.type.SqlTypes.JSON) @Column(name="delivery_address_snapshot", columnDefinition="JSON") private java.util.Map<String,String> deliveryAddressSnapshot;
    @Column(name="cancelled_by")
    private Long cancelledBy;

    @Column(name="cancelled_at")
    private Instant cancelledAt;

}