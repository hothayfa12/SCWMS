package com.scwms.audit;

import com.scwms.audit.entity.AuditEvent;
import com.scwms.security.Actor;
import com.scwms.common.References;
import com.scwms.common.domain.Role;
import com.scwms.common.persistence.Store;
import com.scwms.common.persistence.Store.Filter;
import com.scwms.inventory.InventoryService;
import org.springframework.web.bind.annotation.*;
import org.springframework.transaction.annotation.Transactional;
import java.time.ZoneOffset;
import java.util.*;
import static com.scwms.common.Api.*;
@RestController @RequestMapping("/api/v1/audit-log")
public class AuditController {
    private final Store db;
    private final Actor actor;
    private final References refs;
    public AuditController(Store db,Actor actor,References refs) {
        this.db=db;
        this.actor=actor;
        this.refs=refs;
    }
    @GetMapping @Transactional(readOnly=true) public Map<String,Object> list(@RequestParam Map<String,String> q) {
        actor.require(Role.ADMIN);
        var f=new Filter().eq("action",q.get("action")).eq("entityType",q.get("entityType")).search(q.get("reference"),"referenceNumber");
        if(q.containsKey("actorId"))f.eq("actorId",key(q.get("actorId")));
        if(q.containsKey("from"))f.compare("at",">=",InventoryService.date(q.get("from")).atStartOfDay(ZoneOffset.UTC).toInstant());
        if(q.containsKey("to"))f.compare("at","<",InventoryService.date(q.get("to")).plusDays(1).atStartOfDay(ZoneOffset.UTC).toInstant());
        return db.page(AuditEvent.class,f,q,Set.of("at","action","entityType"),x->m("id",id(x.id()),"timestamp",x.at(),"actorId",id(x.actorId()),"actorName",x.actorId()==null?null:refs.employee(x.actorId()).get("name"),"action",x.action(),"entityType",x.entityType(),"referenceId",id(x.entityId()),"referenceNumber",x.referenceNumber(),"warehouseId",id(x.warehouseId()),"details",x.details()));
    }
}
