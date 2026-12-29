
package com.scwms.integration.notification;

import com.scwms.common.domain.RecordStatus;
import com.scwms.common.domain.Role;
import com.scwms.common.persistence.Store;
import com.scwms.integration.email.GmailGateway;
import com.scwms.user.entity.Employee;
import com.scwms.warehouse.entity.EmployeeWarehouse;
import com.mongodb.client.result.UpdateResult;

import org.bson.Document;
import org.bson.BsonObjectId;
import org.bson.types.ObjectId;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.data.mongodb.core.MongoTemplate;
import org.springframework.data.mongodb.core.query.Query;
import org.springframework.data.mongodb.core.query.Update;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.TransactionDefinition;
import org.springframework.transaction.support.SimpleTransactionStatus;
import org.springframework.transaction.support.TransactionTemplate;
import org.springframework.transaction.support.TransactionSynchronizationManager;

import java.util.Map;
import java.util.Optional;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.Mockito.*;
import static org.mockito.ArgumentMatchers.*;

class EmployeeNotificationServiceTest {

    private Store db;
    private MongoTemplate mongo;
    private GmailGateway gmail;
    private TransactionTemplate tx;
    private EmployeeNotificationService service;
    private EmployeeNotificationService.Alert alert;

    @BeforeEach
    void setUp() {

        db = mock(Store.class);
        mongo = mock(MongoTemplate.class);
        gmail = mock(GmailGateway.class);

        var manager = mock(PlatformTransactionManager.class);

        when(manager.getTransaction(
                any(TransactionDefinition.class)))
                .thenAnswer(invocation ->
                        new SimpleTransactionStatus());

        tx = new TransactionTemplate(manager);

        service = new EmployeeNotificationServiceImpl(
                db, mongo, gmail, tx, true, true
        );

        alert = new EmployeeNotificationService.Alert(
                1L,
                2L,
                EmployeeNotificationService.Type.PO_APPROVED,
                "Purchase order approved",
                "Your purchase order has been approved.",
                "PurchaseOrder",
                10L,
                "po-approved:10:1"
        );
    }

    private void employee(Role role, RecordStatus status) {

        var employee = new Employee()
                .role(role)
                .status(status)
                .email("employee@example.com");

        employee.id(1L);

        when(db.first(
                eq(Employee.class),
                anyString(),
                anyMap()
        )).thenReturn(Optional.of(employee));
    }

    private void preferences(boolean enabled) {

        when(mongo.findOne(
                any(Query.class),
                eq(Document.class),
                eq("user_preferences")
        )).thenReturn(
                new Document("emailNotifications",
                        new Document("purchaseApprovals", enabled)
                                .append("lowStock", false)
                                .append("deliveryDelays", false))
        );
    }

    private void newNotification() {

        when(mongo.upsert(
                any(Query.class),
                any(Update.class),
                eq("notifications")
        )).thenReturn(
                UpdateResult.acknowledged(
                        0, 0L,
                        new BsonObjectId(new ObjectId())
                )
        );
    }

    @Test
    void sendsNotificationToEligibleEmployee() {

        employee(Role.ADMIN, RecordStatus.ACTIVE);
        preferences(true);
        newNotification();

        when(gmail.send(anyString(), anyString(), anyString()))
                .thenReturn(
                        new GmailGateway.Outcome(
                                "SENT", "message-1", "thread-1")
                );

        service.notifyEmployee(alert);

        verify(gmail).send(
                "employee@example.com",
                alert.title(),
                alert.message()
        );

        verify(mongo).updateFirst(
                any(Query.class),
                any(Update.class),
                eq("notifications")
        );
    }

    @Test
    void doesNotSendWhenPreferenceIsDisabled() {

        employee(Role.ADMIN, RecordStatus.ACTIVE);
        preferences(false);

        service.notifyEmployee(alert);

        verifyNoInteractions(gmail);
    }

    @Test
    void doesNotSendToInactiveEmployee() {

        employee(Role.ADMIN, RecordStatus.INACTIVE);

        service.notifyEmployee(alert);

        verifyNoInteractions(gmail);
    }

    @Test
    void doesNotSendToMissingEmployee() {

        when(db.first(
                eq(Employee.class),
                anyString(),
                anyMap()
        )).thenReturn(Optional.empty());

        service.notifyEmployee(alert);

        verifyNoInteractions(gmail);
    }

    @Test
    void doesNotSendToUnauthorizedWarehouse() {

        employee(Role.WO, RecordStatus.ACTIVE);

        when(db.count(
                eq(EmployeeWarehouse.class),
                anyString(),
                anyMap()
        )).thenReturn(0L);

        service.notifyEmployee(alert);

        verifyNoInteractions(gmail);
    }

    @Test
    void doesNotSendPurchaseAlertToSalesOfficer() {

        employee(Role.SO, RecordStatus.ACTIVE);

        service.notifyEmployee(alert);

        verifyNoInteractions(gmail);
    }

    @Test
    void doesNotSendDuplicateNotification() {

        employee(Role.ADMIN, RecordStatus.ACTIVE);
        preferences(true);

        when(mongo.upsert(
                any(Query.class),
                any(Update.class),
                eq("notifications")
        )).thenReturn(
                UpdateResult.acknowledged(1, 0L, null)
        );

        service.notifyEmployee(alert);

        verifyNoInteractions(gmail);
    }

    @Test
    void doesNotSendWhenNotificationsAreGloballyDisabled() {

        var disabledService =
                new EmployeeNotificationServiceImpl(
                        db, mongo, gmail, tx, true, false
                );

        disabledService.notifyEmployee(alert);

        verifyNoInteractions(db, mongo, gmail);
    }

    @Test
    void doesNotSendWhenGmailIsDisabled() {

        var disabledService =
                new EmployeeNotificationServiceImpl(
                        db, mongo, gmail, tx, false, true
                );

        disabledService.notifyEmployee(alert);

        verifyNoInteractions(db, mongo, gmail);
    }

    @Test
    void doesNotSendWithoutPreferences() {

        employee(Role.ADMIN, RecordStatus.ACTIVE);

        service.notifyEmployee(alert);

        verifyNoInteractions(gmail);
    }

    @Test
    void waitsUntilTransactionCommits() {

        Runnable action = mock(Runnable.class);

        TransactionSynchronizationManager.initSynchronization();
        TransactionSynchronizationManager
                .setActualTransactionActive(true);

        try {
            service.afterCommit(action);

            verifyNoInteractions(action);

            var callbacks = TransactionSynchronizationManager
                    .getSynchronizations();

            assertEquals(1, callbacks.size());

            callbacks.forEach(callback ->
                    callback.afterCommit());

            verify(action).run();

        } finally {
            TransactionSynchronizationManager.clearSynchronization();
            TransactionSynchronizationManager
                    .setActualTransactionActive(false);
        }
    }
}
