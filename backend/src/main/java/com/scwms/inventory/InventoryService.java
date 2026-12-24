package com.scwms.inventory;
import com.scwms.integration.notification.EmployeeNotificationService;
import com.scwms.inventory.entity.*;
import com.scwms.catalog.entity.*;
import com.scwms.warehouse.entity.Warehouse;
import com.scwms.procurement.entity.*;
import com.scwms.sales.entity.SalesOrder;
import com.scwms.common.*;
import com.scwms.common.domain.*;
import com.scwms.common.persistence.Store;
import com.scwms.common.persistence.Store.Filter;
import com.scwms.security.Actor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import java.math.BigDecimal;
import java.time.*;
import java.util.*;
import static com.scwms.common.Api.*;
@Service @Transactional
public class InventoryService {
    public static final BigDecimal ZERO=BigDecimal.ZERO.setScale(3);
    public static final Set<PurchaseStatus> INCOMING=Set.of(PurchaseStatus.AWAITING_CONFIRMATION,PurchaseStatus.CONFIRMED,PurchaseStatus.IN_TRANSIT,PurchaseStatus.PARTIALLY_RECEIVED);
    private final Store db;
    private final Actor actor;
    private final References refs;
    private final EmployeeNotificationService notifications;
    public InventoryService(Store db,Actor actor,References refs ,EmployeeNotificationService notifications) {
        this.db=db;
        this.actor=actor;
        this.refs=refs;
        this.notifications = notifications;
    }
    // All stock mutations must hold this warehouse row lock first; serializes creation of absent balances.
    public void lockWarehouse(Long w) {
        actor.warehouse(w);
        db.lock(Warehouse.class,w);
    }
    public InventoryBalance balance(Long w,Long p) {
        return db.first(InventoryBalance.class,"e.warehouseId=:w and e.productId=:p",m("w",w,"p",p)).map(x->db.lock(InventoryBalance.class,x.id())).orElseGet(()->db.add(new InventoryBalance().warehouseId(w).productId(p).usablePhysical(ZERO).reserved(ZERO).damaged(ZERO)));
    }
    public void change(InventoryBalance b,BigDecimal usable,BigDecimal reserved,BigDecimal damaged,String type,String source,Long sourceId,String eventKey) {
        var previousAvailable =
                b.usablePhysical().subtract(b.reserved());
        var u=b.usablePhysical().add(usable);
        var r=b.reserved().add(reserved);
        var d=b.damaged().add(damaged);
        StockRules.check(u,r,d);
        b.usablePhysical(u).reserved(r).damaged(d);
        var currentAvailable = u.subtract(r);

        if (currentAvailable.compareTo(previousAvailable) < 0) {

            var product = db.get(Product.class, b.productId());
            var threshold = product.lowStockThreshold();

            if (threshold != null
                    && previousAvailable.compareTo(threshold) > 0
                    && currentAvailable.compareTo(threshold) <= 0) {

                notifications.lowStock(
                        b.warehouseId(),
                        b.productId(),
                        product.name(),
                        currentAvailable,
                        eventKey
                );
            }
        }
        db.add(new StockMovement().balanceId(b.id()).productId(b.productId()).warehouseId(b.warehouseId()).type(type).sourceType(source).sourceId(sourceId).quantity(usable.signum()!=0?usable:reserved.signum()!=0?reserved:damaged).usableAfter(u).usableDelta(usable).reservedDelta(reserved).damagedDelta(damaged).eventKey(eventKey).actorId(actor.id()).at(Instant.now()));
    }
    public void ensureScale(Product p,BigDecimal q) {
        int scale=db.get(Unit.class,p.unitId()).quantityScale();
        try {
            q.setScale(scale,java.math.RoundingMode.UNNECESSARY);
        }
        catch(ArithmeticException e) {
            throw ApiException.bad("Quantity does not match unit precision");
        }
    }
    public BigDecimal incoming(Long w,Long p) {
        var orders=db.all(PurchaseOrder.class,"e.warehouseId=:w and e.status in :s",m("w",w,"s",INCOMING));
        if(orders.isEmpty())return ZERO;
        return db.all(PurchaseOrderItem.class,"e.poId in :ids and e.productId=:p",m("ids",orders.stream().map(PurchaseOrder::id).toList(),"p",p)).stream().map(i->i.quantity().subtract(i.acceptedQty()).subtract(i.damagedQty())).reduce(ZERO,BigDecimal::add);
    }
    private Map<String,Object> row(Long w,Product p,InventoryBalance b) {
        var u=b==null?ZERO:b.usablePhysical();
        var r=b==null?ZERO:b.reserved();
        var a=u.subtract(r);
        String status=a.signum()==0?"OUT_OF_STOCK":a.compareTo(p.lowStockThreshold())<=0?"LOW_STOCK":"IN_STOCK";
        return m("productId",id(p.id()),"sku",p.sku(),"productName",p.name(),"unit",db.get(Unit.class,p.unitId()).name(),"warehouseId",id(w),"warehouseName",db.get(Warehouse.class,w).name(),"usablePhysical",dec(u),"reserved",dec(r),"available",dec(a),"incoming",dec(incoming(w,p.id())),"damaged",dec(b==null?ZERO:b.damaged()),"lowStockThreshold",dec(p.lowStockThreshold()),"stockStatus",status);
    }
    private record StockKey(Long warehouseId,Long productId) {
    }
    public List<Map<String,Object>> rows(Map<String,String> q) {
        var wf=new Filter().in("id",actor.scope());
        if(q.containsKey("warehouseId")) {
            Long id=key(q.get("warehouseId"));
            actor.warehouse(id);
            wf.eq("id",id);
        }
        var pf=new Filter().search(q.get("q"),"sku","name");
        if(q.containsKey("productId"))pf.eq("id",key(q.get("productId")));
        var warehouses=db.all(Warehouse.class,wf.where(),wf.params());
        var products=db.all(Product.class,pf.where(),pf.params());
        if(warehouses.isEmpty()||products.isEmpty())return new ArrayList<>();
        if((long)warehouses.size()*products.size()>100000)throw ApiException.bad("Narrow inventory filters");
        var ws=warehouses.stream().map(Warehouse::id).toList();
        var ps=products.stream().map(Product::id).toList();
        var balances=new HashMap<StockKey,InventoryBalance>();
        for(var b:db.all(InventoryBalance.class,"e.warehouseId in :w and e.productId in :p",m("w",ws,"p",ps)))balances.put(new StockKey(b.warehouseId(),b.productId()),b);
        var incoming=new HashMap<StockKey,BigDecimal>();
        var orders=db.all(PurchaseOrder.class,"e.warehouseId in :w and e.status in :s",m("w",ws,"s",INCOMING));
        var locations=new HashMap<Long,Long>();
        for(var o:orders)locations.put(o.id(),o.warehouseId());
        if(!locations.isEmpty())for(var line:db.all(PurchaseOrderItem.class,"e.poId in :o and e.productId in :p",m("o",locations.keySet(),"p",ps)))incoming.merge(new StockKey(locations.get(line.poId()),line.productId()),line.quantity().subtract(line.acceptedQty()).subtract(line.damagedQty()),BigDecimal::add);
        var units=new HashMap<Long,String>();
        for(var u:db.all(Unit.class))units.put(u.id(),u.name());
        var result=new ArrayList<Map<String,Object>>();
        for(var w:warehouses)for(var p:products) {
            var k=new StockKey(w.id(),p.id());
            var b=balances.get(k);
            var usable=b==null?ZERO:b.usablePhysical();
            var reserved=b==null?ZERO:b.reserved();
            var available=usable.subtract(reserved);
            String status=available.signum()==0?"OUT_OF_STOCK":available.compareTo(p.lowStockThreshold())<=0?"LOW_STOCK":"IN_STOCK";
            if(!q.containsKey("stockStatus")||q.get("stockStatus").equals(status))result.add(m("productId",id(p.id()),"sku",p.sku(),"productName",p.name(),"unit",units.get(p.unitId()),"warehouseId",id(w.id()),"warehouseName",w.name(),"usablePhysical",dec(usable),"reserved",dec(reserved),"available",dec(available),"incoming",dec(incoming.getOrDefault(k,ZERO)),"damaged",dec(b==null?ZERO:b.damaged()),"lowStockThreshold",dec(p.lowStockThreshold()),"stockStatus",status));
        }
        return result;
    }
    public static Map<String,Object> paginate(List<?> rows,Map<String,String> q) {
        int page,size;
        try {
            page=Integer.parseInt(q.getOrDefault("page","0"));
            size=Integer.parseInt(q.getOrDefault("size","20"));
        }
        catch(Exception ex) {
            throw ApiException.bad("Invalid pagination");
        }
        if(page<0||page>1000000||size<1||size>100)throw ApiException.bad("Invalid pagination");
        int start=Math.min(rows.size(),page*size),end=Math.min(rows.size(),start+size);
        return m("items",rows.subList(start,end),"page",page,"size",size,"totalElements",rows.size(),"totalPages",(rows.size()+size-1)/size);
    }
    public Map<String,Object> list(Map<String,String> q) {
        var rows=rows(q);
        var sort=q.get("sort");
        if(sort!=null) {
            var sp=sort.split(",",-1);
            if(sp.length>2||!Set.of("productName","sku","warehouseName","available","usablePhysical","reserved","incoming","stockStatus").contains(sp[0])||(sp.length==2&&!Set.of("asc","desc").contains(sp[1])))throw ApiException.bad("Unsupported sort");
            Comparator<Map<String,Object>> c=Set.of("available","usablePhysical","reserved","incoming").contains(sp[0])?Comparator.comparing(r->new BigDecimal(r.get(sp[0]).toString())):Comparator.comparing(r->r.get(sp[0]).toString());
            if(sp.length==2&&sp[1].equals("desc"))c=c.reversed();
            rows.sort(c);
        }
        return paginate(rows,q);
    }
    public Map<String,Object> movements(Map<String,String> q) {
        actor.require(Role.ADMIN,Role.WO);
        var f=new Filter().in("warehouseId",actor.scope());
        if(q.containsKey("warehouseId")) {
            var w=key(q.get("warehouseId"));
            actor.warehouse(w);
            f.eq("warehouseId",w);
        }
        if(q.containsKey("productId"))f.eq("productId",key(q.get("productId")));
        if(q.containsKey("type"))f.eq("type",q.get("type"));
        if(q.containsKey("from"))f.compare("at",">=",date(q.get("from")).atStartOfDay(ZoneOffset.UTC).toInstant());
        if(q.containsKey("to"))f.compare("at","<",date(q.get("to")).plusDays(1).atStartOfDay(ZoneOffset.UTC).toInstant());
        if(q.containsKey("reference")) {
            var ref=q.get("reference");
            var ids=new ArrayList<Long>();
            if(ref.startsWith("PO-")) {
                for(var x:db.all(PurchaseOrder.class,"e.orderNumber=:r",Map.of("r",ref)))for(var receipt:db.all(Receipt.class,"e.poId=:p",Map.of("p",x.id())))ids.add(receipt.id());
                f.eq("sourceType","RECEIPT").in("sourceId",ids);
            }
            else if(ref.startsWith("SO-")) {
                for(var x:db.all(SalesOrder.class,"e.orderNumber=:r",Map.of("r",ref)))ids.add(x.id());
                f.eq("sourceType","SALES_ORDER").in("sourceId",ids);
            }
            else throw ApiException.bad("Unknown reference format");
        }
        return db.page(StockMovement.class,f,q,Set.of("at","type","id"),this::movement);
    }
    private Map<String,Object> movement(StockMovement x) {
        String ref=null;
        if(x.sourceId()!=null && "RECEIPT".equals(x.sourceType()))ref=db.get(PurchaseOrder.class,db.get(Receipt.class,x.sourceId()).poId()).orderNumber();
        else if(x.sourceId()!=null && "SALES_ORDER".equals(x.sourceType()))ref=db.get(SalesOrder.class,x.sourceId()).orderNumber();
        var qty=x.usableDelta().signum()!=0?x.usableDelta():x.reservedDelta().signum()!=0?x.reservedDelta():x.damagedDelta();
        return m("id",id(x.id()),"timestamp",x.at(),"type",x.type(),"product",refs.product(x.productId()),"warehouse",refs.warehouse(x.warehouseId()),"quantity",dec(qty),"usableDelta",dec(x.usableDelta()),"reservedDelta",dec(x.reservedDelta()),"damagedDelta",dec(x.damagedDelta()),"referenceType",x.sourceType(),"referenceId",id(x.sourceId()),"referenceNumber",ref,"performedBy",refs.employee(x.actorId()));
    }
    public static LocalDate date(String s) {
        try {
            return LocalDate.parse(s);
        }
        catch(Exception ex) {
            throw ApiException.bad("Invalid date");
        }
    }
}
