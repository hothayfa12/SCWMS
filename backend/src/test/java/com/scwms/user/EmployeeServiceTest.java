
package com.scwms.user;

import com.scwms.audit.AuditService;
import com.scwms.common.ApiException;
import com.scwms.common.domain.RecordStatus;
import com.scwms.common.domain.Role;
import com.scwms.common.persistence.Store;
import com.scwms.security.Actor;
import com.scwms.user.dto.EmployeeRequests.*;
import com.scwms.user.entity.Employee;
import com.scwms.warehouse.entity.Warehouse;
import com.scwms.warehouse.entity.EmployeeWarehouse;

import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.security.crypto.password.PasswordEncoder;

import java.util.List;
import java.util.Set;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.Mockito.*;
import static org.mockito.ArgumentMatchers.*;

class EmployeeServiceTest {

    private Store db;
    private Actor actor;
    private EmployeeService service;

    @BeforeEach
    void setUp() {
        db = mock(Store.class);
        actor = mock(Actor.class);

        var encoder = mock(PasswordEncoder.class);
        var audit = mock(AuditService.class);

        service = new EmployeeServiceImpl(
                db, actor, encoder, audit
        );

        when(actor.id()).thenReturn(99L);

        when(db.add(any(Employee.class)))
                .thenAnswer(invocation -> {
                    Employee e = invocation.getArgument(0);
                    e.id(1L);
                    return e;
                });
    }

    private Employee existing(
            Role role, RecordStatus status) {

        var e = new Employee()
                .role(role)
                .status(status)
                .version(1L);

        e.id(1L);

        when(db.lock(Employee.class, 1L))
                .thenReturn(e);

        return e;
    }

    @Test
    void rejectsActiveWarehouseOfficerWithoutWarehouse() {

        var request = new Create(
                "Test Officer",
                "officer@example.com",
                "WO",
                "ACTIVE",
                "TestPassword123!",
                List.of()
        );

        assertThrows(ApiException.class,
                () -> service.create(request));
    }

    @Test
    void rejectsActiveWarehouseOfficerWithNullWarehouses() {

        var request = new Create(
                "Test Officer",
                "officer@example.com",
                "WO",
                "ACTIVE",
                "TestPassword123!",
                null
        );

        assertThrows(ApiException.class,
                () -> service.create(request));
    }

    @Test
    void rejectsRemovingAllWarehousesFromActiveOfficer() {

        existing(Role.WO, RecordStatus.ACTIVE);

        assertThrows(ApiException.class,
                () -> service.assign(
                        1L, new Assign(List.of(), 1L)
                ));

        verify(db, never()).remove(any());
    }

    @Test
    void rejectsActivatingOfficerWithoutWarehouse() {

        existing(Role.WO, RecordStatus.INACTIVE);

        var request = new Update(
                null, null, null, "ACTIVE",
                List.of(), 1L
        );

        assertThrows(ApiException.class,
                () -> service.update(1L, request));
    }

    @Test
    void rejectsChangingRoleToWarehouseOfficerWithoutWarehouse() {

        existing(Role.PO, RecordStatus.ACTIVE);

        var request = new Update(
                null, null, "WO", null,
                List.of(), 1L
        );

        assertThrows(ApiException.class,
                () -> service.update(1L, request));
    }

    @Test
    void rejectsAssignmentToInactiveWarehouse() {

        existing(Role.WO, RecordStatus.ACTIVE);

        var warehouse = new Warehouse()
                .status(RecordStatus.INACTIVE);

        when(db.get(Warehouse.class, 2L))
                .thenReturn(warehouse);

        assertThrows(ApiException.class,
                () -> service.assign(
                        1L, new Assign(List.of("2"), 1L)
                ));

        verify(db, never()).remove(any());
    }

    @Test
    void rejectsAssignmentWithoutExpectedVersion() {

        existing(Role.WO, RecordStatus.ACTIVE);

        assertThrows(ApiException.class,
                () -> service.assign(
                        1L, new Assign(List.of("2"), null)
                ));
    }

    @Test
    void rejectsAssignmentWithStaleVersion() {

        existing(Role.WO, RecordStatus.ACTIVE);

        assertThrows(ApiException.class,
                () -> service.assign(
                        1L, new Assign(List.of("2"), 0L)
                ));
    }
}
