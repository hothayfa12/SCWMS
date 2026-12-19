package com.scwms.sales.repository;

import com.scwms.sales.entity.StockReservation;
import org.springframework.data.jpa.repository.JpaRepository;
public interface StockReservationRepository extends JpaRepository<StockReservation, Long> {}
