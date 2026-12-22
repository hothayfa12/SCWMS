package com.scwms.customer.entity;

import jakarta.persistence.*;
import java.time.*;
import java.math.BigDecimal;
import lombok.*;
import lombok.experimental.Accessors;
import com.scwms.common.domain.*;
import com.scwms.common.persistence.BaseEntity;
@Getter @Setter @Accessors(fluent=true, chain=true) @NoArgsConstructor
@Entity @Table(name="customer_addresses")
public class CustomerAddress extends BaseEntity {
    @Column(name="customer_id") private Long customerId;
    @Column(name="line1", length=500) private String address;
    @Column(name="city", length=255) private String city;
    @Column(name="country", length=255) private String country;
    @Column(name="label", length=255) private String label;
}