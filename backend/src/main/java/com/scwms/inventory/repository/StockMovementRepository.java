package com.scwms.inventory.repository;

import com.scwms.inventory.entity.StockMovement;
import org.springframework.data.jpa.repository.JpaRepository;
public interface StockMovementRepository extends JpaRepository<StockMovement, Long> {}
