
package com.scwms.integration;

import com.scwms.common.Api;
import com.scwms.common.ApiException;
import com.scwms.common.idempotency.IdempotencyService;
import com.scwms.common.persistence.Store;
import com.scwms.inventory.entity.InventoryBalance;
import com.scwms.inventory.StockRules;
import org.junit.jupiter.api.condition.EnabledIfSystemProperty;
import org.junit.jupiter.api.*;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.security.authentication.UsernamePasswordAuthenticationToken;
import org.springframework.security.core.authority.SimpleGrantedAuthority;
import org.springframework.security.core.context.SecurityContextHolder;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.transaction.support.TransactionTemplate;

import java.math.BigDecimal;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import java.util.concurrent.*;
import java.util.concurrent.atomic.AtomicInteger;
import java.util.function.Supplier;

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
class DatabaseConcurrencyTest {

    @Autowired
    private Store db;

    @Autowired
    private JdbcTemplate jdbc;

    @Autowired
    private TransactionTemplate tx;

    @Autowired
    private IdempotencyService idem;

    private BigDecimal originalPhysical;
    private BigDecimal originalReserved;
    private BigDecimal originalDamaged;
    private Long originalVersion;

    private static final long BALANCE_ID = 1L;

    @BeforeEach
    void saveOriginalBalance() {

        var row = jdbc.queryForMap(
                "select usable_physical, reserved, damaged, version " +
                        "from inventory_balances where id=?",
                BALANCE_ID
        );

        originalPhysical =
                (BigDecimal) row.get("usable_physical");

        originalReserved =
                (BigDecimal) row.get("reserved");

        originalDamaged =
                (BigDecimal) row.get("damaged");

        originalVersion =
                ((Number) row.get("version")).longValue();
    }

    @AfterEach
    void restoreBalance() {

        jdbc.update("""
                update inventory_balances
                set usable_physical=?, reserved=?,
                    damaged=?, version=?
                where id=?
                """,
                originalPhysical,
                originalReserved,
                originalDamaged,
                originalVersion,
                BALANCE_ID
        );

        SecurityContextHolder.clearContext();
    }

    private BigDecimal number(String value) {
        return new BigDecimal(value);
    }

    private void prepareBalance() {

        jdbc.update("""
                update inventory_balances
                set usable_physical=10,
                    reserved=0,
                    damaged=0
                where id=?
                """, BALANCE_ID);
    }

    private void authenticate() {

        var auth =
                UsernamePasswordAuthenticationToken.authenticated(
                        "1", null,
                        List.of(
                                new SimpleGrantedAuthority("ROLE_ADMIN")
                        )
                );

        SecurityContextHolder.getContext()
                .setAuthentication(auth);
    }

    private <T> List<T> concurrently(
            Supplier<T> first,
            Supplier<T> second
    ) throws Exception {

        var pool = Executors.newFixedThreadPool(2);
        var ready = new CountDownLatch(2);
        var start = new CountDownLatch(1);

        try {

            Future<T> a = pool.submit(() -> {

                ready.countDown();
                start.await();

                return first.get();
            });

            Future<T> b = pool.submit(() -> {

                ready.countDown();
                start.await();

                return second.get();
            });

            assertTrue(ready.await(10, TimeUnit.SECONDS));

            start.countDown();

            return List.of(
                    a.get(30, TimeUnit.SECONDS),
                    b.get(30, TimeUnit.SECONDS)
            );

        } finally {

            start.countDown();
            pool.shutdownNow();

            assertTrue(pool.awaitTermination(
                    30, TimeUnit.SECONDS
            ));
        }
    }

    private boolean reserveSeven() {

        return tx.execute(status -> {

            var balance =
                    db.lock(InventoryBalance.class, BALANCE_ID);

            var nextReserved =
                    balance.reserved().add(number("7"));

            if (nextReserved.compareTo(
                    balance.usablePhysical()) > 0) {

                return false;
            }

            StockRules.check(
                    balance.usablePhysical(),
                    nextReserved,
                    balance.damaged()
            );

            balance.reserved(nextReserved);

            db.flush();

            return true;
        });
    }

    @Test
    void preventsConcurrentOverReservation()
            throws Exception {

        prepareBalance();

        var results = concurrently(
                this::reserveSeven,
                this::reserveSeven
        );

        assertEquals(1L,
                results.stream().filter(Boolean::booleanValue)
                        .count());

        var reserved = jdbc.queryForObject(
                "select reserved from inventory_balances where id=?",
                BigDecimal.class,
                BALANCE_ID
        );

        assertEquals(0, number("7").compareTo(reserved));
    }

    @Test
    void preventsConcurrentStaleUpdates()
            throws Exception {

        Long expected = originalVersion;

        Supplier<Boolean> update = () -> {

            try {

                return tx.execute(status -> {

                    var balance = db.lock(
                            InventoryBalance.class,
                            BALANCE_ID
                    );

                    Api.version(balance.version(), expected);

                    balance.usablePhysical(
                            balance.usablePhysical()
                                    .add(number("1"))
                    );

                    db.flush();

                    return true;
                });

            } catch (ApiException ex) {

                assertEquals(409, ex.status());
                assertEquals("VERSION_CONFLICT", ex.code());

                return false;
            }
        };

        var results = concurrently(update, update);

        assertEquals(1L,
                results.stream().filter(Boolean::booleanValue)
                        .count());

        Long actual = jdbc.queryForObject(
                "select version from inventory_balances where id=?",
                Long.class,
                BALANCE_ID
        );

        assertEquals(expected + 1, actual);
    }

    @Test
    void rollsBackFailedTransaction() {

        assertThrows(IllegalStateException.class, () ->

                tx.executeWithoutResult(status -> {

                    var balance = db.lock(
                            InventoryBalance.class,
                            BALANCE_ID
                    );

                    balance.usablePhysical(
                            balance.usablePhysical()
                                    .add(number("5"))
                    );

                    db.flush();

                    throw new IllegalStateException(
                            "Simulated transaction failure"
                    );
                })
        );

        var physical = jdbc.queryForObject(
                "select usable_physical from inventory_balances where id=?",
                BigDecimal.class,
                BALANCE_ID
        );

        assertEquals(
                0,
                originalPhysical.compareTo(physical)
        );
    }

    @Test
    void executesConcurrentIdempotentCommandOnlyOnce()
            throws Exception {

        String key = UUID.randomUUID().toString();

        String operation = "test:concurrency";

        var executions = new AtomicInteger();

        Supplier<Map<String, Object>> request = () -> {

            authenticate();

            try {

                return tx.execute(status ->

                        idem.execute(
                                operation,
                                key,
                                Map.of("quantity", 7),
                                200,
                                () -> {

                                    executions.incrementAndGet();

                                    return Map.of("id", "123");
                                }
                        )
                );

            } finally {

                SecurityContextHolder.clearContext();
            }
        };

        try {

            var results = concurrently(request, request);

            assertEquals(1, executions.get());

            assertEquals(results.get(0), results.get(1));

            assertEquals("123", results.get(0).get("id"));

            Integer records = jdbc.queryForObject("""
                    select count(*)
                    from idempotency_records
                    where operation=? and request_key=?
                    """,
                    Integer.class,
                    operation,
                    key
            );

            assertEquals(1, records);

        } finally {

            jdbc.update("""
                    delete from idempotency_records
                    where operation=? and request_key=?
                    """,
                    operation,
                    key
            );
        }
    }
}
