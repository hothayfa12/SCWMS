package com.scwms.catalog.entity;

import jakarta.persistence.*;
import java.time.*;
import java.math.BigDecimal;
import lombok.*;
import lombok.experimental.Accessors;
import com.scwms.common.domain.*;
import com.scwms.common.persistence.BaseEntity;
@Getter @Setter @Accessors(fluent=true, chain=true) @NoArgsConstructor
@Entity @Table(name="products")
public class Product extends BaseEntity {
    @Column(name="sku", length=255) private String sku;
    @Column(name="name", length=255) private String name;
    @Column(name="category_id") private Long categoryId;
    @Column(name="unit_id") private Long unitId;
    @Column(name="sale_price", precision=19, scale=4) private BigDecimal salePrice;
    @Column(name="currency", length=255) private String currency;
    @Column(name="low_stock_threshold", precision=15, scale=3) private BigDecimal lowStockThreshold;
    @Column(name="description", length=1000) private String description;
    @Enumerated(EnumType.STRING) @org.hibernate.annotations.JdbcTypeCode(org.hibernate.type.SqlTypes.VARCHAR) @Column(name="status", length=32) private RecordStatus status;
    @Version @Column(name="version") private Long version;
    @Column(name="created_at") private Instant createdAt;
    @Column(name="updated_at") private Instant updatedAt;
    @PrePersist void onCreate() { if (createdAt == null) createdAt=Instant.now(); updatedAt=createdAt; }
    @PreUpdate void onUpdate() { updatedAt=Instant.now(); }

}