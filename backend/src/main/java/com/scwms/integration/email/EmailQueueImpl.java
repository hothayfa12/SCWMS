package com.scwms.integration.email;

import com.scwms.integration.email.entity.EmailDispatch;
import com.scwms.procurement.entity.*;
import com.scwms.supplier.entity.Supplier;
import com.scwms.catalog.entity.Product;
import com.scwms.common.domain.PurchaseStatus;
import com.scwms.common.persistence.Store;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Service;
import org.springframework.transaction.support.TransactionTemplate;
import org.springframework.data.mongodb.core.MongoTemplate;
import org.springframework.data.mongodb.core.query.*;
import org.springframework.scheduling.annotation.Scheduled;
import org.slf4j.LoggerFactory;
import java.time.Instant;
import java.util.*;
@Service("emailQueue")
public class EmailQueueImpl implements EmailQueue {
    private static final org.slf4j.Logger LOG=LoggerFactory.getLogger(EmailQueue.class);
    private final Store db;
    private final TransactionTemplate tx;
    private final GmailGateway gateway;
    private final MongoTemplate mongo;
    private final boolean enabled;
    public EmailQueueImpl(Store db,TransactionTemplate tx,GmailGateway gateway,MongoTemplate mongo,@Value("${scwms.gmail.enabled}") boolean enabled) {
        this.db=db;
        this.tx=tx;
        this.gateway=gateway;
        this.mongo=mongo;
        this.enabled=enabled;
    }
    // Invoked in the approval transaction; external calls are made only after commit.
    @Override public void enqueue(PurchaseOrder order,List<PurchaseOrderItem> lines) {
        var s=db.get(Supplier.class,order.supplierId());
        StringBuilder body=new StringBuilder("Purchase order "+order.orderNumber()+"\nSupplier: "+s.name()+"\nOrder date: "+order.orderDate()+"\n");
        for(var i:lines)body.append(db.get(Product.class,i.productId()).sku()).append(" | ").append(i.quantity().toPlainString()).append(" | USD ").append(i.unitPrice().toPlainString()).append('\n');
        body.append("Total USD: ").append(order.total().toPlainString()).append("\nPlease confirm availability and expected delivery.");
        String status=enabled?"PENDING":"DISABLED";
        db.add(new EmailDispatch().orderId(order.id()).supplierId(s.id()).recipient(s.email()).subject("Purchase order "+order.orderNumber()).content(body.toString()).status(status).createdAt(Instant.now()).mongoSynced(false));
        order.emailSendStatus(status);
    }
    private boolean latest(EmailDispatch d) {
        return db.query(EmailDispatch.class,"e.orderId=:id",Map.of("id",d.orderId()),"e.id desc",0,1).stream().findFirst().map(x->x.id().equals(d.id())).orElse(false);
    }
    private EmailDispatch claim(Long id) {
        return tx.execute(s-> {
            var candidate=db.get(EmailDispatch.class,id);var p=db.lock(PurchaseOrder.class,candidate.orderId());var d=db.lock(EmailDispatch.class,id);if(!"PENDING".equals(d.status()))return null;if(!latest(d)||Set.of(PurchaseStatus.DRAFT,PurchaseStatus.REJECTED,PurchaseStatus.CANCELLED,PurchaseStatus.PENDING_APPROVAL).contains(p.status())) {
                d.status("CANCELLED");return null;
            }
            d.status("SENDING").attemptedAt(Instant.now());p.emailSendStatus("SENDING");return d;
        }
        );
    }
    @Override @Scheduled(fixedDelay=10000) public void sendPending() {
        if(!enabled)return;
        var ids=tx.execute(s->db.query(EmailDispatch.class,"e.status='PENDING'",Map.of(),"e.id asc",0,10).stream().map(EmailDispatch::id).toList());
        if(ids==null)return;
        for(Long id:ids) {
            try {
                var d=claim(id);
                if(d==null)continue;
                var outcome=gateway.send(d);
                tx.executeWithoutResult(s-> {
                    var p=db.lock(PurchaseOrder.class,d.orderId());var x=db.lock(EmailDispatch.class,id);x.status(outcome.status()).messageId(outcome.messageId()).threadId(outcome.threadId());if("SENT".equals(outcome.status()))x.sentAt(Instant.now());if(latest(x)&&!Set.of(PurchaseStatus.DRAFT,PurchaseStatus.CANCELLED).contains(p.status()))p.emailSendStatus(outcome.status());
                }
                );
            }
            catch(Exception ex) {
                LOG.warn("Email dispatch {} needs review; no automatic duplicate retry",id);
            }
        }
    }
    @Override @Scheduled(fixedDelay=60000) public void recoverAmbiguous() {
        tx.executeWithoutResult(s-> {
            for(var candidate:db.query(EmailDispatch.class,"e.status='SENDING' and e.attemptedAt < :cutoff",Map.of("cutoff",Instant.now().minusSeconds(300)),"e.id asc",0,50)) {
                var p=db.lock(PurchaseOrder.class,candidate.orderId());var d=db.lock(EmailDispatch.class,candidate.id());if("SENDING".equals(d.status())) {
                    d.status("UNKNOWN");if(latest(d)&&!Set.of(PurchaseStatus.DRAFT,PurchaseStatus.CANCELLED).contains(p.status()))p.emailSendStatus("UNKNOWN");
                }
            }
        }
        );
    }
    @Override @Scheduled(fixedDelay=15000) public void syncMongo() {
        var sent=tx.execute(s->db.query(EmailDispatch.class,"e.status='SENT' and e.mongoSynced=false",Map.of(),"e.id asc",0,20));
        if(sent==null)return;
        for(var d:sent) {
            try {
                String orderNumber=tx.execute(s->db.get(PurchaseOrder.class,d.orderId()).orderNumber());
                mongo.upsert(Query.query(Criteria.where("provider").is("gmail").and("providerMessageId").is(d.messageId())),
                    new Update().set("purchaseOrderId",d.orderId()).set("orderNumber",orderNumber)
                    .set("supplierId",d.supplierId()).set("threadId",d.threadId()).set("providerMessageId",d.messageId())
                    .set("provider","gmail").set("channel","EMAIL").set("direction","OUTBOUND")
                    .set("to",List.of(d.recipient())).set("subject",d.subject()).set("bodyText",d.content())
                    .set("status","SENT").set("attempts",1).set("messageAt",d.sentAt()).set("sentAt",d.sentAt()),"purchase_order_messages");
                tx.executeWithoutResult(s->db.lock(EmailDispatch.class,d.id()).mongoSynced(true));
            }
            catch(Exception ex) {
                LOG.warn("Correspondence sync pending for dispatch {}",d.id());
            }
        }
    }
}
