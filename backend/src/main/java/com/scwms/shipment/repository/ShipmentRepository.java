package com.scwms.shipment.repository;

import com.scwms.shipment.entity.Shipment;
import org.springframework.data.jpa.repository.JpaRepository;
public interface ShipmentRepository extends JpaRepository<Shipment, Long> {}
