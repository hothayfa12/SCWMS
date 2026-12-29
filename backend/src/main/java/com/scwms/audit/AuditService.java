package com.scwms.audit;

/** Contract for AuditService; implemented by Spring-managed AuditServiceImpl. */
public interface AuditService {
    void record(String action,String entity,Long id,Long warehouse,String reference,String details);

}
