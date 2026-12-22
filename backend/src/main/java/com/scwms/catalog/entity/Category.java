package com.scwms.catalog.entity;

import jakarta.persistence.*;
import java.time.*;
import java.math.BigDecimal;
import lombok.*;
import lombok.experimental.Accessors;
import com.scwms.common.domain.*;
import com.scwms.common.persistence.BaseEntity;
@Getter @Setter @Accessors(fluent=true, chain=true) @NoArgsConstructor
@Entity @Table(name="categories")
public class Category extends BaseEntity {
    @Column(name="name", length=255) private String name;
    @Column(name="code", length=255) private String code;
}