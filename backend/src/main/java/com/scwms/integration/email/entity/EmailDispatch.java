package com.scwms.integration.email.entity;

import jakarta.persistence.*;
import java.time.Instant;
import lombok.*;
import lombok.experimental.Accessors;
import com.scwms.common.persistence.BaseEntity;
@Getter @Setter @Accessors(fluent=true,chain=true) @NoArgsConstructor
@Entity @Table(name="purchase_email_dispatches")
public class EmailDispatch extends BaseEntity {
    @Column(name="order_id") private Long orderId;
    @Column(name="supplier_id") private Long supplierId;
    @Column(name="recipient") private String recipient;
    @Column(name="subject") private String subject;
    @Column(name="content",columnDefinition="TEXT") private String content;
    @Column(name="status",length=20) private String status;
    @Column(name="message_id") private String messageId;
    @Column(name="thread_id") private String threadId;
    @Column(name="created_at") private Instant createdAt;
    @Column(name="attempted_at") private Instant attemptedAt;
    @Column(name="sent_at") private Instant sentAt;
    @Column(name="mongo_synced") private Boolean mongoSynced;
}