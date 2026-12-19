package com.scwms.procurement.repository;

import com.scwms.procurement.entity.PurchaseOrderItem;
import org.springframework.data.jpa.repository.JpaRepository;
public interface PurchaseOrderItemRepository extends JpaRepository<PurchaseOrderItem, Long> {}
