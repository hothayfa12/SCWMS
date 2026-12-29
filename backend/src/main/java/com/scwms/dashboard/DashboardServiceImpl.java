package com.scwms.dashboard;

import com.scwms.common.*;
import com.scwms.common.domain.*;
import com.scwms.common.persistence.Store;
import com.scwms.common.persistence.Store.Filter;
import com.scwms.security.Actor;
import com.scwms.inventory.InventoryService;
import com.scwms.warehouse.entity.Warehouse;
import com.scwms.warehouse.entity.EmployeeWarehouse;
import com.scwms.user.entity.Employee;
import com.scwms.supplier.entity.Supplier;
import com.scwms.customer.entity.Customer;
import com.scwms.procurement.entity.PurchaseOrder;
import com.scwms.sales.entity.SalesOrder;
import com.scwms.shipment.entity.Shipment;
import com.scwms.audit.entity.AuditEvent;
import com.scwms.procurement.PurchaseService;
import com.scwms.sales.SalesService;
import com.scwms.shipment.ShipmentService;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import java.time.*;
import java.math.BigDecimal;
import java.util.*;
import static com.scwms.common.Api.*;
@Service("dashboardService") @Transactional(readOnly=true)
public class DashboardServiceImpl implements DashboardService {
    private final Store db;
    private final Actor actor;
    private final InventoryService inventory;
    private final PurchaseService purchase;
    private final SalesService sales;
    private final ShipmentService shipments;
    private final References refs;
    public DashboardServiceImpl(Store db,Actor actor,InventoryService inventory,PurchaseService purchase,SalesService sales,ShipmentService shipments,References refs) {
        this.db=db;
        this.actor=actor;
        this.inventory=inventory;
        this.purchase=purchase;
        this.sales=sales;
        this.shipments=shipments;
        this.refs=refs;
    }
    private static Map<String,Object> metric(String key,Object value,String label,String unit,String currency) {
        return m("key",key,"value",value,"label",label,"unit",unit,"currency",currency);
    }
    private static BigDecimal sumP(List<PurchaseOrder> p) {
        return p.stream().map(PurchaseOrder::total).reduce(BigDecimal.ZERO,BigDecimal::add);
    }
    private static BigDecimal sumS(List<SalesOrder> p) {
        return p.stream().map(SalesOrder::total).reduce(BigDecimal.ZERO,BigDecimal::add);
    }
    @Override public Map<String,Object> dashboard(Map<String,String> q) {
        var role=actor.role();
        var scope=actor.scope();
        if(q.containsKey("warehouseId")) {
            var w=key(q.get("warehouseId"));
            actor.warehouse(w);
            scope=List.of(w);
        }
        var now=LocalDate.now(ZoneOffset.UTC);
        var period=q.getOrDefault("period","MONTH");
        LocalDate from=switch(period) {
            case "MONTH","MTD"->now.withDayOfMonth(1);
            case "WEEK"->now.minusDays(6);
            case "TODAY"->now;
            case "YEAR"->now.withDayOfYear(1);
            default->throw ApiException.bad("Unsupported dashboard period");
        }
        ;
        var f=new Filter().in("warehouseId",scope);
        List<PurchaseOrder> po=role==Role.SO?List.of():db.all(PurchaseOrder.class,f.where(),f.params());
        List<SalesOrder> so=role==Role.PO?List.of():db.all(SalesOrder.class,f.where(),f.params());
        List<Shipment> sh=so.isEmpty()?List.of():db.all(Shipment.class,"e.salesOrderId in :ids",Map.of("ids",so.stream().map(SalesOrder::id).toList()));
        var openP=po.stream().filter(x->Set.of(PurchaseStatus.PENDING_APPROVAL,PurchaseStatus.AWAITING_CONFIRMATION,PurchaseStatus.CONFIRMED,PurchaseStatus.IN_TRANSIT,PurchaseStatus.PARTIALLY_RECEIVED).contains(x.status())).toList();
        var pending=openP.stream().filter(x->x.status()==PurchaseStatus.PENDING_APPROVAL).toList();
        var due=openP.stream().filter(x->x.expectedArrival()!=null&&x.expectedArrival().isBefore(now)).toList();
        var receivable=openP.stream().filter(x->Set.of(PurchaseStatus.CONFIRMED,PurchaseStatus.IN_TRANSIT,PurchaseStatus.PARTIALLY_RECEIVED).contains(x.status())).toList();
        var openS=so.stream().filter(x->Set.of(SalesStatus.RESERVED,SalesStatus.PREPARING,SalesStatus.IN_TRANSIT).contains(x.status())).toList();
        var completed=so.stream().filter(x->x.status()==SalesStatus.COMPLETED).toList();
        var activeSh=sh.stream().filter(x->Set.of(ShipmentStatus.PREPARING,ShipmentStatus.IN_TRANSIT).contains(x.status())).toList();
        var low=inventory.rows(q).stream().filter(x->!"IN_STOCK".equals(x.get("stockStatus"))).toList();
        var metrics=new ArrayList<Map<String,Object>>();
        var tables=new LinkedHashMap<String,Object>();
        var alerts=new ArrayList<Map<String,Object>>();
        var tasks=new ArrayList<Map<String,Object>>();
        if(role==Role.ADMIN||role==Role.SO) {
            var periodSales=so.stream().filter(x->x.status()!=SalesStatus.CANCELLED&&!x.createdAt().atZone(ZoneOffset.UTC).toLocalDate().isBefore(from)).toList();
            metrics.add(metric("monthlySales",dec(sumS(periodSales)),"Sales order value",null,"USD"));
            metrics.add(metric("salesOrderCount",periodSales.size(),"Sales orders",null,null));
        }
        if(role==Role.ADMIN) {
            var pp=po.stream().filter(x->InventoryService.INCOMING.contains(x.status())||x.status()==PurchaseStatus.RECEIVED).filter(x->!x.orderDate().isBefore(from)).toList();
            metrics.add(metric("monthlyPurchases",dec(sumP(pp)),"Approved purchase order value",null,"USD"));
            var wf=new Filter().in("id",scope).eq("status",RecordStatus.ACTIVE);
            metrics.add(metric("activeWarehouses",db.count(Warehouse.class,wf.where(),wf.params()),"Active warehouses",null,null));
            metrics.add(metric("pendingApprovals",pending.size(),"Pending approvals",null,null));
            tables.put("pendingApprovals",pending.stream().limit(10).map(x->purchase.get(x.id())).toList());
            var af=new Filter().in("warehouseId",scope);
            tables.put("recentActivity",db.query(AuditEvent.class,af.where(),af.params(),"e.at desc",0,10).stream().map(e->m("timestamp",e.at(),"actor",refs.employee(e.actorId()),"action",e.action(),"referenceNumber",e.referenceNumber(),"warehouseId",id(e.warehouseId()))).toList());
        }
        if(role==Role.PO) {
            metrics.add(metric("activeSuppliers",db.count(Supplier.class,"e.status=:s",Map.of("s",RecordStatus.ACTIVE)),"Active suppliers",null,null));
            metrics.add(metric("openPurchaseOrders",openP.size(),"Open purchase orders",null,null));
            metrics.add(metric("openPurchaseValue",dec(sumP(openP)),"Open purchase value",null,"USD"));
            metrics.add(metric("pendingApprovals",pending.size(),"Pending approvals",null,null));
            metrics.add(metric("overdueDeliveries",due.size(),"Overdue deliveries",null,null));
            tables.put("openPurchaseOrders",openP.stream().limit(10).map(x->purchase.get(x.id())).toList());
            tables.put("deliveries",openP.stream().filter(x->x.expectedArrival()!=null).sorted(Comparator.comparing(PurchaseOrder::expectedArrival)).limit(10).map(x->purchase.get(x.id())).toList());
        }
        if(role==Role.WO) {
            var byUnit=new TreeMap<String,BigDecimal>();
            for(var row:inventory.rows(q))byUnit.merge(row.get("unit").toString(),new BigDecimal(row.get("usablePhysical").toString()),BigDecimal::add);
            byUnit.forEach((unit,value)->metrics.add(metric("usablePhysicalStock:"+unit,dec(value),"Usable physical stock",unit,null)));
            metrics.add(metric("incomingAwaitingReceipt",receivable.size(),"Incoming awaiting receipt",null,null));
            var prep=so.stream().filter(x->x.status()==SalesStatus.RESERVED).toList();
            metrics.add(metric("ordersToPrepare",prep.size(),"Orders to prepare",null,null));
            metrics.add(metric("activeShipments",activeSh.size(),"Active shipments",null,null));
            tables.put("incomingAwaitingReceipt",receivable.stream().limit(10).map(x->purchase.get(x.id())).toList());
            tables.put("ordersToPrepare",prep.stream().limit(10).map(x->sales.get(x.id())).toList());
            tables.put("activeShipments",activeSh.stream().limit(10).map(x->shipments.get(x.id())).toList());
        }
        if(role==Role.SO) {
            metrics.add(metric("activeCustomers",db.count(Customer.class,"e.status=:s",Map.of("s",RecordStatus.ACTIVE)),"Active customers",null,null));
            metrics.add(metric("openSalesOrders",openS.size(),"Open sales orders",null,null));
            var completedIds=sh.stream().filter(x->x.status()==ShipmentStatus.DELIVERED&&x.deliveredAt()!=null&&!x.deliveredAt().atZone(ZoneOffset.UTC).toLocalDate().isBefore(from)).map(Shipment::salesOrderId).collect(java.util.stream.Collectors.toSet());
            metrics.add(metric("completedOrders",completedIds.size(),"Completed orders",null,null));
            metrics.add(metric("shipmentsAwaitingDelivery",sh.stream().filter(x->x.status()==ShipmentStatus.IN_TRANSIT).count(),"Shipments awaiting delivery",null,null));
            tables.put("openSalesOrders",openS.stream().limit(10).map(x->sales.get(x.id())).toList());
            tables.put("shipmentsAwaitingDelivery",sh.stream().filter(x->x.status()==ShipmentStatus.IN_TRANSIT).limit(10).map(x->shipments.get(x.id())).toList());
            tables.put("recentCompletedOrders",completed.stream().limit(10).map(x->sales.get(x.id())).toList());
        }
        if(role!=Role.SO) {
            metrics.add(metric("lowStockProducts",low.stream().map(x->x.get("productId")).distinct().count(),"Low-stock SKUs",null,null));
            metrics.add(metric("outOfStock",low.stream().filter(x->"OUT_OF_STOCK".equals(x.get("stockStatus"))).map(x->x.get("productId")).distinct().count(),"Out of stock",null,null));
            tables.put("lowStock",low.stream().limit(10).toList());
            alerts.addAll(low.stream().limit(10).map(x->m("type","LOW_STOCK","productId",x.get("productId"),"warehouseId",x.get("warehouseId"))).toList());
        }
        if(role==Role.ADMIN)tasks.addAll(pending.stream().limit(10).map(x->m("type","APPROVE_PURCHASE","id",id(x.id()))).toList());
        if(role==Role.WO)tasks.addAll(receivable.stream().limit(10).map(x->m("type","RECEIVE","id",id(x.id()))).toList());
        return m("role",role,"scope",scope==null?null:scope.stream().map(Api::id).toList(),"period",m("from",from,"to",now),"metrics",metrics,"tasks",tasks,"alerts",alerts,"recentActivity",tables.getOrDefault("recentActivity",List.of()),"tables",tables);
    }
}
