
package com.scwms.integration;

import com.scwms.integration.email.GmailGateway;
import com.scwms.integration.notification.EmployeeNotificationService;
import com.scwms.integration.notification.EmployeeNotificationServiceImpl;
import com.scwms.account.PreferencesService;
import com.scwms.common.persistence.Store;

import org.bson.Document;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.condition.EnabledIfSystemProperty;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.data.mongodb.core.MongoTemplate;
import org.springframework.data.mongodb.core.query.Criteria;
import org.springframework.data.mongodb.core.query.Query;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.transaction.support.TransactionTemplate;
import org.springframework.security.authentication.UsernamePasswordAuthenticationToken;
import org.springframework.security.core.authority.SimpleGrantedAuthority;
import org.springframework.security.core.context.SecurityContextHolder;

import java.util.List;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.*;

@SpringBootTest(properties = {
        "spring.datasource.url=jdbc:mysql://127.0.0.1:3306/scwms?serverTimezone=UTC",
        "spring.datasource.username=scwms_test",
        "spring.datasource.password=ScwmsTestPass2026",
        "spring.mongodb.uri=mongodb://scwms_test:ScwmsMongoTest2026@127.0.0.1:27017/scwms?authSource=admin",
        "spring.jpa.database-platform=org.hibernate.dialect.MySQLDialect",
        "spring.jpa.hibernate.ddl-auto=validate",
        "scwms.gmail.enabled=false",
        "scwms.notifications.enabled=false",
        "scwms.scheduling.enabled=false"
})
@ActiveProfiles("local")
@EnabledIfSystemProperty(
        named = "scwms.live.email.test",
        matches = "true"
)
class LiveNotificationTest {

    @Autowired
    private Store db;

    @Autowired
    private MongoTemplate mongo;

    @Autowired
    private GmailGateway gmail;

    @Autowired
    private TransactionTemplate tx;

    @Autowired
    private JdbcTemplate jdbc;

    @Autowired
    private PreferencesService preferences;

    @Test
    void sendsEmployeeNotificationAndPreventsDuplicates() {

        String recipient = System.getenv("SCWMS_TEST_EMAIL");

        assertNotNull(recipient, "SCWMS_TEST_EMAIL required");
        assertFalse(recipient.isBlank());

        long employeeId = 2L;

        String originalEmail = jdbc.queryForObject(
                "select email from employees where id=?",
                String.class,
                employeeId
        );

        Query preferenceKey = Query.query(
                Criteria.where("employeeId").is(employeeId)
        );

        Document originalPreferences = mongo.findOne(
                preferenceKey,
                Document.class,
                "user_preferences"
        );

        String eventKey = "integration-test:" + UUID.randomUUID();

        Query notificationKey = Query.query(
                Criteria.where("employeeId").is(employeeId)
                        .and("eventKey").is(eventKey)
        );

        try {

            jdbc.update(
                    "update employees set email=? where id=?",
                    recipient,
                    employeeId
            );

            var authentication =
                    UsernamePasswordAuthenticationToken.authenticated(
                            Long.toString(employeeId),
                            null,
                            List.of(
                                    new SimpleGrantedAuthority("ROLE_PO")
                            )
                    );

            SecurityContextHolder.getContext()
                    .setAuthentication(authentication);

            var saved = preferences.put(
                    new PreferencesService.Write(
                            "LIGHT", 20, true
                    )
            );

            assertEquals(
                    Boolean.TRUE,
                    saved.get("emailNotifications")
            );

            var service = new EmployeeNotificationServiceImpl(
                    db, mongo, gmail, tx, true, true
            );

            var alert = new EmployeeNotificationService.Alert(
                    employeeId,
                    1L,
                    EmployeeNotificationService.Type.PO_APPROVED,
                    "SCWMS - Employee Notification Test",
                    "Your SCWMS email notifications are working correctly.",
                    "PurchaseOrder",
                    1L,
                    eventKey
            );

            service.notifyEmployee(alert);

            Document notification = mongo.findOne(
                    notificationKey,
                    Document.class,
                    "notifications"
            );

            assertNotNull(notification);

            System.out.println(
                    "Notification status: "
                            + notification.getString("emailStatus")
            );

            assertEquals(
                    "SENT",
                    notification.getString("emailStatus")
            );

            String messageId =
                    notification.getString("providerMessageId");

            assertNotNull(messageId);

            assertNotNull(notification.get("emailSentAt"));

            // Repeat the same event.
            service.notifyEmployee(alert);

            assertEquals(
                    1L,
                    mongo.count(notificationKey, "notifications")
            );

            var repeated = mongo.findOne(
                    notificationKey,
                    Document.class,
                    "notifications"
            );

            assertNotNull(repeated);

            assertEquals(
                    messageId,
                    repeated.getString("providerMessageId")
            );

            System.out.println("Gmail delivery request: SUCCESS");
            System.out.println("MongoDB persistence: SUCCESS");
            System.out.println("Duplicate event protection: SUCCESS");

        } finally {

            jdbc.update(
                    "update employees set email=? where id=?",
                    originalEmail,
                    employeeId
            );

            mongo.remove(
                    preferenceKey,
                    "user_preferences"
            );

            if (originalPreferences != null) {
                mongo.insert(
                        originalPreferences,
                        "user_preferences"
                );
            }

            SecurityContextHolder.clearContext();
        }
    }
}
