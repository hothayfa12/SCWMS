package com.scwms.sales.repository;

import com.scwms.sales.entity.SalesOrder;
import org.springframework.data.jpa.repository.JpaRepository;
public interface SalesOrderRepository extends JpaRepository<SalesOrder, Long> {}
