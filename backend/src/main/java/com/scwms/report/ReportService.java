package com.scwms.report;

import com.scwms.common.*;
import com.scwms.common.domain.*;
import com.scwms.common.persistence.Store;
import com.scwms.common.persistence.Store.Filter;
import com.scwms.security.Actor;
import com.scwms.inventory.InventoryService;
import com.scwms.procurement.entity.*;
import com.scwms.sales.entity.*;
import com.scwms.shipment.entity.Shipment;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import java.util.*;
import java.time.*;
import java.math.BigDecimal;
import static com.scwms.common.Api.*;
@Service @Transactional(readOnly=true)
public class ReportService {
    private final Store db;
    private final Actor actor;
    private final References refs;
    private final InventoryService inventory;
    public ReportService(Store db,Actor actor,References refs,InventoryService inventory) {
        this.db=db;
        this.actor=actor;
        this.refs=refs;
        this.inventory=inventory;
    }
    public record Report(String type,List<Map<String,Object>> rows,Map<String,Object> totals,Map<String,Object> period,List<String> scope) {
    }
    public Report report(String type,Map<String,String> q) {
        switch(type) {
            case "inventory"->actor.require(Role.ADMIN,Role.WO);
            case "procurement"->actor.require(Role.ADMIN,Role.PO);
            case "sales"->actor.require(Role.ADMIN,Role.SO);
            default->throw ApiException.missing();
        }
        var scope=actor.scope();
        if(q.containsKey("warehouseId")) {
            Long w=key(q.get("warehouseId"));
            actor.warehouse(w);
            scope=List.of(w);
        }
        var from=q.containsKey("from")?InventoryService.date(q.get("from")):null;
        var to=q.containsKey("to")?InventoryService.date(q.get("to")):null;
        if(from!=null&&to!=null&&from.isAfter(to))throw ApiException.bad("Invalid date range");
        var rows=new ArrayList<Map<String,Object>>();
        Map<String,Object> totals;
        Long product=q.containsKey("productId")?key(q.get("productId")):null;
        if(type.equals("inventory")) {
            rows.addAll(inventory.rows(q));
            var groups=new TreeMap<String,Map<String,BigDecimal>>();
            for(var row:rows) {
                var unit=row.get("unit").toString();
                var g=groups.computeIfAbsent(unit,x->new LinkedHashMap<>());
                for(var field:List.of("usablePhysical","reserved","available","incoming","damaged"))g.merge(field,new BigDecimal(row.get(field).toString()),BigDecimal::add);
            }
            var units=groups.entrySet().stream().map(e->m("unit",e.getKey(),"usablePhysical",dec(e.getValue().get("usablePhysical")),"reserved",dec(e.getValue().get("reserved")),"available",dec(e.getValue().get("available")),"incoming",dec(e.getValue().get("incoming")),"damaged",dec(e.getValue().get("damaged")))).toList();
            totals=m("reportedSkus",rows.stream().map(x->x.get("productId")).distinct().count(),"warehouseCount",rows.stream().map(x->x.get("warehouseId")).distinct().count(),"byUnit",units,"asOf",Instant.now());
            if(units.size()==1)totals.putAll(units.getFirst());
            return new Report(type,rows,totals,m("asOf",Instant.now(),"mode","CURRENT_SNAPSHOT"),scope==null?null:scope.stream().map(Api::id).toList());
        }
        var f=new Filter().in("warehouseId",scope);
        BigDecimal amount=BigDecimal.ZERO;
        long count=0;
        if(type.equals("procurement")) {
            f.compare("orderDate",">=",from).compare("orderDate","<=",to);
            if(q.containsKey("status"))f.eq("status",en(PurchaseStatus.class,q.get("status")));
            if(q.containsKey("supplierId"))f.eq("supplierId",key(q.get("supplierId")));
            var orders=db.all(PurchaseOrder.class,f.where(),f.params());
            for(var o:orders) {
                if(Set.of(PurchaseStatus.DRAFT,PurchaseStatus.PENDING_APPROVAL,PurchaseStatus.REJECTED,PurchaseStatus.CANCELLED).contains(o.status()))continue;
                var lines=db.all(PurchaseOrderItem.class,"e.poId=:id",Map.of("id",o.id()));
                if(product!=null)lines=lines.stream().filter(x->product.equals(x.productId())).toList();
                if(lines.isEmpty())continue;
                var total=lines.stream().map(PurchaseOrderItem::lineTotal).reduce(BigDecimal.ZERO,BigDecimal::add);
                amount=amount.add(total);
                count++;
                rows.add(m("id",id(o.id()),"orderNumber",o.orderNumber(),"supplier",refs.supplier(o.supplierId()),"warehouse",refs.warehouse(o.warehouseId()),"orderDate",o.orderDate(),"expectedArrival",o.expectedArrival(),"status",o.status(),"paymentStatus",o.paymentStatus(),"currency","USD","total",dec(total)));
            }
        }
        else {
            if(from!=null)f.compare("createdAt",">=",from.atStartOfDay(ZoneOffset.UTC).toInstant());
            if(to!=null)f.compare("createdAt","<",to.plusDays(1).atStartOfDay(ZoneOffset.UTC).toInstant());
            if(q.containsKey("status"))f.eq("status",en(SalesStatus.class,q.get("status")));
            if(q.containsKey("customerId"))f.eq("customerId",key(q.get("customerId")));
            var orders=db.all(SalesOrder.class,f.where(),f.params());
            for(var o:orders) {
                if(o.status()==SalesStatus.CANCELLED)continue;
                var lines=db.all(SalesOrderItem.class,"e.orderId=:id",Map.of("id",o.id()));
                if(product!=null)lines=lines.stream().filter(x->product.equals(x.productId())).toList();
                if(lines.isEmpty())continue;
                var total=lines.stream().map(SalesOrderItem::total).reduce(BigDecimal.ZERO,BigDecimal::add);
                amount=amount.add(total);
                count++;
                var shipment=db.first(Shipment.class,"e.salesOrderId=:id",Map.of("id",o.id())).orElse(null);
                rows.add(m("id",id(o.id()),"orderNumber",o.orderNumber(),"customer",refs.customer(o.customerId()),"warehouse",refs.warehouse(o.warehouseId()),"createdAt",o.createdAt(),"deliveredAt",shipment==null?null:shipment.deliveredAt(),"status",o.status(),"currency","USD","total",dec(total)));
            }
        }
        totals=m("orderCount",count,"currency","USD","total",dec(amount));
        return new Report(type,rows,totals,m("from",from,"to",to),scope==null?null:scope.stream().map(Api::id).toList());
    }
    public Map<String,Object> response(String type,Map<String,String> q) {
        var r=report(type,q);
        var p=InventoryService.paginate(r.rows(),q);
        p.put("rows",p.remove("items"));
        p.putAll(m("reportType",type.toUpperCase(Locale.ROOT),"period",r.period(),"scope",r.scope(),"totals",r.totals()));
        return p;
    }
}
