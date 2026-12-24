
package com.scwms.integration.notification;
import org.springframework.transaction.support.TransactionSynchronization;
import org.springframework.transaction.support.TransactionSynchronizationManager;
import org.springframework.transaction.TransactionDefinition;

import com.scwms.procurement.entity.PurchaseOrder;
import com.scwms.common.domain.PurchaseStatus;

import org.springframework.scheduling.annotation.Scheduled;

import java.time.LocalDate;
import java.time.ZoneOffset;
import java.math.BigDecimal;
import java.util.List;
import com.scwms.common.domain.RecordStatus;
import com.scwms.common.domain.Role;
import com.scwms.common.persistence.Store;
import com.scwms.integration.email.GmailGateway;
import com.scwms.user.entity.Employee;
import com.scwms.warehouse.entity.EmployeeWarehouse;

import org.bson.Document;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.dao.DuplicateKeyException;
import org.springframework.data.mongodb.core.MongoTemplate;
import org.springframework.data.mongodb.core.query.Criteria;
import org.springframework.data.mongodb.core.query.Query;
import org.springframework.data.mongodb.core.query.Update;
import org.springframework.stereotype.Service;
import org.springframework.transaction.support.TransactionTemplate;

import java.time.Instant;
import java.time.temporal.ChronoUnit;
import java.util.Date;
import java.util.Map;
import java.util.Set;

@Service
public class EmployeeNotificationService {

    private static final Logger LOG =
            LoggerFactory.getLogger(EmployeeNotificationService.class);

    private static final String COLLECTION = "notifications";

    private final Store db;
    private final MongoTemplate mongo;
    private final GmailGateway gmail;
    private final TransactionTemplate tx;
    private final boolean enabled;

    public EmployeeNotificationService(
            Store db,
            MongoTemplate mongo,
            GmailGateway gmail,
            TransactionTemplate tx,
            @Value("${scwms.gmail.enabled:false}") boolean gmailEnabled,
            @Value("${scwms.notifications.enabled:false}") boolean notificationsEnabled) {

        this.db = db;
        this.mongo = mongo;
        this.gmail = gmail;
        this.tx = new TransactionTemplate(tx.getTransactionManager());
        this.tx.setPropagationBehavior(
                TransactionDefinition.PROPAGATION_REQUIRES_NEW
        );        this.enabled = gmailEnabled && notificationsEnabled;
    }

    public enum Type {

        PO_APPROVED("purchaseApprovals"),
        LOW_STOCK("lowStock"),
        DELIVERY_OVERDUE("deliveryDelays");

        private final String preference;

        Type(String preference) {
            this.preference = preference;
        }

        public String preference() {
            return preference;
        }
    }

    public record Alert(
            Long employeeId,
            Long warehouseId,
            Type type,
            String title,
            String message,
            String relatedEntityType,
            Long relatedEntityId,
            String eventKey
    ) {}

    private boolean optedIn(Long employeeId, Type type) {

        var preferences = mongo.findOne(
                Query.query(
                        Criteria.where("employeeId").is(employeeId)
                ),
                Document.class,
                "user_preferences"
        );

        if (preferences == null) {
            return false;
        }

        Object value = preferences.get("emailNotifications");

        if (value instanceof Document flags) {
            return Boolean.TRUE.equals(
                    flags.get(type.preference())
            );
        }

        return Boolean.TRUE.equals(value);
    }

    private String eligibleRecipient(Alert alert) {

        return tx.execute(status -> {

            var employee = db.first(
                    Employee.class,
                    "e.id=:id",
                    Map.of("id", alert.employeeId())
            ).orElse(null);

            if (employee == null
                    || employee.status() != RecordStatus.ACTIVE) {
                return null;
            }

            if (!Set.of(Role.ADMIN, Role.PO, Role.WO)
                    .contains(employee.role())) {
                return null;
            }

            if (employee.role() != Role.ADMIN) {

                boolean assigned = db.count(
                        EmployeeWarehouse.class,
                        "e.employeeId=:e and e.warehouseId=:w",
                        Map.of(
                                "e", employee.id(),
                                "w", alert.warehouseId()
                        )
                ) > 0;

                if (!assigned) {
                    return null;
                }
            }

            return employee.email();
        });
    }

