package com.scwms.customer.repository;

import com.scwms.customer.entity.CustomerAddress;
import org.springframework.data.jpa.repository.JpaRepository;
public interface CustomerAddressRepository extends JpaRepository<CustomerAddress, Long> {}
