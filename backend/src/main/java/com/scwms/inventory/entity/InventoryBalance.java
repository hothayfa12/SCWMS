package com.scwms.inventory.entity;

import jakarta.persistence.*;
import java.time.*;
import java.math.BigDecimal;
import lombok.*;
import lombok.experimental.Accessors;
import com.scwms.common.domain.*;
import com.scwms.common.persistence.BaseEntity;
@Getter @Setter @Accessors(fluent=true, chain=true) @NoArgsConstructor
@Entity @Table(name="inventory_balances")
public class InventoryBalance extends BaseEntity {
    @Column(name="product_id") private Long productId;
    @Column(name="warehouse_id") private Long warehouseId;
    @Column(name="usable_physical", precision=15, scale=3) private BigDecimal usablePhysical;
    @Column(name="reserved", precision=15, scale=3) private BigDecimal reserved;
    @Column(name="damaged", precision=15, scale=3) private BigDecimal damaged;
    @Version @Column(name="version") private Long version;
}