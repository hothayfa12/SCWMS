package com.scwms.catalog;

import com.scwms.catalog.dto.CatalogRequests.*;
import com.scwms.catalog.entity.*;
import com.scwms.inventory.entity.InventoryBalance;
import com.scwms.supplier.entity.SupplierProduct;
import com.scwms.procurement.entity.PurchaseOrderItem;
import com.scwms.sales.entity.SalesOrderItem;
import com.scwms.common.*;
import com.scwms.common.domain.*;
import com.scwms.common.persistence.Store;
import com.scwms.common.persistence.Store.Filter;
import com.scwms.security.Actor;
import com.scwms.audit.AuditService;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import java.util.*;
import java.math.BigDecimal;
import static com.scwms.common.Api.*;
@Service("catalogService") @Transactional
public class CatalogServiceImpl implements CatalogService {
    private final Store db;
    private final Actor actor;
    private final References refs;
    private final AuditService audit;
    public CatalogServiceImpl(Store db,Actor actor,References refs,AuditService audit) {
        this.db=db;
        this.actor=actor;
        this.refs=refs;
        this.audit=audit;
    }
    @Override public Map<String,Object> product(Product x) {
        return m("id",id(x.id()),"sku",x.sku(),"name",x.name(),"categoryId",id(x.categoryId()),"unitId",id(x.unitId()),"category",refs.category(x.categoryId()),"unit",refs.unit(x.unitId()),"salePrice",dec(x.salePrice()),"currency",x.currency(),"status",x.status(),"lowStockThreshold",dec(x.lowStockThreshold()),"description",x.description(),"version",x.version(),"createdAt",x.createdAt(),"updatedAt",x.updatedAt());
    }
    @Override public Map<String,Object> list(Map<String,String> q) {
        var f=new Filter().search(q.get("q"),"sku","name");
        if(q.containsKey("categoryId"))f.eq("categoryId",key(q.get("categoryId")));
        if(q.containsKey("unitId"))f.eq("unitId",key(q.get("unitId")));
        if(q.containsKey("status"))f.eq("status",en(RecordStatus.class,q.get("status")));
        return db.page(Product.class,f,q,Set.of("sku","name","salePrice","status","createdAt"),this::product);
    }
    @Override public Map<String,Object> get(Long id) {
        return product(db.get(Product.class,id));
    }
    @Override public Map<String,Object> save(Long id,ProductWrite r) {
        actor.require(Role.PO);
        Product x=id==null?new Product():db.lock(Product.class,id);
        boolean create=id==null;
        if(!create)version(x.version(),r.expectedVersion());
        applyProductFields(x,id,r);
        if(create)db.add(x);
        db.flush();
        audit.record(create?"PRODUCT_CREATE":"PRODUCT_UPDATE","PRODUCT",x.id(),null,x.sku(),null);
        return product(x);
    }
    // Shared validation for create/update and the non-persisting CSV preview.
    private void applyProductFields(Product x,Long id,ProductWrite r) {
        boolean create=id==null;
        if(create||r.sku()!=null)x.sku(text(r.sku(),64));
        if(create||r.name()!=null)x.name(text(r.name(),180));
        if(create||r.categoryId()!=null)x.categoryId(db.get(Category.class,key(r.categoryId())).id());
        if(create||r.unitId()!=null) {
            Long u=db.get(Unit.class,key(r.unitId())).id();
            if(!create&&!Objects.equals(u,x.unitId())&&(db.count(InventoryBalance.class,"e.productId=:id",Map.of("id",id))>0||db.count(PurchaseOrderItem.class,"e.productId=:id",Map.of("id",id))>0||db.count(SalesOrderItem.class,"e.productId=:id",Map.of("id",id))>0))throw ApiException.conflict("LINKED_RECORD","Unit cannot change after product use");
            x.unitId(u);
        }
        if(create||r.salePrice()!=null)x.salePrice(money(r.salePrice()));
        if(create||r.status()!=null)x.status(en(RecordStatus.class,r.status()));
        if(create||r.currency()!=null)x.currency(usd(r.currency()==null?"USD":r.currency()));
        if(create||r.lowStockThreshold()!=null)x.lowStockThreshold(r.lowStockThreshold()==null?BigDecimal.ZERO:nonnegativeQty(r.lowStockThreshold()));
        if(r.description()!=null)x.description(optional(r.description(),1000));
    }
    @Override @Transactional(readOnly=true)
    public void validateNewProduct(ProductWrite request) {
        actor.require(Role.PO);
        Product candidate=new Product();
        applyProductFields(candidate,null,request);
        if(db.count(Product.class,"e.sku=:sku",Map.of("sku",candidate.sku()))>0)
            throw ApiException.conflict("DUPLICATE_SKU","SKU already exists");
    }
    @Override public void delete(Long id) {
        actor.require(Role.PO);
        var x=db.lock(Product.class,id);
        db.remove(x);
        db.flush();
        audit.record("PRODUCT_DELETE","PRODUCT",id,null,x.sku(),null);
    }
    @Override public Map<String,Object> categories(Map<String,String> q) {
        return db.page(Category.class,new Filter().search(q.get("q"),"name"),q,Set.of("name"),x->m("id",id(x.id()),"name",x.name(),"code",x.code()));
    }
    @Override public Map<String,Object> units(Map<String,String> q) {
        return db.page(Unit.class,new Filter().search(q.get("q"),"name","code"),q,Set.of("name","code"),x->m("id",id(x.id()),"name",x.name(),"code",x.code(),"quantityScale",x.quantityScale()));
    }
    @Override public Map<String,Object> category(Long id,NamedRecordWrite r) {
        actor.require(Role.PO);
        var x=id==null?new Category():db.lock(Category.class,id);
        if(id==null||r.name()!=null)x.name(text(r.name(),100));
        if(r.code()!=null)x.code(optional(r.code(),30));
        if(id==null)db.add(x);
        db.flush();
        audit.record(id==null?"CREATE":"UPDATE","CATEGORY",x.id(),null,null,null);
        return m("id",id(x.id()),"name",x.name(),"code",x.code());
    }
    @Override public Map<String,Object> unit(Long id,NamedRecordWrite r) {
        actor.require(Role.PO);
        var x=id==null?new Unit():db.lock(Unit.class,id);
        if(id==null||r.name()!=null)x.name(text(r.name(),80));
        if(id==null||r.code()!=null)x.code(text(r.code(),20));
        if(id==null||r.quantityScale()!=null) {
            int s=r.quantityScale()==null?0:r.quantityScale();
            if(s<0||s>3)throw ApiException.bad("Invalid quantity scale");
            if(id!=null&&!Objects.equals(s,x.quantityScale())&&db.count(Product.class,"e.unitId=:id",Map.of("id",id))>0)throw ApiException.conflict("LINKED_RECORD","Scale cannot change after unit use");
            x.quantityScale(s);
        }
        if(id==null)db.add(x);
        db.flush();
        audit.record(id==null?"CREATE":"UPDATE","UNIT",x.id(),null,null,null);
        return m("id",id(x.id()),"name",x.name(),"code",x.code(),"quantityScale",x.quantityScale());
    }
    @Override public void deleteCategory(Long id) {
        actor.require(Role.PO);
        db.remove(db.lock(Category.class,id));
        db.flush();
        audit.record("DELETE","CATEGORY",id,null,null,null);
    }
    @Override public void deleteUnit(Long id) {
        actor.require(Role.PO);
        db.remove(db.lock(Unit.class,id));
        db.flush();
        audit.record("DELETE","UNIT",id,null,null,null);
    }
}
