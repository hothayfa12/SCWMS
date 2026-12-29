
package com.scwms.inventory;

import com.scwms.catalog.entity.Product;
import com.scwms.common.ApiException;
import com.scwms.common.References;
import com.scwms.common.persistence.Store;
import com.scwms.integration.notification.EmployeeNotificationService;
import com.scwms.inventory.entity.InventoryBalance;
import com.scwms.inventory.entity.StockMovement;
import com.scwms.security.Actor;
import com.scwms.warehouse.entity.Warehouse;

import org.junit.jupiter.api.*;

import java.math.BigDecimal;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.Mockito.*;
import static org.mockito.ArgumentMatchers.*;

class InventoryServiceTest {

    private Store db;
    private Actor actor;
    private EmployeeNotificationService notifications;
    private InventoryService service;
    private InventoryBalance balance;

    private static BigDecimal n(String value) {
        return new BigDecimal(value);
    }

    @BeforeEach
    void setUp() {
        db = mock(Store.class);
        actor = mock(Actor.class);
        notifications = mock(EmployeeNotificationService.class);

        service = new InventoryServiceImpl(
                db, actor, mock(References.class), notifications
        );

        balance = new InventoryBalance()
                .warehouseId(1L)
                .productId(2L)
                .usablePhysical(n("100"))
                .reserved(n("0"))
                .damaged(n("0"));

        balance.id(3L);

        when(actor.id()).thenReturn(4L);

        when(db.get(Product.class, 2L))
                .thenReturn(new Product()
                        .name("Test product")
                        .lowStockThreshold(n("20")));
    }

    private void change(String usable, String reserved,
                        String damaged, String type) {

        service.change(
                balance,
                n(usable),
                n(reserved),
                n(damaged),
                type,
                "SALES_ORDER",
                5L,
                "test:" + type
        );
    }

    private void quantity(String expected, BigDecimal actual) {
        assertEquals(0, n(expected).compareTo(actual));
    }

    @Test
    void reservationDoesNotReducePhysicalStock() {
        change("0", "30", "0", "RESERVE");

        quantity("100", balance.usablePhysical());
        quantity("30", balance.reserved());
        quantity("70",
                balance.usablePhysical().subtract(balance.reserved()));
    }

    @Test
    void releaseRestoresAvailableStock() {
        balance.reserved(n("30"));

        change("0", "-30", "0", "RELEASE");

        quantity("100", balance.usablePhysical());
        quantity("0", balance.reserved());
    }

    @Test
    void dispatchReducesPhysicalAndReservedStock() {
        balance.reserved(n("30"));

        change("-30", "-30", "0", "SALE_DISPATCH");

        quantity("70", balance.usablePhysical());
        quantity("0", balance.reserved());
    }

    @Test
    void rejectsOverReservation() {
        assertThrows(ApiException.class,
                () -> change("0", "101", "0", "RESERVE"));

        quantity("0", balance.reserved());
        verify(db, never()).add(any(StockMovement.class));
    }

    @Test
    void rejectsNegativePhysicalStock() {
        assertThrows(ApiException.class,
                () -> change("-101", "0", "0", "SALE_DISPATCH"));

        quantity("100", balance.usablePhysical());
    }

    @Test
    void rejectsNegativeReservedStock() {
        assertThrows(ApiException.class,
                () -> change("0", "-1", "0", "RELEASE"));
    }

    @Test
    void damagedStockDoesNotIncreaseAvailableStock() {
        change("0", "0", "10", "RECEIPT");

        quantity("100", balance.usablePhysical());
        quantity("10", balance.damaged());
    }

    @Test
    void recordsStockMovement() {
        change("0", "10", "0", "RESERVE");

        verify(db).add(any(StockMovement.class));
    }

    @Test
    void triggersLowStockAlertAtThreshold() {
        change("0", "80", "0", "RESERVE");

        verify(notifications).lowStock(
                1L, 2L, "Test product",
                n("20"), "test:RESERVE"
        );
    }

    @Test
    void doesNotRepeatAlertBelowThreshold() {
        balance.reserved(n("85"));

        change("0", "5", "0", "RESERVE");

        verifyNoInteractions(notifications);
    }

    @Test
    void doesNotAlertWhenStockIncreases() {
        balance.reserved(n("85"));

        change("0", "-30", "0", "RELEASE");

        verifyNoInteractions(notifications);
    }

    @Test
    void locksWarehouseBeforeStockMutation() {
        service.lockWarehouse(1L);

        var order = inOrder(actor, db);

        order.verify(actor).warehouse(1L);
        order.verify(db).lock(Warehouse.class, 1L);
    }
}
