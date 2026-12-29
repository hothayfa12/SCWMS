package com.scwms.supplier;

import com.scwms.supplier.dto.SupplierRequests.*;
import com.scwms.supplier.entity.*;
import com.scwms.catalog.entity.Product;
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
@Service("supplierService") @Transactional
public class SupplierServiceImpl implements SupplierService {
    private final Store db;
    private final Actor actor;
    private final References refs;
    private final AuditService audit;
    public SupplierServiceImpl(Store db,Actor actor,References refs,AuditService audit) {
        this.db=db;
        this.actor=actor;
        this.refs=refs;
        this.audit=audit;
    }
    private Map<String,Object> view(Supplier s) {
        return m("id",id(s.id()),"name",s.name(),"contactPerson",s.contactPerson(),"email",s.email(),"phone",s.phone(),"address",s.address(),"notes",s.notes(),"status",s.status(),"version",s.version(),"createdAt",s.createdAt(),"updatedAt",s.updatedAt());
    }
    @Override public Map<String,Object> list(Map<String,String> q) {
        actor.require(Role.ADMIN,Role.PO);
        var f=new Filter().search(q.get("q"),"name","email","contactPerson");
        if(q.containsKey("status"))f.eq("status",en(RecordStatus.class,q.get("status")));
        return db.page(Supplier.class,f,q,Set.of("name","status","createdAt"),this::view);
    }
    @Override public Map<String,Object> get(Long id) {
        actor.require(Role.ADMIN,Role.PO);
        return view(db.get(Supplier.class,id));
    }
    @Override public Map<String,Object> save(Long id,Write r) {
        actor.require(Role.PO);
        var s=id==null?new Supplier().code("SUP-"+java.util.UUID.randomUUID().toString().replace("-", "").substring(0,16)):db.lock(Supplier.class,id);
        if(id!=null)version(s.version(),r.expectedVersion());
        if(id==null||r.name()!=null)s.name(text(r.name(),180));
        if(id==null||r.contactPerson()!=null)s.contactPerson(text(r.contactPerson(),160));
        if(id==null||r.email()!=null)s.email(email(r.email()));
        if(id==null||r.phone()!=null)s.phone(text(r.phone(),40));
        if(id==null||r.status()!=null)s.status(en(RecordStatus.class,r.status()));
        if(r.address()!=null)s.address(optional(r.address(),500));
        if(r.notes()!=null)s.notes(optional(r.notes(),1000));
        if(id==null)db.add(s);
        db.flush();
        audit.record(id==null?"SUPPLIER_CREATE":"SUPPLIER_UPDATE","SUPPLIER",s.id(),null,null,null);
        return view(s);
    }
    private Map<String,Object> offer(SupplierProduct s) {
        return m("id",id(s.id()),"supplierId",id(s.supplierId()),"supplier",refs.supplier(s.supplierId()),"productId",id(s.productId()),"product",refs.product(s.productId()),"unitPrice",dec(s.unitPrice()),"currency",s.currency(),"leadTimeDays",s.leadTimeDays());
    }
    @Override public Map<String,Object> offers(Long supplier,Map<String,String> q) {
        actor.require(Role.ADMIN,Role.PO);
        if(supplier!=null)db.get(Supplier.class,supplier);
        var f=new Filter().eq("supplierId",supplier);
        if(q.containsKey("productId"))f.eq("productId",key(q.get("productId")));
        return db.page(SupplierProduct.class,f,q,Set.of("unitPrice","leadTimeDays","currency"),this::offer);
    }
    @Override public Map<String,Object> saveOffer(Long supplier,Long link,Offer r) {
        actor.require(Role.PO);
        var s=db.lock(Supplier.class,supplier);
        state(s.status()==RecordStatus.ACTIVE);
        var x=link==null?new SupplierProduct().supplierId(supplier):db.lock(SupplierProduct.class,link);
        if(!supplier.equals(x.supplierId()))throw ApiException.missing();
        if(link==null||r.productId()!=null) {
            var p=db.get(Product.class,key(r.productId()));
            state(p.status()==RecordStatus.ACTIVE);
            x.productId(p.id());
        }
        if(link==null||r.unitPrice()!=null)x.unitPrice(money(r.unitPrice()));
        if(link==null||r.currency()!=null)x.currency(currency(r.currency()));
        if(link==null||r.leadTimeDays()!=null) {
            if(r.leadTimeDays()==null||r.leadTimeDays()<0||r.leadTimeDays()>3650)throw ApiException.bad("Invalid lead time");
            x.leadTimeDays(r.leadTimeDays());
        }
        if(link==null)db.add(x);
        db.flush();
        audit.record("SUPPLIER_OFFER_SAVE","SUPPLIER_PRODUCT",x.id(),null,null,null);
        return offer(x);
    }
    @Override public void deleteOffer(Long supplier,Long link) {
        actor.require(Role.PO);
        var x=db.lock(SupplierProduct.class,link);
        if(!supplier.equals(x.supplierId()))throw ApiException.missing();
        db.remove(x);
        db.flush();
        audit.record("SUPPLIER_OFFER_DELETE","SUPPLIER_PRODUCT",link,null,null,null);
    }
}
