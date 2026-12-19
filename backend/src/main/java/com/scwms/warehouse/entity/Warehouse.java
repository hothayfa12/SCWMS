package com.scwms.warehouse.entity;

import jakarta.persistence.*;
import java.time.*;
import java.math.BigDecimal;
import lombok.*;
import lombok.experimental.Accessors;
import com.scwms.common.domain.*;
import com.scwms.common.persistence.BaseEntity;
@Getter @Setter @Accessors(fluent=true, chain=true) @NoArgsConstructor
@Entity @Table(name="warehouses")
public class Warehouse extends BaseEntity {
    @Column(name="name", length=255) private String name;
    @Column(name="address", length=500) private String address;
    @Column(name="code", length=255) private String code;
    @Enumerated(EnumType.STRING) @org.hibernate.annotations.JdbcTypeCode(org.hibernate.type.SqlTypes.VARCHAR) @Column(name="status", length=32) private RecordStatus status;
    @Version @Column(name="version") private Long version;
    @Column(name="created_at") private Instant createdAt;
    @Column(name="updated_at") private Instant updatedAt;
    @PrePersist void onCreate() { if (createdAt == null) createdAt=Instant.now(); updatedAt=createdAt; }
    @PreUpdate void onUpdate() { updatedAt=Instant.now(); }

}