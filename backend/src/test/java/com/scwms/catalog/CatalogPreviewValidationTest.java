package com.scwms.catalog;

import com.scwms.audit.AuditService;
import com.scwms.catalog.dto.CatalogRequests.ProductWrite;
import com.scwms.catalog.entity.Category;
import com.scwms.catalog.entity.Product;
import com.scwms.catalog.entity.Unit;
import com.scwms.common.ApiException;
import com.scwms.common.References;
import com.scwms.common.domain.Role;
import com.scwms.common.persistence.Store;
import com.scwms.security.Actor;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;

import java.util.Map;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.Mockito.*;

class CatalogPreviewValidationTest {
    private Store db;
    private Actor actor;
    private AuditService audit;
    private CatalogService catalog;

    @BeforeEach
    void setUp() {
        db = mock(Store.class);
        actor = mock(Actor.class);
        audit = mock(AuditService.class);
        catalog = new CatalogServiceImpl(db, actor, mock(References.class), audit);
        Category category = new Category();
        category.id(1L);
        Unit unit = new Unit();
        unit.id(2L);
        when(db.get(Category.class, 1L)).thenReturn(category);
        when(db.get(Unit.class, 2L)).thenReturn(unit);
    }

    private ProductWrite product(String sku, String price, String currency) {
        return new ProductWrite(sku, "Item", "1", "2", price, "ACTIVE", null, null, currency, null);
    }

    private void noWrites() {
        verify(db, never()).add(any());
        verify(db, never()).flush();
        verify(db, never()).remove(any());
        verifyNoInteractions(audit);
    }

    @Test
    void validatesNewProductWithoutPersistenceOrAudit() {
        assertDoesNotThrow(() -> catalog.validateNewProduct(product(" T-1 ", "5.50", null)));
        verify(actor).require(Role.PO);
        verify(db).count(Product.class, "e.sku=:sku", Map.of("sku", "T-1"));
        noWrites();
    }

    @Test
    void rejectsExistingSkuWithoutPersistence() {
        when(db.count(Product.class, "e.sku=:sku", Map.of("sku", "T-1"))).thenReturn(1L);
        var ex = assertThrows(ApiException.class, () -> catalog.validateNewProduct(product("T-1", "5", "USD")));
        assertEquals("DUPLICATE_SKU", ex.code());
        assertEquals(409, ex.status());
        noWrites();
    }

    @Test
    void sharesPriceCurrencyAndReferenceValidationWithSave() {
        var invalidPrice = product("T-1", "abc", "USD");
        var invalidCurrency = product("T-1", "5", "EUR");
        var missingCategory = new ProductWrite("T-1", "Item", "99", "2", "5", "ACTIVE", null, null, null, null);
        when(db.get(Category.class, 99L)).thenThrow(ApiException.missing());
        for (ProductWrite request : new ProductWrite[]{invalidPrice, invalidCurrency, missingCategory}) {
            var previewError = assertThrows(ApiException.class, () -> catalog.validateNewProduct(request));
            var saveError = assertThrows(ApiException.class, () -> catalog.save(null, request));
            assertEquals(saveError.code(), previewError.code());
            assertEquals(saveError.getMessage(), previewError.getMessage());
        }
        noWrites();
    }

    @Test
    void checksAuthorizationBeforeReadingProductData() {
        doThrow(ApiException.forbidden()).when(actor).require(Role.PO);
        assertEquals(403, assertThrows(ApiException.class, () -> catalog.validateNewProduct(product("T-1", "5", null))).status());
        verifyNoInteractions(db, audit);
    }
}
