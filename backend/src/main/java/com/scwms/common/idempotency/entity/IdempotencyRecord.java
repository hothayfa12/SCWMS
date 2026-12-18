package com.scwms.common.idempotency.entity;

import jakarta.persistence.*;
import java.time.*;
import java.math.BigDecimal;
import lombok.*;
import lombok.experimental.Accessors;
import com.scwms.common.domain.*;
import com.scwms.common.persistence.BaseEntity;
@Getter @Setter @Accessors(fluent=true, chain=true) @NoArgsConstructor
@Entity @Table(name="idempotency_records")
public class IdempotencyRecord extends BaseEntity {
    @Column(name="actor_id") private Long actorId;
    @Column(name="operation", length=160) private String operation;
    @Column(name="request_key", length=128) private String requestKey;
    @Column(name="request_hash", length=64) private String requestHash;
    @Column(name="result_status") private Integer resultStatus;
    @Column(name="result_body", columnDefinition="LONGTEXT") private String resultBody;
    @Column(name="created_at") private Instant createdAt;
}