
package com.scwms.security;

import com.scwms.common.ApiException;
import com.scwms.common.domain.*;
import com.scwms.common.persistence.Store;
import com.scwms.user.entity.Employee;
import com.scwms.warehouse.entity.EmployeeWarehouse;

import org.junit.jupiter.api.*;
import org.springframework.security.authentication.UsernamePasswordAuthenticationToken;
import org.springframework.security.core.context.SecurityContextHolder;

import java.util.List;
import java.util.Map;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.Mockito.*;

class ActorTest {

    private Store db;
    private Actor actor;

    @BeforeEach
    void setUp() {
        db = mock(Store.class);
        actor = new ActorImpl(db);
        SecurityContextHolder.clearContext();
    }

    @AfterEach
    void cleanUp() {
        SecurityContextHolder.clearContext();
    }

    private void login(Role role, RecordStatus status) {

        var employee = new Employee()
                .role(role)
                .status(status);

        employee.id(1L);

        when(db.get(Employee.class, 1L))
                .thenReturn(employee);

        SecurityContextHolder.getContext()
                .setAuthentication(
                        new UsernamePasswordAuthenticationToken(
                                "1", null, List.of()
                        )
                );
    }

    @Test
    void rejectsUnauthenticatedUser() {
        var ex = assertThrows(ApiException.class,
                () -> actor.employee());

        assertEquals(401, ex.status());
    }

    @Test
    void rejectsInactiveEmployee() {
        login(Role.WO, RecordStatus.INACTIVE);

        var ex = assertThrows(ApiException.class,
                () -> actor.employee());

        assertEquals(401, ex.status());
    }

    @Test
    void adminHasUnrestrictedWarehouseScope() {
        login(Role.ADMIN, RecordStatus.ACTIVE);

        assertNull(actor.scope());
        assertDoesNotThrow(() -> actor.warehouse(99L));
    }

    @Test
    void allowsMatchingRole() {
        login(Role.PO, RecordStatus.ACTIVE);

        assertDoesNotThrow(() -> actor.require(Role.PO));
    }

    @Test
    void rejectsUnauthorizedRole() {
        login(Role.SO, RecordStatus.ACTIVE);

        var ex = assertThrows(ApiException.class,
                () -> actor.require(Role.ADMIN));

        assertEquals(403, ex.status());
    }

    @Test
    void allowsAssignedWarehouse() {
        login(Role.WO, RecordStatus.ACTIVE);

        when(db.all(
                EmployeeWarehouse.class,
                "e.employeeId = :id",
                Map.of("id", 1L)
        )).thenReturn(List.of(
                new EmployeeWarehouse()
                        .employeeId(1L)
                        .warehouseId(2L)
        ));

        assertDoesNotThrow(() -> actor.warehouse(2L));
    }

    @Test
    void rejectsUnassignedWarehouse() {
        login(Role.WO, RecordStatus.ACTIVE);

        when(db.all(
                EmployeeWarehouse.class,
                "e.employeeId = :id",
                Map.of("id", 1L)
        )).thenReturn(List.of());

        var ex = assertThrows(ApiException.class,
                () -> actor.warehouse(2L));

        assertEquals(404, ex.status());
    }

    @Test
    void adminCanApprovePurchases() {
        assertTrue(actor.permissions(Role.ADMIN)
                .contains("PURCHASE_APPROVE"));
    }

    @Test
    void procurementOfficerCannotApprovePurchases() {
        assertFalse(actor.permissions(Role.PO)
                .contains("PURCHASE_APPROVE"));
    }

    @Test
    void warehouseOfficerCanManageShipments() {
        assertTrue(actor.permissions(Role.WO)
                .contains("SHIPMENT_MANAGE"));
    }

    @Test
    void salesOfficerCannotManageShipments() {
        assertFalse(actor.permissions(Role.SO)
                .contains("SHIPMENT_MANAGE"));
    }

    @Test
    void salesOfficerCanManageSales() {
        assertTrue(actor.permissions(Role.SO)
                .contains("SALE_MANAGE"));
    }
}
