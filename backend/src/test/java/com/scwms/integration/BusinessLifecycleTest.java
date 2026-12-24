
package com.scwms.integration;

import com.scwms.common.ApiException;
import com.scwms.procurement.PurchaseService;
import com.scwms.procurement.dto.PurchaseRequests;
import com.scwms.sales.SalesService;
import com.scwms.sales.dto.SalesRequests;
import com.scwms.shipment.ShipmentService;
import com.scwms.user.EmployeeService;
import com.scwms.user.dto.EmployeeRequests;
import com.scwms.auth.AuthService;

import org.junit.jupiter.api.*;
import org.junit.jupiter.api.condition.EnabledIfSystemProperty;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.security.authentication.UsernamePasswordAuthenticationToken;
import org.springframework.security.core.authority.SimpleGrantedAuthority;
import org.springframework.security.core.context.SecurityContextHolder;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.security.crypto.password.PasswordEncoder;

import java.math.BigDecimal;
import java.time.LocalDate;
import java.util.List;
import java.util.Map;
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
        named = "scwms.integration.tests",
        matches = "true"
)
@Transactional
class BusinessLifecycleTest {

    @Autowired
    private PurchaseService purchases;

    @Autowired
    private SalesService sales;

    @Autowired
    private ShipmentService shipments;

    @Autowired
    private EmployeeService employees;

    @Autowired
    private AuthService auth;

    @Autowired
    private PasswordEncoder encoder;

    @Autowired
    private JdbcTemplate jdbc;

    private void loginAs(long id, String role) {

        var authentication =
                UsernamePasswordAuthenticationToken.authenticated(
                        Long.toString(id),
                        null,
                        List.of(new SimpleGrantedAuthority("ROLE_" + role))
                );

        SecurityContextHolder.getContext()
                .setAuthentication(authentication);
    }

    @AfterEach
    void clearAuthentication() {
        SecurityContextHolder.clearContext();
    }

    private String key() {
        return UUID.randomUUID().toString();
    }

    private Long id(Map<String, Object> result) {
        return Long.valueOf(result.get("id").toString());
    }

    private Long version(Map<String, Object> result) {
        return Long.valueOf(result.get("version").toString());
    }

    private BigDecimal number(String value) {
        return new BigDecimal(value);
    }

    private void assertAmount(
            BigDecimal expected,
            BigDecimal actual
    ) {
        assertNotNull(actual);
        assertEquals(0, expected.compareTo(actual));
    }

    private BigDecimal stock(String column) {

        if (!List.of(
                "usable_physical",
                "reserved",
                "available",
                "damaged"
        ).contains(column)) {
            throw new IllegalArgumentException("Invalid column");
        }

        return jdbc.queryForObject(
                "select " + column +
                        " from inventory_balances" +
                        " where product_id=1 and warehouse_id=1",
                BigDecimal.class
        );
    }

    private Map<String, Object> purchaseRow(Long id) {

        return jdbc.queryForMap(
                "select * from purchase_orders where id=?",
                id
        );
    }

    private Map<String, Object> createPurchase() {

        loginAs(2, "PO");

        var request = new PurchaseRequests.Write(
                "1",
                "1",
                LocalDate.now().toString(),
                "USD",
                "Integration test",
                List.of(
                        new PurchaseRequests.Item(
                                "1", "5", "20", null
                        )
                ),
                null
        );

        return purchases.save(null, request, Map.of());
    }

    private Map<String, Object> purchaseAction(
            Map<String, Object> order,
            String action,
            String reason
    ) {

        Long v = version(order);

        Object request = reason == null
                ? new PurchaseRequests.Version(v)
                : new PurchaseRequests.Reason(v, reason);

        return purchases.command(
                id(order),
                action,
                v,
                reason,
                key(),
                request
        );
    }

    private SalesRequests.Write salesRequest(String quantity) {

        return new SalesRequests.Write(
                "1",
                "1",
                new SalesRequests.Address("1"),
                "Integration test",
                List.of(
                        new SalesRequests.Item(
                                "1", quantity, "29"
                        )
                ),
                "USD"
        );
    }

