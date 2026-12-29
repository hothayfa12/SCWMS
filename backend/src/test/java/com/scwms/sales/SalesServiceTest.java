
package com.scwms.sales;

import com.scwms.audit.AuditService;
import com.scwms.common.*;
import com.scwms.common.domain.*;
import com.scwms.common.idempotency.IdempotencyService;
import com.scwms.common.persistence.Store;
import com.scwms.inventory.InventoryService;
import com.scwms.inventory.entity.InventoryBalance;
import com.scwms.sales.entity.*;
import com.scwms.security.Actor;

import org.junit.jupiter.api.*;

import java.math.BigDecimal;
import java.util.List;
import java.util.Map;
import java.util.Optional;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.Mockito.*;

class SalesServiceTest {

    private Store db;
    private Actor actor;
    private InventoryService inventory;
    private SalesService service;
    private SalesOrder order;
    private StockReservation reservation;
    private InventoryBalance balance;

    @BeforeEach
    void setUp() {
        db = mock(Store.class);
        actor = mock(Actor.class);
        inventory = mock(InventoryService.class);

        service = new SalesServiceImpl(
                db, actor,
                mock(References.class),
                mock(AuditService.class),
                inventory,
                mock(IdempotencyService.class)
        );

        order = new SalesOrder()
                .warehouseId(2L)
                .status(SalesStatus.PREPARING);

        order.id(1L);

        var item = new SalesOrderItem()
                .productId(3L)
                .qty(new BigDecimal("10"));

        item.id(4L);

        reservation = new StockReservation()
                .qty(new BigDecimal("10"))
                .status(ReservationStatus.ACTIVE);

        reservation.id(5L);

        balance = new InventoryBalance();

        when(db.all(
                SalesOrderItem.class,
                "e.orderId=:id",
                Map.of("id", 1L)
        )).thenReturn(List.of(item));

        when(db.first(
                StockReservation.class,
                "e.salesOrderItemId=:id",
                Map.of("id", 4L)
        )).thenReturn(Optional.of(reservation));

        when(db.lock(StockReservation.class, 5L))
                .thenReturn(reservation);

        when(inventory.balance(2L, 3L))
                .thenReturn(balance);
    }

    @Test
    void dispatchConsumesReservation() {

        service.dispatch(order);

        assertEquals(
                ReservationStatus.CONSUMED,
                reservation.status()
        );

        assertNotNull(reservation.closedAt());
        assertEquals(SalesStatus.IN_TRANSIT, order.status());
    }

    @Test
    void dispatchDeductsPhysicalAndReservedQuantities() {

        service.dispatch(order);

        verify(inventory).change(
                balance,
                new BigDecimal("-10"),
                new BigDecimal("-10"),
                InventoryService.ZERO,
                "SALE_DISPATCH",
                "SALES_ORDER",
                1L,
                "dispatch:4"
        );
    }

    @Test
    void rejectsDispatchBeforePreparation() {

        order.status(SalesStatus.RESERVED);

        assertThrows(ApiException.class,
                () -> service.dispatch(order));

        verifyNoInteractions(inventory);
    }

    @Test
    void preventsRepeatedDispatch() {

        service.dispatch(order);

        assertThrows(ApiException.class,
                () -> service.dispatch(order));

        verify(inventory, times(1)).change(
                balance,
                new BigDecimal("-10"),
                new BigDecimal("-10"),
                InventoryService.ZERO,
                "SALE_DISPATCH",
                "SALES_ORDER",
                1L,
                "dispatch:4"
        );
    }

    @Test
    void rejectsDispatchOfReleasedReservation() {

        reservation.status(ReservationStatus.RELEASED);

        assertThrows(ApiException.class,
                () -> service.dispatch(order));

        verify(inventory, never()).change(
                any(), any(), any(), any(),
                any(), any(), any(), any()
        );
    }

    @Test
    void rejectsSalesAccessForUnauthorizedRole() {

        doThrow(ApiException.forbidden())
                .when(actor)
                .require(Role.ADMIN, Role.SO, Role.WO);

        var ex = assertThrows(ApiException.class,
                () -> service.visible(1L, false));

        assertEquals(403, ex.status());

        verifyNoInteractions(db);
    }
}
