package com.scwms.procurement.repository;

import com.scwms.procurement.entity.Receipt;
import org.springframework.data.jpa.repository.JpaRepository;
public interface ReceiptRepository extends JpaRepository<Receipt, Long> {}
