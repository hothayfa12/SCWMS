package com.scwms.audit.entity;

import jakarta.persistence.*;
import java.time.*;
import java.math.BigDecimal;
import lombok.*;
import lombok.experimental.Accessors;
import com.scwms.common.domain.*;
import com.scwms.common.persistence.BaseEntity;
@Getter @Setter @Accessors(fluent=true, chain=true) @NoArgsConstructor
@Entity @Table(name="audit_events")
public class AuditEvent extends BaseEntity {
    @Column(name="actor_id") private Long actorId;
    @Column(name="action", length=255) private String action;
    @Column(name="entity_type", length=255) private String entityType;
    @Column(name="entity_id") private Long entityId;
    @Column(name="warehouse_id") private Long warehouseId;
    @Column(name="reference", length=255) private String referenceNumber;
    @org.hibernate.annotations.JdbcTypeCode(org.hibernate.type.SqlTypes.JSON) @Column(name="details", columnDefinition="JSON") private java.util.Map<String,Object> detailsJson;
    public String details() {
        if(detailsJson==null)return null;
        Object message=detailsJson.get("message");
        return message instanceof String s?s:detailsJson.toString();
    }
    public AuditEvent details(String value) {
        detailsJson=value==null?null:java.util.Map.of("message",value);
        return this;
    }
    @Column(name="created_at") private Instant at;
}