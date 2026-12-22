package com.scwms.inventory.repository;

import com.scwms.inventory.entity.InventoryBalance;
import org.springframework.data.jpa.repository.JpaRepository;
public interface InventoryBalanceRepository extends JpaRepository<InventoryBalance, Long> {}
