package com.scwms.user.entity;

import jakarta.persistence.*;
import java.time.*;
import java.math.BigDecimal;
import lombok.*;
import lombok.experimental.Accessors;
import com.scwms.common.domain.*;
import com.scwms.common.persistence.BaseEntity;
@Getter @Setter @Accessors(fluent=true, chain=true) @NoArgsConstructor
@Entity @Table(name="employees")
public class Employee extends BaseEntity {
    @Column(name="full_name", length=255) private String fullName;
    @Column(name="email", length=255) private String email;
    @Column(name="password_hash", length=255) private String passwordHash;
    @Enumerated(EnumType.STRING) @org.hibernate.annotations.JdbcTypeCode(org.hibernate.type.SqlTypes.VARCHAR) @Column(name="role", length=32) private Role role;
    @Enumerated(EnumType.STRING) @org.hibernate.annotations.JdbcTypeCode(org.hibernate.type.SqlTypes.VARCHAR) @Column(name="status", length=32) private RecordStatus status;
    @Column(name="must_change_password") private Boolean mustChangePassword;
    @Column(name="last_password_changed_at") private Instant lastPasswordChangedAt;
    @Version @Column(name="version") private Long version;
    @Column(name="created_at") private Instant createdAt;
    @Column(name="updated_at") private Instant updatedAt;
    @PrePersist void onCreate() { if (createdAt == null) createdAt=Instant.now(); updatedAt=createdAt; }
    @PreUpdate void onUpdate() { updatedAt=Instant.now(); }
    @Column(name="last_login_at")
    private Instant lastLoginAt;
}