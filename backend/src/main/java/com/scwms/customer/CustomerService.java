package com.scwms.customer;

import com.scwms.customer.entity.*;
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
public class CustomerService {
    public record Address(String id,String address,String city,String country,String label) {
    }
    public record Write(String name,String contactPerson,String email,String phone,String status,List<Address> addresses,String notes,Long expectedVersion) {
    }
    private final Store db;
    private final Actor actor;
    private final AuditService audit;
    public CustomerService(Store db,Actor actor,AuditService audit) {
        this.db=db;
        this.actor=actor;
        this.audit=audit;
    }
    private Map<String,Object> address(CustomerAddress a) {
        return m("id",id(a.id()),"address",a.address(),"city",a.city(),"country",a.country(),"label",a.label());
    }
    private Map<String,Object> view(Customer c) {
        return m("id",id(c.id()),"name",c.name(),"contactPerson",c.contactPerson(),"email",c.email(),"phone",c.phone(),"status",c.status(),"notes",c.notes(),"version",c.version(),"addresses",db.all(CustomerAddress.class,"e.customerId=:id",Map.of("id",c.id())).stream().map(this::address).toList());
    }
    public Map<String,Object> list(Map<String,String> q) {
        actor.require(Role.ADMIN,Role.SO);
        var f=new Filter().search(q.get("q"),"name","contactPerson","email","phone");
        if(q.containsKey("status"))f.eq("status",en(RecordStatus.class,q.get("status")));
        return db.page(Customer.class,f,q,Set.of("name","status","createdAt"),this::view);
    }
    public Map<String,Object> get(Long id) {
        actor.require(Role.ADMIN,Role.SO);
        return view(db.get(Customer.class,id));
    }
    public Map<String,Object> save(Long id,Write r) {
        actor.require(Role.SO);
        var c=id==null?new Customer().code("CUS-"+java.util.UUID.randomUUID().toString().replace("-", "").substring(0,16)):db.lock(Customer.class,id);
        if(id!=null&&r.expectedVersion()!=null)version(c.version(),r.expectedVersion());
        if(id==null||r.name()!=null)c.name(text(r.name(),180));
        if(id==null||r.contactPerson()!=null)c.contactPerson(text(r.contactPerson(),160));
        if(id==null||r.email()!=null)c.email(email(r.email()));
        if(id==null||r.phone()!=null)c.phone(text(r.phone(),40));
        if(id==null||r.status()!=null)c.status(en(RecordStatus.class,r.status()==null?"ACTIVE":r.status()));
        if(r.notes()!=null)c.notes(optional(r.notes(),1000));
        if(id==null)db.add(c);
        if(id==null||r.addresses()!=null) {
            var addresses=items(r.addresses());
            var existing=db.all(CustomerAddress.class,"e.customerId=:id",Map.of("id",c.id()));
            var keep=new HashSet<Long>();
            for(var a:addresses) {
                var x=a.id()==null?new CustomerAddress().customerId(c.id()):db.lock(CustomerAddress.class,key(a.id()));
                if(!c.id().equals(x.customerId()))throw ApiException.missing();
                x.address(text(a.address(),500)).city(optional(a.city(),100)).country(optional(a.country(),100)).label(a.label()==null?"Main":optional(a.label(),80));
                if(a.id()==null)db.add(x);
                if(!keep.add(x.id()))throw ApiException.bad("Duplicate address");
            }
            for(var x:existing)if(!keep.contains(x.id()))db.remove(x);
            c.updatedAt(java.time.Instant.now());
        }
        db.flush();
        audit.record(id==null?"CUSTOMER_CREATE":"CUSTOMER_UPDATE","CUSTOMER",c.id(),null,null,null);
        return view(c);
    }
    public void delete(Long id) {
        actor.require(Role.SO);
        var c=db.lock(Customer.class,id);
        db.all(CustomerAddress.class,"e.customerId=:id",Map.of("id",id)).forEach(db::remove);
        db.remove(c);
        db.flush();
        audit.record("CUSTOMER_DELETE","CUSTOMER",id,null,null,null);
    }
}
