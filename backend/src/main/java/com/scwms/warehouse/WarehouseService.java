package com.scwms.warehouse;

import com.scwms.warehouse.entity.Warehouse;
import com.scwms.common.*;
import com.scwms.common.domain.*;
import com.scwms.common.persistence.Store;
import com.scwms.common.persistence.Store.Filter;
import com.scwms.security.Actor;
import com.scwms.audit.AuditService;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import java.util.*;
import static com.scwms.common.Api.*;
@Service @Transactional
public class WarehouseService {
    private final Store db;
    private final Actor actor;
    private final AuditService audit;
    public WarehouseService(Store db,Actor actor,AuditService audit) {
        this.db=db;
        this.actor=actor;
        this.audit=audit;
    }
    public record Write(String name,String address,String status,String code,Long expectedVersion) {
    }
    private Map<String,Object> view(Warehouse w) {
        return m("id",id(w.id()),"name",w.name(),"address",w.address(),"status",w.status(),"code",w.code(),"version",w.version());
    }
    public Map<String,Object> list(Map<String,String> q) {
        var f=new Filter().in("id",actor.scope()).search(q.get("q"),"name","code","address");
        if(q.containsKey("status"))f.eq("status",en(RecordStatus.class,q.get("status")));
        return db.page(Warehouse.class,f,q,Set.of("name","code","status"),this::view);
    }
    public Map<String,Object> get(Long id) {
        actor.warehouse(id);
        return view(db.get(Warehouse.class,id));
    }
    public Map<String,Object> save(Long id,Write r) {
        actor.require(Role.ADMIN);
        var w=id==null?new Warehouse():db.lock(Warehouse.class,id);
        if(id!=null&&r.expectedVersion()!=null)version(w.version(),r.expectedVersion());
        if(id==null||r.name()!=null)w.name(text(r.name(),160));
        if(id==null||r.address()!=null)w.address(text(r.address(),500));
        if(id==null||r.status()!=null)w.status(en(RecordStatus.class,r.status()));
        if(id==null||r.code()!=null)w.code(r.code()==null?number("WH"):text(r.code(),40));
        if(id==null)db.add(w);
        db.flush();
        audit.record(id==null?"WAREHOUSE_CREATE":"WAREHOUSE_UPDATE","WAREHOUSE",w.id(),w.id(),w.code(),null);
        return view(w);
    }
}