    @Test
    void purchaseSubmissionAndApprovalArePersisted() {

        var order = createPurchase();
        Long orderId = id(order);

        assertEquals("DRAFT",
                purchaseRow(orderId).get("status"));

        order = purchaseAction(order, "submit", null);

        var submitted = purchaseRow(orderId);

        assertEquals("PENDING_APPROVAL",
                submitted.get("status"));

        assertNotNull(submitted.get("submitted_at"));

        loginAs(1, "ADMIN");

        purchaseAction(order, "approve", null);

        var approved = purchaseRow(orderId);

        assertEquals("AWAITING_CONFIRMATION",
                approved.get("status"));

        assertEquals(1L,
                ((Number) approved.get("approved_by")).longValue());

        assertNotNull(approved.get("approved_at"));
        assertNull(approved.get("rejection_reason"));

        assertEquals("DISABLED",
                approved.get("email_send_status"));
    }

    @Test
    void purchaseRejectionAndRevisionArePersisted() {

        var order = createPurchase();
        Long orderId = id(order);

        order = purchaseAction(order, "submit", null);

        loginAs(1, "ADMIN");

        order = purchaseAction(
                order,
                "reject",
                "Integration rejection"
        );

        var rejected = purchaseRow(orderId);

        assertEquals("REJECTED", rejected.get("status"));

        assertEquals(
                "Integration rejection",
                rejected.get("rejection_reason")
        );

        loginAs(2, "PO");

        purchaseAction(order, "revise", null);

        var revised = purchaseRow(orderId);

        assertEquals("DRAFT", revised.get("status"));
        assertNull(revised.get("submitted_at"));
        assertNull(revised.get("approved_by"));
        assertNull(revised.get("approved_at"));
        assertNull(revised.get("rejection_reason"));
    }

    @Test
    void purchaseCancellationTimestampIsPersisted() {

        var order = createPurchase();

        purchaseAction(
                order,
                "cancel",
                "Integration cancellation"
        );

        var row = purchaseRow(id(order));

        assertEquals("CANCELLED", row.get("status"));
        assertNotNull(row.get("cancelled_at"));
    }

    @Test
    void partialAndCompleteReceiptUpdateInventory() {

        BigDecimal physicalBefore = stock("usable_physical");
        BigDecimal damagedBefore = stock("damaged");

        var order = createPurchase();
        Long orderId = id(order);

        order = purchaseAction(order, "submit", null);

        loginAs(1, "ADMIN");

        order = purchaseAction(order, "approve", null);

        loginAs(2, "PO");

        order = purchases.confirm(
                orderId,
                new PurchaseRequests.Confirmation(
                        version(order),
                        LocalDate.now().plusDays(3).toString(),
                        "TEST-SUPPLIER",
                        null
                ),
                key()
        );

        var items = (List<?>) order.get("items");
        var item = (Map<?, ?>) items.getFirst();
        String itemId = item.get("id").toString();

        loginAs(4, "WO");

        var partial = purchases.receive(
                orderId,
                new PurchaseRequests.Receive(
                        version(order),
                        List.of(
                                new PurchaseRequests.ReceiptLine(
                                        itemId, "2", "1", null
                                )
                        )
                ),
                key()
        );

        var row = purchaseRow(orderId);

        assertEquals("PARTIALLY_RECEIVED", row.get("status"));
        assertNull(row.get("received_at"));

        assertAmount(
                physicalBefore.add(number("2")),
                stock("usable_physical")
        );

        assertAmount(
                damagedBefore.add(number("1")),
                stock("damaged")
        );

        purchases.receive(
                orderId,
                new PurchaseRequests.Receive(
                        version(partial),
                        List.of(
                                new PurchaseRequests.ReceiptLine(
                                        itemId, "2", "0", null
                                )
                        )
                ),
                key()
        );

        row = purchaseRow(orderId);

        assertEquals("RECEIVED", row.get("status"));
        assertNotNull(row.get("received_at"));

        assertAmount(
                physicalBefore.add(number("4")),
                stock("usable_physical")
        );

        assertAmount(
                damagedBefore.add(number("1")),
                stock("damaged")
        );
    }

