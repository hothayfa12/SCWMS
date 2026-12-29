
package com.scwms.common;

import com.scwms.audit.AuditService;
import com.scwms.catalog.CatalogService;
import com.scwms.catalog.CatalogServiceImpl;
import com.scwms.catalog.dto.CatalogRequests.ProductWrite;
import com.scwms.catalog.entity.Product;
import com.scwms.customer.CustomerService;
import com.scwms.customer.CustomerServiceImpl;
import com.scwms.customer.entity.Customer;
import com.scwms.supplier.SupplierService;
import com.scwms.supplier.SupplierServiceImpl;
import com.scwms.supplier.dto.SupplierRequests;
import com.scwms.supplier.entity.Supplier;
import com.scwms.warehouse.WarehouseService;
import com.scwms.warehouse.WarehouseServiceImpl;
import com.scwms.warehouse.entity.Warehouse;
import com.scwms.common.persistence.Store;
import com.scwms.security.Actor;

import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.Mockito.*;

class ExpectedVersionTest {

    private Store db;
    private CatalogService catalog;
    private SupplierService suppliers;
    private CustomerService customers;
    private WarehouseService warehouses;

    @BeforeEach
    void setUp() {

        db = mock(Store.class);

        var actor = mock(Actor.class);
        var refs = mock(References.class);
        var audit = mock(AuditService.class);

        catalog = new CatalogServiceImpl(
                db, actor, refs, audit
        );

        suppliers = new SupplierServiceImpl(
                db, actor, refs, audit
        );

        customers = new CustomerServiceImpl(
                db, actor, audit
        );

        warehouses = new WarehouseServiceImpl(
                db, actor, audit
        );

        when(db.lock(Product.class, 1L))
                .thenReturn(new Product().version(5L));

        when(db.lock(Supplier.class, 1L))
                .thenReturn(new Supplier().version(5L));

        when(db.lock(Customer.class, 1L))
                .thenReturn(new Customer().version(5L));

        when(db.lock(Warehouse.class, 1L))
                .thenReturn(new Warehouse().version(5L));
    }

    private ProductWrite product(Long version) {
        return new ProductWrite(
                null, null, null, null,
                null, null, null, null,
                null, version
        );
    }

    private SupplierRequests.Write supplier(Long version) {
        return mock(
                SupplierRequests.Write.class,
                invocation -> {
                    if (invocation.getMethod().getName()
                            .equals("expectedVersion")) {
                        return version;
                    }
                    return null;
                }
        );
    }

    private CustomerService.Write customer(Long version) {
        return new CustomerService.Write(
                null, null, null, null,
                null, null, null, version
        );
    }

    private WarehouseService.Write warehouse(Long version) {
        return new WarehouseService.Write(
                null, null, null, null, version
        );
    }

    @Test
    void productRequiresExpectedVersion() {
        assertThrows(ApiException.class,
                () -> catalog.save(1L, product(null)));
        verify(db, never()).flush();
    }

    @Test
    void productRejectsStaleVersion() {
        assertThrows(ApiException.class,
                () -> catalog.save(1L, product(4L)));
        verify(db, never()).flush();
    }

    @Test
    void supplierRequiresExpectedVersion() {
        assertThrows(ApiException.class,
                () -> suppliers.save(1L, supplier(null)));
        verify(db, never()).flush();
    }

    @Test
    void supplierRejectsStaleVersion() {
        assertThrows(ApiException.class,
                () -> suppliers.save(1L, supplier(4L)));
        verify(db, never()).flush();
    }

    @Test
    void customerRequiresExpectedVersion() {
        assertThrows(ApiException.class,
                () -> customers.save(1L, customer(null)));
        verify(db, never()).flush();
    }

    @Test
    void customerRejectsStaleVersion() {
        assertThrows(ApiException.class,
                () -> customers.save(1L, customer(4L)));
        verify(db, never()).flush();
    }

    @Test
    void warehouseRequiresExpectedVersion() {
        assertThrows(ApiException.class,
                () -> warehouses.save(1L, warehouse(null)));
        verify(db, never()).flush();
    }

    @Test
    void warehouseRejectsStaleVersion() {
        assertThrows(ApiException.class,
                () -> warehouses.save(1L, warehouse(4L)));
        verify(db, never()).flush();
    }
}
