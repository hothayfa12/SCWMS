package com.scwms.sales.repository;

import com.scwms.sales.entity.SalesOrderItem;
import org.springframework.data.jpa.repository.JpaRepository;
public interface SalesOrderItemRepository extends JpaRepository<SalesOrderItem, Long> {}
