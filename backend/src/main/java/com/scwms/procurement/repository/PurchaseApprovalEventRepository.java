package com.scwms.procurement.repository;

import com.scwms.procurement.entity.PurchaseApprovalEvent;
import org.springframework.data.jpa.repository.JpaRepository;
public interface PurchaseApprovalEventRepository extends JpaRepository<PurchaseApprovalEvent, Long> {}
