package com.scwms.supplier.entity;

import jakarta.persistence.*;
import java.time.*;
import java.math.BigDecimal;
import lombok.*;
import lombok.experimental.Accessors;
import com.scwms.common.domain.*;
import com.scwms.common.persistence.BaseEntity;
@Getter @Setter @Accessors(fluent=true, chain=true) @NoArgsConstructor
@Entity @Table(name="supplier_products")
public class SupplierProduct extends BaseEntity {
    @Column(name="supplier_id") private Long supplierId;
    @Column(name="product_id") private Long productId;
    @Column(name="unit_price", precision=19, scale=4) private BigDecimal unitPrice;
    @Column(name="currency", length=255) private String currency;
    @Column(name="lead_time_days") private Integer leadTimeDays;
}