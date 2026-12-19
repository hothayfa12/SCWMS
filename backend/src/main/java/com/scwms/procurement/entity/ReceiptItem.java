package com.scwms.procurement.entity;

import jakarta.persistence.*;
import java.time.*;
import java.math.BigDecimal;
import lombok.*;
import lombok.experimental.Accessors;
import com.scwms.common.domain.*;
import com.scwms.common.persistence.BaseEntity;
@Getter @Setter @Accessors(fluent=true, chain=true) @NoArgsConstructor
@Entity @Table(name="receipt_items")
public class ReceiptItem extends BaseEntity {
    @Column(name="receipt_id") private Long receiptId;
    @Column(name="purchase_order_item_id") private Long poItemId;
    @Column(name="accepted_qty", precision=15, scale=3) private BigDecimal acceptedQty;
    @Column(name="damaged_qty", precision=15, scale=3) private BigDecimal damagedQty;
    @Column(name="notes", length=1000) private String inspectionNotes;
    @Column(name="product_id") private Long productId;
}