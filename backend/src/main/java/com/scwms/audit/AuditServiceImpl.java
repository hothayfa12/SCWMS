package com.scwms.audit;

import com.scwms.audit.entity.AuditEvent;
import com.scwms.common.persistence.Store;
import com.scwms.security.Actor;
import org.springframework.stereotype.Service;
import java.time.Instant;
@Service("auditService")
public class AuditServiceImpl implements AuditService {
    private final Store db;
    private final Actor actor;
    public AuditServiceImpl(Store db,Actor actor) {
        this.db=db;
        this.actor=actor;
    }
    @Override public void record(String action,String entity,Long id,Long warehouse,String reference,String details) {
        db.add(new AuditEvent().actorId(actor.id()).action(action).entityType(entity).entityId(id).warehouseId(warehouse).referenceNumber(reference).details(details).at(Instant.now()));
    }
}
