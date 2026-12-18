package com.scwms.audit.repository;

import com.scwms.audit.entity.AuditEvent;
import org.springframework.data.jpa.repository.JpaRepository;
public interface AuditEventRepository extends JpaRepository<AuditEvent, Long> {}
