package com.scwms.procurement;
import com.scwms.integration.notification.EmployeeNotificationService;
import com.scwms.procurement.dto.PurchaseRequests.*;
import com.scwms.procurement.entity.*;
import com.scwms.catalog.entity.Product;
import com.scwms.supplier.entity.Supplier;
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
import com.scwms.integration.email.EmailQueue;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import java.util.*;
import java.math.BigDecimal;
import java.time.*;
import static com.scwms.common.Api.*;
import static com.scwms.common.domain.PurchaseStatus.*;
@Service("purchaseService") @Transactional
public class PurchaseServiceImpl implements PurchaseService {
    private final Store db;
    private final Actor actor;
    private final References refs;
    private final AuditService audit;
    private final InventoryService inventory;
    private final IdempotencyService idem;
    private final EmailQueue email;
    private final EmployeeNotificationService notifications;
    public PurchaseServiceImpl(
            Store db,
            Actor actor,
            References refs,
            AuditService audit,
            InventoryService inventory,
            IdempotencyService idem,
            EmailQueue email,
            EmployeeNotificationService notifications) {

        this.db = db;
        this.actor = actor;
        this.refs = refs;
        this.audit = audit;
        this.inventory = inventory;
        this.idem = idem;
        this.email = email;
        this.notifications = notifications;
    }
    private PurchaseOrder visible(Long id,boolean lock) {
        actor.require(Role.ADMIN,Role.PO,Role.WO);
        var p=lock?db.lock(PurchaseOrder.class,id):db.get(PurchaseOrder.class,id);
        actor.warehouse(p.warehouseId());
        return p;
    }
    private List<PurchaseOrderItem> lines(Long id) {
        return db.all(PurchaseOrderItem.class,"e.poId=:id",Map.of("id",id));
    }
    private Map<String,Object> summary(PurchaseOrder p) {
        boolean financial=actor.role()!=Role.WO;
        return m("id",id(p.id()),"orderNumber",p.orderNumber(),"supplier",refs.supplier(p.supplierId()),"warehouse",refs.warehouse(p.warehouseId()),"createdBy",refs.employee(p.createdBy()),"orderDate",p.orderDate(),"expectedArrival",p.expectedArrival(),"status",p.status(),"currency",financial?p.currency():null,"total",financial?dec(p.total()):null,"version",p.version());
    }
    private List<String> actions(PurchaseOrder p) {
        var a=new ArrayList<String>();
        Role r=actor.role();
        if(r==Role.PO) {
            if(p.status()==DRAFT)a.addAll(List.of("EDIT","SUBMIT","CANCEL"));
            if(p.status()==REJECTED)a.addAll(List.of("REVISE","CANCEL"));
            if(p.status()==AWAITING_CONFIRMATION)a.addAll(List.of("CONFIRM_SUPPLIER","EDIT","CANCEL"));
            if(p.status()==CONFIRMED)a.addAll(List.of("MARK_IN_TRANSIT","EDIT","CANCEL"));
            if(p.status()==IN_TRANSIT)a.add("CANCEL");
            if(p.status()!=CANCELLED&&p.status()!=REJECTED&&p.status()!=DRAFT&&p.status()!=PENDING_APPROVAL)a.add("UPDATE_PAYMENT");
            if(p.status()==PENDING_APPROVAL)a.add("CANCEL");
        }
        if(r==Role.ADMIN&&p.status()==PENDING_APPROVAL&&!p.createdBy().equals(actor.id()))a.addAll(List.of("APPROVE","REJECT"));
        if(r==Role.WO&&Set.of(CONFIRMED,IN_TRANSIT,PARTIALLY_RECEIVED).contains(p.status()))a.add("RECEIVE");
        return a;
    }
    private Map<String,Object> detail(PurchaseOrder p) {
        boolean financial=actor.role()!=Role.WO;
        var out=summary(p);
        out.putAll(m("items",lines(p.id()).stream().map(i->m("id",id(i.id()),"product",refs.product(i.productId()),"orderedQty",dec(i.quantity()),"unitPrice",financial?dec(i.unitPrice()):null,"lineTotal",financial?dec(i.lineTotal()):null,"offerCurrency",financial?i.offerCurrency():null,"offerUnitPrice",financial?dec(i.offerUnitPrice()):null,"exchangeRate",financial?dec(i.exchangeRate()):null,"exchangeRateAt",financial?i.exchangeRateAt():null,"exchangeRateSource",financial?i.exchangeRateSource():null,"acceptedQty",dec(i.acceptedQty()),"damagedQty",dec(i.damagedQty()),"remainingQty",dec(i.quantity().subtract(i.acceptedQty()).subtract(i.damagedQty())))).toList(),"notes",financial?p.notes():null,"supplierConfirmedAt",p.supplierConfirmedAt(),"supplierReference",financial?p.supplierReference():null,"paymentStatus",financial?p.paymentStatus():null,"emailSendStatus",financial?p.emailSendStatus():null,"timeline",db.all(AuditEvent.class,"e.entityType='PURCHASE_ORDER' and e.entityId=:id",Map.of("id",p.id())).stream().map(e->m("action",e.action(),"at",e.at(),"actor",refs.employee(e.actorId()),"details",financial?e.details():null)).toList(),"allowedActions",actions(p)));
        return out;
    }
    @Override public Map<String,Object> get(Long id) {
        return detail(visible(id,false));
    }
    @Override public Map<String,Object> list(Map<String,String> q) {
        actor.require(Role.ADMIN,Role.PO,Role.WO);
        var f=new Filter().in("warehouseId",actor.scope()).search(q.get("q"),"orderNumber");
        if(q.containsKey("warehouseId")) {
            var w=key(q.get("warehouseId"));
            actor.warehouse(w);
            f.eq("warehouseId",w);
        }
        if(q.containsKey("supplierId"))f.eq("supplierId",key(q.get("supplierId")));
        if(q.containsKey("status"))f.eq("status",en(PurchaseStatus.class,q.get("status")));
        if("true".equals(q.get("incoming")))f.in("status",InventoryService.INCOMING);
        if(q.containsKey("from"))f.compare("orderDate",">=",InventoryService.date(q.get("from")));
        if(q.containsKey("to"))f.compare("orderDate","<=",InventoryService.date(q.get("to")));
        return db.page(PurchaseOrder.class,f,q,Set.of("orderNumber","orderDate","createdAt","status","expectedArrival"),this::summary);
    }
    @Override public Map<String,Object> save(Long id,Write r,Map<Long,PurchasePriceQuotes.Quote> quotes) {
        actor.require(Role.PO);
        boolean create=id==null;
        var p=create?new PurchaseOrder().createdBy(actor.id()).status(DRAFT).orderNumber(number("PO")).paymentStatus(PaymentStatus.UNPAID).total(BigDecimal.ZERO).emailSendStatus("NOT_SENT"):visible(id,true);
        if(!create) {
            version(p.version(),r.expectedVersion());
            state(Set.of(DRAFT,AWAITING_CONFIRMATION,CONFIRMED).contains(p.status()));
            if(!p.status().equals(DRAFT)) {
                if("SENDING".equals(p.emailSendStatus()))throw ApiException.conflict("EMAIL_IN_PROGRESS","Wait for email sending to complete");
                p.status(DRAFT)
                        .supplierConfirmedAt(null)
                        .expectedArrival(null)
                        .supplierReference(null)
                        .emailSendStatus("NOT_SENT")
                        .submittedAt(null)
                        .approvedBy(null)
                        .approvedAt(null)
                        .rejectionReason(null);            }
        }
        if(create||r.supplierId()!=null) {
            var s=db.get(Supplier.class,key(r.supplierId()));
            state(s.status()==RecordStatus.ACTIVE);
            p.supplierId(s.id());
        }
        if(create||r.warehouseId()!=null) {
            var w=db.get(Warehouse.class,key(r.warehouseId()));
            actor.warehouse(w.id());
            state(w.status()==RecordStatus.ACTIVE);
            p.warehouseId(w.id());
        }
        if(create||r.orderDate()!=null)p.orderDate(InventoryService.date(r.orderDate()));
        if(create||r.currency()!=null)p.currency(usd(r.currency()));
        if(r.notes()!=null)p.notes(optional(r.notes(),1000));
        if(create)db.add(p);
        if(create||r.items()!=null) {
            var incoming=items(r.items());
            var used=new HashSet<Long>();
            var total=BigDecimal.ZERO;
            for(var old:lines(p.id()))db.remove(old);
            db.flush();
            for(var i:incoming) {
                var product=db.get(Product.class,key(i.productId()));
                state(product.status()==RecordStatus.ACTIVE);
                if(!used.add(product.id()))throw ApiException.bad("Duplicate product");
                var qty=qty(i.quantity());
                inventory.ensureScale(product,qty);
                var quote=i.supplierProductId()==null?null:quotes.get(key(i.supplierProductId()));
                var price=quote==null?money(i.unitPrice()):money(quote.usdPrice().toPlainString());
                if(quote!=null) {
                    var offer=db.get(com.scwms.supplier.entity.SupplierProduct.class,quote.offerId());
                    if(!offer.supplierId().equals(p.supplierId())||!offer.productId().equals(product.id())||!offer.currency().equals(quote.currency())||offer.unitPrice().compareTo(quote.price())!=0)throw ApiException.conflict("PRICE_CHANGED","Supplier offer has changed");
                    if(i.unitPrice()!=null&&money(i.unitPrice()).compareTo(price)!=0)throw ApiException.conflict("PRICE_CHANGED","Converted price has changed");
                }
                var line=total(qty,price);
                total=total.add(line);
                var row=new PurchaseOrderItem().poId(p.id()).productId(product.id()).quantity(qty).unitPrice(price).lineTotal(line).acceptedQty(InventoryService.ZERO).damagedQty(InventoryService.ZERO);
                if(quote!=null)row.exchangeRate(quote.rate()).exchangeRateAt(quote.rateAt()).offerCurrency(quote.currency()).offerUnitPrice(quote.price()).exchangeRateSource(quote.source());
                db.add(row);
            }
            p.total(money(total.toPlainString())).subtotal(p.total()).totalUsd(p.total());
        }
        p.updatedAt(Instant.now());
        db.flush();
        audit.record(create?"CREATE":"EDIT","PURCHASE_ORDER",p.id(),p.warehouseId(),p.orderNumber(),null);
        return detail(p);
    }
    @Override public Map<String,Object> command(Long id,String action,Long version,String reason,String key,Object request) {
        var p=visible(id,true);
        switch(action) {
            case "approve","reject"->actor.require(Role.ADMIN);
            default->actor.require(Role.PO);
        }
        return idem.execute("purchase:"+id+":"+action,key,request,200,()-> {
            Api.version(p.version(),version);switch(action) {
                        case "submit" -> {
                            state(p.status() == DRAFT);
                            state(!lines(id).isEmpty());

                            p.status(PENDING_APPROVAL)
                                    .submittedAt(Instant.now())
                                    .approvedBy(null)
                                    .approvedAt(null)
                                    .rejectionReason(null);
                        }
                        case "approve", "reject" -> {
                            state(p.status() == PENDING_APPROVAL);

                            if (p.createdBy().equals(actor.id())) {
                                throw ApiException.conflict(
                                        "SELF_APPROVAL",
                                        "Creator cannot approve or reject own order"
                                );
                            }

                            boolean approved = action.equals("approve");
                            Instant now = Instant.now();

                            if (!approved) {
                                text(reason, 500);
                            }

                            db.add(new PurchaseApprovalEvent()
                                    .poId(id)
                                    .actorId(actor.id())
                                    .decision(approved ? "APPROVED" : "REJECTED")
                                    .fromStatus(p.status().name())
                                    .toStatus(approved
                                            ? "AWAITING_CONFIRMATION"
                                            : "REJECTED")
                                    .reason(reason)
                                    .at(now));

                            p.status(approved ? AWAITING_CONFIRMATION : REJECTED);

                            if (approved) {
                                p.approvedBy(actor.id())
                                        .approvedAt(now)
                                        .rejectionReason(null);

                                email.enqueue(p, lines(id));

                                notifications.purchaseApproved(
                                        p.createdBy(),
                                        p.warehouseId(),
                                        p.id(),
                                        p.orderNumber(),
                                        p.version()
                                );
                            } else {
                                p.approvedBy(null)
                                        .approvedAt(null)
                                        .rejectionReason(reason);
                            }
                        }
                        case "revise" -> {
                            state(p.status() == REJECTED);

                            p.status(DRAFT)
                                    .submittedAt(null)
                                    .approvedBy(null)
                                    .approvedAt(null)
                                    .rejectionReason(null);
                        }
                case "mark-in-transit"-> {
                    state(p.status()==CONFIRMED);p.status(IN_TRANSIT);
                }
                case "cancel"-> {
                    if("SENDING".equals(p.emailSendStatus()))throw ApiException.conflict("EMAIL_IN_PROGRESS","Wait for email sending to complete");state(Set.of(DRAFT,PENDING_APPROVAL,AWAITING_CONFIRMATION,CONFIRMED,IN_TRANSIT,REJECTED).contains(p.status()));text(reason,500);p.status(CANCELLED).cancelledAt(Instant.now());
                }
                default->throw ApiException.bad("Unknown action");
            }
            db.flush();audit.record(action.toUpperCase(Locale.ROOT),"PURCHASE_ORDER",id,p.warehouseId(),p.orderNumber(),reason);return detail(p);
        }
        );
    }
    @Override public Map<String,Object> confirm(Long id,Confirmation r,String k) {
        actor.require(Role.PO);
        var p=visible(id,true);
        return idem.execute("purchase:"+id+":confirm",k,r,200,()-> {
            version(p.version(),r.expectedVersion());state(p.status()==AWAITING_CONFIRMATION);p.status(CONFIRMED).supplierConfirmedAt(Instant.now()).expectedArrival(InventoryService.date(r.expectedArrival())).supplierReference(optional(r.supplierReference(),160));db.flush();audit.record("CONFIRM_SUPPLIER","PURCHASE_ORDER",id,p.warehouseId(),p.orderNumber(),optional(r.notes(),500));return detail(p);
        }
        );
    }
    @Override public Map<String,Object> payment(Long id,Payment r,String k) {
        actor.require(Role.PO);
        var p=visible(id,true);
        return idem.execute("purchase:"+id+":payment",k,r,200,()-> {
            version(p.version(),r.expectedVersion());state(Set.of(AWAITING_CONFIRMATION,CONFIRMED,IN_TRANSIT,PARTIALLY_RECEIVED,RECEIVED).contains(p.status()));p.paymentStatus(en(PaymentStatus.class,r.paymentStatus()));db.flush();audit.record("PAYMENT_UPDATE","PURCHASE_ORDER",id,p.warehouseId(),p.orderNumber(),p.paymentStatus()+" "+Objects.toString(optional(r.notes(),500),""));return detail(p);
        }
        );
    }
    @Override public Map<String,Object> receipts(Long id,Map<String,String> q) {
        visible(id,false);
        return db.page(Receipt.class,new Filter().eq("poId",id),q,Set.of("receivedAt"),this::receipt);
    }
    private Map<String,Object> receipt(Receipt r) {
        var lines=db.all(ReceiptItem.class,"e.receiptId=:id",Map.of("id",r.id()));
        return m("id",id(r.id()),"purchaseOrderId",id(r.poId()),"warehouseId",id(r.warehouseId()),"receivedAt",r.receivedAt(),"receivedBy",refs.employee(r.receivedBy()),"items",lines.stream().map(i->m("id",id(i.id()),"purchaseOrderItemId",id(i.poItemId()),"acceptedQty",dec(i.acceptedQty()),"damagedQty",dec(i.damagedQty()),"inspectionNotes",i.inspectionNotes())).toList(),"acceptedTotal",dec(lines.stream().map(ReceiptItem::acceptedQty).reduce(InventoryService.ZERO,BigDecimal::add)),"damagedTotal",dec(lines.stream().map(ReceiptItem::damagedQty).reduce(InventoryService.ZERO,BigDecimal::add)));
    }
    @Override public Map<String,Object> receive(Long id,Receive r,String k) {
        actor.require(Role.WO);
        var p=visible(id,true);
        return idem.execute("purchase:"+id+":receive",k,r,201,()-> {
            version(p.version(),r.expectedVersion());state(Set.of(CONFIRMED,IN_TRANSIT,PARTIALLY_RECEIVED).contains(p.status()));inventory.lockWarehouse(p.warehouseId());var receipt=db.add(new Receipt().receiptNumber(number("RC")).poId(id).warehouseId(p.warehouseId()).receivedBy(actor.id()).receivedAt(Instant.now()));var used=new HashSet<Long>();for(var i:items(r.items())) {
                Long itemId=key(i.purchaseOrderItemId());if(!used.add(itemId))throw ApiException.bad("Duplicate receipt line");var line=db.lock(PurchaseOrderItem.class,itemId);if(!line.poId().equals(id))throw ApiException.missing();var a=nonnegativeQty(i.acceptedQty());var d=nonnegativeQty(i.damagedQty());var product=db.get(Product.class,line.productId());inventory.ensureScale(product,a);inventory.ensureScale(product,d);if(a.add(d).signum()==0)throw ApiException.bad("Empty receipt line");if(a.add(d).add(line.acceptedQty()).add(line.damagedQty()).compareTo(line.quantity())>0)throw ApiException.conflict("OVER_RECEIPT","Receipt exceeds outstanding quantity");line.acceptedQty(line.acceptedQty().add(a)).damagedQty(line.damagedQty().add(d));db.add(new ReceiptItem().receiptId(receipt.id()).poItemId(itemId).productId(line.productId()).acceptedQty(a).damagedQty(d).inspectionNotes(optional(i.inspectionNotes(),1000)));var balance=inventory.balance(p.warehouseId(),line.productId());inventory.change(balance,a,InventoryService.ZERO,d,"PURCHASE_RECEIPT","RECEIPT",receipt.id(),"receipt:"+receipt.id()+":"+itemId);
            }
            p.status(lines(id).stream().allMatch(l->l.acceptedQty().add(l.damagedQty()).compareTo(l.quantity())==0)?RECEIVED:PARTIALLY_RECEIVED).updatedAt(Instant.now());if (p.status() == RECEIVED) {
                        p.receivedAt(Instant.now());
                    }db.flush();audit.record("RECEIVE","PURCHASE_ORDER",id,p.warehouseId(),p.orderNumber(),null);return m("receipt",receipt(receipt),"purchaseOrder",detail(p),"status",p.status(),"version",p.version());
        }
        );
    }
}
