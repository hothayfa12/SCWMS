package com.scwms.sales;

import com.scwms.sales.dto.SalesRequests.*;
import com.scwms.sales.entity.*;
import com.scwms.shipment.entity.Shipment;
import com.scwms.customer.entity.*;
import com.scwms.catalog.entity.Product;
import com.scwms.warehouse.entity.Warehouse;
import com.scwms.inventory.InventoryService;
import com.scwms.common.*;
import com.scwms.common.domain.*;
import com.scwms.common.persistence.Store;
import com.scwms.common.persistence.Store.Filter;
import com.scwms.common.idempotency.IdempotencyService;
import com.scwms.audit.AuditService;
import com.scwms.audit.entity.AuditEvent;
import com.scwms.security.Actor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import java.util.*;
import java.math.BigDecimal;
import java.time.*;
import static com.scwms.common.Api.*;
@Service("salesService") @Transactional
public class SalesServiceImpl implements SalesService {
    private final Store db;
    private final Actor actor;
    private final References refs;
    private final AuditService audit;
    private final InventoryService inventory;
    private final IdempotencyService idem;
    public SalesServiceImpl(Store db,Actor actor,References refs,AuditService audit,InventoryService inventory,IdempotencyService idem) {
        this.db=db;
        this.actor=actor;
        this.refs=refs;
        this.audit=audit;
        this.inventory=inventory;
        this.idem=idem;
    }
    @Override public SalesOrder visible(Long id,boolean lock) {
        actor.require(Role.ADMIN,Role.SO,Role.WO);
        var o=lock?db.lock(SalesOrder.class,id):db.get(SalesOrder.class,id);
        actor.warehouse(o.warehouseId());
        return o;
    }
    @Override public List<SalesOrderItem> lines(Long id) {
        return db.all(SalesOrderItem.class,"e.orderId=:id",Map.of("id",id));
    }
    @Override public Shipment shipment(Long id) {
        var s=db.first(Shipment.class,"e.salesOrderId=:id",Map.of("id",id)).orElseThrow(ApiException::missing);
        return db.lock(Shipment.class,s.id());
    }
    private StockReservation reservation(Long line) {
        var r=db.first(StockReservation.class,"e.salesOrderItemId=:id",Map.of("id",line)).orElseThrow(ApiException::missing);
        return db.lock(StockReservation.class,r.id());
    }
    private boolean held(SalesOrder o) {
        return Set.of(SalesStatus.RESERVED,SalesStatus.PREPARING).contains(o.status());
    }
    private Map<String,Object> summary(SalesOrder o) {
        boolean financial=actor.role()!=Role.WO;
        return m("id",id(o.id()),"orderNumber",o.orderNumber(),"customer",refs.customer(o.customerId()),"warehouse",refs.warehouse(o.warehouseId()),"createdAt",o.createdAt(),"status",o.status(),"total",financial?dec(o.total()):null,"currency",financial?o.currency():null,"reservedQuantity",dec(held(o)?lines(o.id()).stream().map(SalesOrderItem::qty).reduce(InventoryService.ZERO,BigDecimal::add):InventoryService.ZERO),"version",o.version());
    }
    private Map<String,Object> detail(SalesOrder o) {
        boolean financial=actor.role()!=Role.WO;
        var out=summary(o);
        out.putAll(m("items",lines(o.id()).stream().map(i->m("id",id(i.id()),"product",refs.product(i.productId()),"quantity",dec(i.qty()),"reservedQty",dec(held(o)?i.qty():InventoryService.ZERO),"unitPrice",financial?dec(i.unitPrice()):null,"lineTotal",financial?dec(i.total()):null)).toList(),"deliveryAddressSnapshot",o.addressSnapshot(),"notes",o.notes(),"shipmentId",id(db.first(Shipment.class,"e.salesOrderId=:id",Map.of("id",o.id())).map(Shipment::id).orElse(null)),"timeline",db.all(AuditEvent.class,"e.entityType='SALES_ORDER' and e.entityId=:id",Map.of("id",o.id())).stream().map(e->m("action",e.action(),"at",e.at(),"actor",refs.employee(e.actorId()))).toList(),"allowedActions",actor.role()==Role.SO&&held(o)?List.of("CANCEL"):List.of()));
        return out;
    }
    @Override public Map<String,Object> get(Long id) {
        return detail(visible(id,false));
    }
    @Override public Map<String,Object> list(Map<String,String> q) {
        actor.require(Role.ADMIN,Role.SO,Role.WO);
        var f=new Filter().in("warehouseId",actor.scope()).search(q.get("q"),"orderNumber");
        if(q.containsKey("warehouseId")) {
            var w=key(q.get("warehouseId"));
            actor.warehouse(w);
            f.eq("warehouseId",w);
        }
        if(q.containsKey("customerId"))f.eq("customerId",key(q.get("customerId")));
        if(q.containsKey("status"))f.eq("status",en(SalesStatus.class,q.get("status")));
        if(q.containsKey("from"))f.compare("createdAt",">=",InventoryService.date(q.get("from")).atStartOfDay(ZoneOffset.UTC).toInstant());
        if(q.containsKey("to"))f.compare("createdAt","<",InventoryService.date(q.get("to")).plusDays(1).atStartOfDay(ZoneOffset.UTC).toInstant());
        return db.page(SalesOrder.class,f,q,Set.of("orderNumber","createdAt","status","total"),this::summary);
    }
    @Override public Map<String,Object> create(Write r,String k) {
        actor.require(Role.SO);
        Long w=key(r.warehouseId());
        actor.warehouse(w);
        return idem.execute("sales:create",k,r,201,()-> {
            inventory.lockWarehouse(w);state(db.get(Warehouse.class,w).status()==RecordStatus.ACTIVE);var c=db.get(Customer.class,key(r.customerId()));state(c.status()==RecordStatus.ACTIVE);if(r.deliveryAddress()==null)throw ApiException.bad("Address required");var address=db.get(CustomerAddress.class,key(r.deliveryAddress().addressId()));if(!address.customerId().equals(c.id()))throw ApiException.missing();var snapshot=String.join(", ",java.util.stream.Stream.of(address.address(),address.city(),address.country()).filter(x->x!=null&&!x.isBlank()).toList());var o=db.add(new SalesOrder().customerId(c.id()).warehouseId(w).createdBy(actor.id()).orderNumber(number("SO")).status(SalesStatus.RESERVED).currency(usd(r.currency())).total(BigDecimal.ZERO).addressSnapshot(snapshot).contactNameSnapshot(c.contactPerson()).contactPhoneSnapshot(c.phone()).notes(optional(r.notes(),1000)));var total=BigDecimal.ZERO;var used=new HashSet<Long>();for(var i:items(r.items())) {
                var p=db.get(Product.class,key(i.productId()));state(p.status()==RecordStatus.ACTIVE);if(!used.add(p.id()))throw ApiException.bad("Duplicate product");var q=qty(i.quantity());inventory.ensureScale(p,q);var price=money(i.unitPrice());if(price.compareTo(p.salePrice())!=0)throw ApiException.conflict("PRICE_CHANGED","Use the current product price");var line=total(q,price);total=total.add(line);var b=inventory.balance(w,p.id());if(b.usablePhysical().subtract(b.reserved()).compareTo(q)<0)throw ApiException.conflict("INSUFFICIENT_STOCK","Insufficient stock for product "+p.sku());var item=db.add(new SalesOrderItem().orderId(o.id()).productId(p.id()).qty(q).unitPrice(price).total(line));db.add(new StockReservation().salesOrderItemId(item.id()).productId(p.id()).warehouseId(w).qty(q).status(ReservationStatus.ACTIVE));inventory.change(b,InventoryService.ZERO,q,InventoryService.ZERO,"RESERVE","SALES_ORDER",o.id(),"reserve:"+item.id());
            }
            o.total(money(total.toPlainString())).subtotal(o.total());db.add(new Shipment().salesOrderId(o.id()).warehouseId(w).shipmentNumber(number("SH")).status(ShipmentStatus.PENDING_PREPARATION));db.flush();audit.record("RESERVE","SALES_ORDER",o.id(),w,o.orderNumber(),null);return detail(o);
        }
        );
    }
    @Override public Map<String,Object> cancel(Long id,Cancel r,String k) {
        actor.require(Role.SO);
        var o=visible(id,true);
        return idem.execute("sales:"+id+":cancel",k,r,200,()-> {
            version(o.version(),r.expectedVersion());state(held(o));var s=shipment(id);state(Set.of(ShipmentStatus.PENDING_PREPARATION,ShipmentStatus.PREPARING).contains(s.status()));inventory.lockWarehouse(o.warehouseId());for(var i:lines(id)) {
                var reservation=reservation(i.id());state(reservation.status()==ReservationStatus.ACTIVE);var b=inventory.balance(o.warehouseId(),i.productId());inventory.change(b,InventoryService.ZERO,reservation.qty().negate(),InventoryService.ZERO,"RELEASE","SALES_ORDER",id,"release:"+i.id());reservation.status(ReservationStatus.RELEASED).closedAt(Instant.now());
            }
            s.status(ShipmentStatus.CANCELLED);o.status(SalesStatus.CANCELLED)
                            .cancellationReason(text(r.reason(), 500))
                            .cancelledBy(actor.id())
                            .cancelledAt(Instant.now());
            db.flush();audit.record("CANCEL","SALES_ORDER",id,o.warehouseId(),o.orderNumber(),r.reason());return detail(o);
        }
        );
    }
    // Caller holds order and shipment locks, then locks warehouse before touching stock.
    @Override public void dispatch(SalesOrder o) {
        state(o.status()==SalesStatus.PREPARING);
        inventory.lockWarehouse(o.warehouseId());
        for(var i:lines(o.id())) {
            var reservation=reservation(i.id());
            state(reservation.status()==ReservationStatus.ACTIVE);
            var b=inventory.balance(o.warehouseId(),i.productId());
            inventory.change(b,reservation.qty().negate(),reservation.qty().negate(),InventoryService.ZERO,"SALE_DISPATCH","SALES_ORDER",o.id(),"dispatch:"+i.id());
            reservation.status(ReservationStatus.CONSUMED).closedAt(Instant.now());
        }
        o.status(SalesStatus.IN_TRANSIT);
    }
}