    @Test
    void salesCancellationReleasesReservedStock() {

        loginAs(6, "SO");

        BigDecimal physicalBefore = stock("usable_physical");
        BigDecimal reservedBefore = stock("reserved");

        var order = sales.create(
                salesRequest("2"), key()
        );

        assertAmount(
                reservedBefore.add(number("2")),
                stock("reserved")
        );

        sales.cancel(
                id(order),
                new SalesRequests.Cancel(
                        version(order),
                        "Integration cancellation"
                ),
                key()
        );

        assertAmount(reservedBefore, stock("reserved"));
        assertAmount(physicalBefore, stock("usable_physical"));

        var row = jdbc.queryForMap(
                "select * from sales_orders where id=?",
                id(order)
        );

        assertEquals("CANCELLED", row.get("status"));

        assertEquals(
                6L,
                ((Number) row.get("cancelled_by")).longValue()
        );

        assertNotNull(row.get("cancelled_at"));
    }

    @Test
    void shipmentDispatchDeductsStockOnlyOnce() {

        loginAs(6, "SO");

        BigDecimal physicalBefore = stock("usable_physical");
        BigDecimal reservedBefore = stock("reserved");

        var order = sales.create(
                salesRequest("2"), key()
        );

        Long shipmentId = Long.valueOf(
                order.get("shipmentId").toString()
        );

        loginAs(4, "WO");

        var shipment = shipments.get(shipmentId);

        shipment = shipments.command(
                shipmentId,
                "prepare",
                new SalesRequests.Version(version(shipment)),
                key()
        );

        shipment = shipments.command(
                shipmentId,
                "dispatch",
                new SalesRequests.Version(version(shipment)),
                key()
        );

        assertAmount(
                physicalBefore.subtract(number("2")),
                stock("usable_physical")
        );

        assertAmount(reservedBefore, stock("reserved"));

        shipments.command(
                shipmentId,
                "deliver",
                new SalesRequests.Version(version(shipment)),
                key()
        );

        assertAmount(
                physicalBefore.subtract(number("2")),
                stock("usable_physical")
        );

        assertAmount(reservedBefore, stock("reserved"));

        assertEquals(
                "COMPLETED",
                jdbc.queryForObject(
                        "select status from sales_orders where id=?",
                        String.class,
                        id(order)
                )
        );
    }

    @Test
    void salesIdempotencyDoesNotReserveStockTwice() {

        loginAs(6, "SO");

        BigDecimal reservedBefore = stock("reserved");

        String requestKey = key();
        var request = salesRequest("2");

        var first = sales.create(request, requestKey);
        var second = sales.create(request, requestKey);

        assertEquals(id(first), id(second));

        assertAmount(
                reservedBefore.add(number("2")),
                stock("reserved")
        );
    }

    @Test
    void rejectsSalesWhenStockIsInsufficient() {

        loginAs(6, "SO");

        var ex = assertThrows(
                ApiException.class,
                () -> sales.create(
                        salesRequest("9999"), key()
                )
        );

        assertEquals(409, ex.status());
        assertEquals("INSUFFICIENT_STOCK", ex.code());
    }

    @Test
    void warehouseAssignmentRecordsAdministrator() {

        loginAs(1, "ADMIN");

        var employee = employees.get(4L);

        employees.assign(
                4L,
                new EmployeeRequests.Assign(
                        List.of("1", "2"),
                        version(employee)
                )
        );

        Integer count = jdbc.queryForObject(
                """
                select count(*)
                from employee_warehouses
                where employee_id=4 and assigned_by=1
                """,
                Integer.class
        );

        assertEquals(2, count);
    }

    @Test
    void successfulLoginPersistsLastLoginTimestamp() {

        String password = "IntegrationTestPassword2026";

        String email = jdbc.queryForObject(
                "select email from employees where id=2",
                String.class
        );

        jdbc.update(
                """
                update employees
                set password_hash=?, last_login_at=null
                where id=2
                """,
                encoder.encode(password)
        );

        auth.login(email, password);

        jdbc.queryForObject(
                "select count(*) from employees where id=2",
                Integer.class
        );

        // Flush pending JPA changes before checking SQL.
        flushPersistence();

        assertNotNull(
                jdbc.queryForMap(
                        "select last_login_at from employees where id=2"
                ).get("last_login_at")
        );
    }

    @Autowired
    private com.scwms.common.persistence.Store store;

    private void flushPersistence() {
        store.flush();
    }
}
