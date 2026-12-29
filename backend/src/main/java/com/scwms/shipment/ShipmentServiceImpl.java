package com.scwms.shipment;

import com.scwms.shipment.entity.Shipment;
import com.scwms.sales.entity.SalesOrder;
import com.scwms.sales.SalesService;
import com.scwms.sales.dto.SalesRequests.Version;
import com.scwms.customer.entity.Customer;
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
import java.time.*;
import static com.scwms.common.Api.*;
@Service("shipmentService") @Transactional
public class ShipmentServiceImpl implements ShipmentService {
    private final Store db;
    private final Actor actor;
    private final References refs;
    private final AuditService audit;
    private final SalesService sales;
    private final IdempotencyService idem;
    public ShipmentServiceImpl(Store db,Actor actor,References refs,AuditService audit,SalesService sales,IdempotencyService idem) {
        this.db=db;
        this.actor=actor;
        this.refs=refs;
        this.audit=audit;
        this.sales=sales;
        this.idem=idem;
    }
    private Map<String,Object> summary(Shipment s) {
        var o=db.get(SalesOrder.class,s.salesOrderId());
        return m("id",id(s.id()),"shipmentNumber",s.shipmentNumber(),"salesOrderId",id(o.id()),"orderNumber",o.orderNumber(),"warehouse",refs.warehouse(o.warehouseId()),"customer",refs.customer(o.customerId()),"status",s.status(),"dispatchedAt",s.dispatchedAt(),"deliveredAt",s.deliveredAt(),"version",s.version());
    }
    private Map<String,Object> detail(Shipment s) {
        var o=db.get(SalesOrder.class,s.salesOrderId());
        var c=db.get(Customer.class,o.customerId());
        var a=actor.role()==Role.WO?switch(s.status()) {
            case PENDING_PREPARATION->List.of("PREPARE");
            case PREPARING->List.of("DISPATCH");
            case IN_TRANSIT->List.of("DELIVER");
            default->List.<String>of();
        }
        :List.<String>of();
        var out=summary(s);
        out.putAll(m("deliveryAddressSnapshot",o.addressSnapshot(),"contact",m("name",o.contactNameSnapshot(),"phone",o.contactPhoneSnapshot()),"deliveryInstructions",o.notes(),"items",sales.lines(o.id()).stream().map(i->m("product",refs.product(i.productId()),"quantity",dec(i.qty()))).toList(),"preparedBy",refs.employee(s.preparedBy()),"preparedAt",s.preparedAt(),"timeline",db.all(AuditEvent.class,"e.entityType='SHIPMENT' and e.entityId=:id",Map.of("id",s.id())).stream().map(e->m("action",e.action(),"at",e.at(),"actor",refs.employee(e.actorId()))).toList(),"allowedActions",a));
        return out;
    }
    @Override public Map<String,Object> get(Long id) {
        actor.require(Role.ADMIN,Role.WO,Role.SO);
        var s=db.get(Shipment.class,id);
        sales.visible(s.salesOrderId(),false);
        return detail(s);
    }
    @Override public Map<String,Object> list(Map<String,String> q) {
        actor.require(Role.ADMIN,Role.WO,Role.SO);
        var orders=new Filter().in("warehouseId",actor.scope());
        if(q.containsKey("warehouseId")) {
            var w=key(q.get("warehouseId"));
            actor.warehouse(w);
            orders.eq("warehouseId",w);
        }
        if(q.containsKey("orderId"))orders.eq("id",key(q.get("orderId")));
        var f=new Filter().in("salesOrderId",db.all(SalesOrder.class,orders.where(),orders.params()).stream().map(SalesOrder::id).toList()).search(q.get("q"),"shipmentNumber");
        if(q.containsKey("status"))f.eq("status",en(ShipmentStatus.class,q.get("status")));
        if(q.containsKey("from"))f.compare("createdAt",">=",com.scwms.inventory.InventoryService.date(q.get("from")).atStartOfDay(ZoneOffset.UTC).toInstant());
        if(q.containsKey("to"))f.compare("createdAt","<",com.scwms.inventory.InventoryService.date(q.get("to")).plusDays(1).atStartOfDay(ZoneOffset.UTC).toInstant());
        return db.page(Shipment.class,f,q,Set.of("shipmentNumber","status","createdAt","dispatchedAt","deliveredAt"),this::summary);
    }
    @Override public Map<String,Object> command(Long id,String action,Version r,String k) {
        actor.require(Role.WO);
        var s0=db.get(Shipment.class,id);
        var o=sales.visible(s0.salesOrderId(),true);
        var s=db.lock(Shipment.class,id);
        return idem.execute("shipment:"+id+":"+action,k,r,200,()-> {
            version(s.version(),r.expectedVersion());switch(action) {
                case "prepare"-> {
                    state(s.status()==ShipmentStatus.PENDING_PREPARATION&&o.status()==SalesStatus.RESERVED);s.status(ShipmentStatus.PREPARING).preparedBy(actor.id()).preparedAt(Instant.now());o.status(SalesStatus.PREPARING);
                }
                case "dispatch"-> {
                    state(s.status()==ShipmentStatus.PREPARING);sales.dispatch(o);s.status(ShipmentStatus.IN_TRANSIT).dispatchedBy(actor.id()).dispatchedAt(Instant.now());
                }
                case "deliver"-> {
                    state(s.status()==ShipmentStatus.IN_TRANSIT&&o.status()==SalesStatus.IN_TRANSIT);s.status(ShipmentStatus.DELIVERED).deliveredBy(actor.id()).deliveredAt(Instant.now());o.status(SalesStatus.COMPLETED);
                }
                default->throw ApiException.bad("Unknown action");
            }
            db.flush();audit.record(action.toUpperCase(Locale.ROOT),"SHIPMENT",id,o.warehouseId(),s.shipmentNumber(),null);audit.record(action.toUpperCase(Locale.ROOT),"SALES_ORDER",o.id(),o.warehouseId(),o.orderNumber(),null);return detail(s);
        }
        );
    }
}
