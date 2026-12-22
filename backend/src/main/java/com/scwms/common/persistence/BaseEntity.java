package com.scwms.common.persistence;

import jakarta.persistence.*;
import lombok.Getter;
import lombok.Setter;
import lombok.experimental.Accessors;
@Getter @Setter @Accessors(fluent=true, chain=true)
@MappedSuperclass
public abstract class BaseEntity {
    @Id @GeneratedValue(strategy=GenerationType.IDENTITY)
    private Long id;
}