package com.scwms.procurement.repository;

import com.scwms.procurement.entity.ReceiptItem;
import org.springframework.data.jpa.repository.JpaRepository;
public interface ReceiptItemRepository extends JpaRepository<ReceiptItem, Long> {}