    public void notifyEmployee(Alert alert) {

        if (!enabled) {
            return;
        }

        try {

            String recipient = eligibleRecipient(alert);

            if (recipient == null
                    || !optedIn(alert.employeeId(), alert.type())) {
                return;
            }

            Instant now = Instant.now();

            Query key = Query.query(
                    Criteria.where("employeeId")
                            .is(alert.employeeId())
                            .and("eventKey")
                            .is(alert.eventKey())
            );

            Update claim = new Update()
                    .setOnInsert("employeeId", alert.employeeId())
                    .setOnInsert("type", alert.type().name())
                    .setOnInsert("title", alert.title())
                    .setOnInsert("message", alert.message())
                    .setOnInsert("relatedEntityType",
                            alert.relatedEntityType())
                    .setOnInsert("relatedEntityId",
                            alert.relatedEntityId())
                    .setOnInsert("eventKey", alert.eventKey())
                    .setOnInsert("readAt", null)
                    .setOnInsert("createdAt", Date.from(now))
                    .setOnInsert("expiresAt",
                            Date.from(now.plus(90, ChronoUnit.DAYS)))
                    .setOnInsert("emailStatus", "SENDING");

            var result = mongo.upsert(key, claim, COLLECTION);

            // Only the process that created the alert may send it.
            if (result.getUpsertedId() == null) {
                return;
            }

            var outcome = gmail.send(
                    recipient,
                    alert.title(),
                    alert.message()
            );

            Update update = new Update()
                    .set("emailStatus", outcome.status());

            if ("SENT".equals(outcome.status())) {
                update.set("emailSentAt", Date.from(Instant.now()))
                        .set("providerMessageId", outcome.messageId());
            }

            mongo.updateFirst(key, update, COLLECTION);

        } catch (DuplicateKeyException ex) {

            // Another process already claimed this event.
            LOG.debug("Notification already exists: {}",
                    alert.eventKey());

        } catch (Exception ex) {

            LOG.warn("Notification requires review: {}",
                    alert.eventKey());
        }
    }


    public void afterCommit(Runnable action) {
        if (!enabled) {
            return;
        }

        Runnable safeAction = () -> {
            try {
                action.run();
            } catch (Exception ex) {
                LOG.warn("Notification processing failed", ex);
            }
        };

        if (TransactionSynchronizationManager.isSynchronizationActive()
                && TransactionSynchronizationManager.isActualTransactionActive()) {

            TransactionSynchronizationManager.registerSynchronization(
                    new TransactionSynchronization() {
                        @Override
                        public void afterCommit() {
                            safeAction.run();
                        }
                    }
            );
        } else {
            safeAction.run();
        }
    }

    public void purchaseApproved(
            Long employeeId,
            Long warehouseId,
            Long orderId,
            String orderNumber,
            Long version) {

        Alert alert = new Alert(
                employeeId,
                warehouseId,
                Type.PO_APPROVED,
                "Purchase order approved",
                "Purchase order " + orderNumber + " has been approved.",
                "PurchaseOrder",
                orderId,
                "po-approved:" + orderId + ":" + version
        );

        afterCommit(() -> notifyEmployee(alert));
    }

    private List<Long> warehouseRecipients(Long warehouseId) {

        return tx.execute(status -> db.all(
                        EmployeeWarehouse.class,
                        "e.warehouseId=:w",
                        Map.of("w", warehouseId)
                ).stream()
                .map(EmployeeWarehouse::employeeId)
                .distinct()
                .toList());
    }

    public void lowStock(
            Long warehouseId,
            Long productId,
            String productName,
            BigDecimal available,
            String eventKey) {

        afterCommit(() -> {
            for (Long employeeId : warehouseRecipients(warehouseId)) {

                notifyEmployee(new Alert(
                        employeeId,
                        warehouseId,
                        Type.LOW_STOCK,
                        "Low stock alert",
                        productName + " has low available stock: "
                                + available.toPlainString(),
                        "Product",
                        productId,
                        "low-stock:" + eventKey
                ));
            }
        });
    }

    @Scheduled(fixedDelay = 300000, initialDelay = 60000)
    public void checkOverdueDeliveries() {

        if (!enabled) {
            return;
        }

        try {
            LocalDate today = LocalDate.now(ZoneOffset.UTC);

            var alerts = tx.execute(status -> db.all(
                    PurchaseOrder.class,
                    "e.expectedArrival < :today and e.status in :statuses",
                    Map.of(
                            "today", today,
                            "statuses", Set.of(
                                    PurchaseStatus.CONFIRMED,
                                    PurchaseStatus.IN_TRANSIT,
                                    PurchaseStatus.PARTIALLY_RECEIVED
                            )
                    )
            ).stream().map(p -> new Alert(
                    p.createdBy(),
                    p.warehouseId(),
                    Type.DELIVERY_OVERDUE,
                    "Purchase delivery overdue",
                    "Purchase order " + p.orderNumber()
                            + " was expected on " + p.expectedArrival()
                            + " and has not been fully received.",
                    "PurchaseOrder",
                    p.id(),
                    "delivery-overdue:" + p.id()
                            + ":" + p.expectedArrival()
            )).toList());

            if (alerts != null) {
                alerts.forEach(this::notifyEmployee);
            }

        } catch (Exception ex) {
            LOG.warn("Overdue delivery check failed", ex);
        }
    }


}
