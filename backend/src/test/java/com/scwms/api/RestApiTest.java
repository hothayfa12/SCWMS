
package com.scwms.api;

import com.scwms.account.PreferencesController;
import com.scwms.account.PreferencesService;
import com.scwms.catalog.CatalogController;
import com.scwms.catalog.CatalogService;
import com.scwms.catalog.dto.CatalogRequests.ProductWrite;
import com.scwms.common.Api;
import com.scwms.common.ApiException;
import com.scwms.common.exception.GlobalErrors;
import com.scwms.user.EmployeeController;
import com.scwms.user.EmployeeService;
import com.scwms.warehouse.WarehouseController;
import com.scwms.warehouse.WarehouseService;

import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.http.MediaType;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.setup.MockMvcBuilders;

import java.util.Map;

import static org.mockito.Mockito.*;
import static org.mockito.ArgumentMatchers.*;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.*;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.*;

class RestApiTest {

    private MockMvc mvc;
    private PreferencesService preferences;
    private CatalogService catalog;
    private EmployeeService employees;
    private WarehouseService warehouses;

    @BeforeEach
    void setUp() {

        preferences = mock(PreferencesService.class);
        catalog = mock(CatalogService.class);
        employees = mock(EmployeeService.class);
        warehouses = mock(WarehouseService.class);

        mvc = MockMvcBuilders.standaloneSetup(
                        new PreferencesController(preferences),
                        new CatalogController(catalog),
                        new EmployeeController(employees),
                        new WarehouseController(warehouses)
                )
                .setControllerAdvice(new GlobalErrors())
                .build();
    }

    @Test
    void returnsUserPreferences() throws Exception {

        when(preferences.get()).thenReturn(Map.of(
                "theme", "LIGHT",
                "pageSize", 20,
                "emailNotifications", false
        ));

        mvc.perform(get("/api/v1/me/preferences"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.theme").value("LIGHT"))
                .andExpect(jsonPath("$.pageSize").value(20))
                .andExpect(jsonPath("$.emailNotifications")
                        .value(false));
    }

    @Test
    void acceptsEnabledEmailNotifications() throws Exception {

        var request = new PreferencesService.Write(
                "DARK", 50, true
        );

        when(preferences.put(request)).thenReturn(Map.of(
                "theme", "DARK",
                "pageSize", 50,
                "emailNotifications", true
        ));

        mvc.perform(put("/api/v1/me/preferences")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                        {
                          "theme": "DARK",
                          "pageSize": 50,
                          "emailNotifications": true
                        }
                        """))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.emailNotifications")
                        .value(true));

        verify(preferences).put(request);
    }

    @Test
    void rejectsInvalidPreferences() throws Exception {

        when(preferences.put(any()))
                .thenThrow(ApiException.bad("Invalid preferences"));

        mvc.perform(put("/api/v1/me/preferences")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                        {
                          "theme": "INVALID",
                          "pageSize": 20,
                          "emailNotifications": true
                        }
                        """))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.code")
                        .value("VALIDATION_ERROR"))
                .andExpect(jsonPath("$.traceId").exists());
    }

    @Test
    void rejectsMalformedJson() throws Exception {

        mvc.perform(put("/api/v1/me/preferences")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{invalid"))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.code")
                        .value("VALIDATION_ERROR"));

        verifyNoInteractions(preferences);
    }

    @Test
    void rejectsMissingExpectedVersion() throws Exception {

        when(catalog.save(eq(1L), any(ProductWrite.class)))
                .thenAnswer(invocation -> {

                    ProductWrite request =
                            invocation.getArgument(1);

                    Api.version(5L, request.expectedVersion());

                    return Map.of("id", "1");
                });

        mvc.perform(patch("/api/v1/products/1")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{}"))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.code")
                        .value("VALIDATION_ERROR"));
    }

    @Test
    void rejectsStaleExpectedVersion() throws Exception {

        when(catalog.save(eq(1L), any(ProductWrite.class)))
                .thenAnswer(invocation -> {

                    ProductWrite request =
                            invocation.getArgument(1);

                    Api.version(5L, request.expectedVersion());

                    return Map.of("id", "1");
                });

        mvc.perform(patch("/api/v1/products/1")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                        {"expectedVersion": 4}
                        """))
                .andExpect(status().isConflict())
                .andExpect(jsonPath("$.code")
                        .value("VERSION_CONFLICT"));
    }

    @Test
    void acceptsCorrectExpectedVersion() throws Exception {

        when(catalog.save(eq(1L), any(ProductWrite.class)))
                .thenAnswer(invocation -> {

                    ProductWrite request =
                            invocation.getArgument(1);

                    Api.version(5L, request.expectedVersion());

                    return Map.of(
                            "id", "1",
                            "version", 6
                    );
                });

        mvc.perform(patch("/api/v1/products/1")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                        {"expectedVersion": 5}
                        """))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.version").value(6));
    }

    @Test
    void mapsUnauthorizedErrorTo401() throws Exception {

        when(preferences.get())
                .thenThrow(new ApiException(
                        401, "UNAUTHENTICATED",
                        "Authentication required"
                ));

        mvc.perform(get("/api/v1/me/preferences"))
                .andExpect(status().isUnauthorized());
    }

    @Test
    void mapsForbiddenErrorTo403() throws Exception {

        when(employees.list(anyMap()))
                .thenThrow(ApiException.forbidden());

        mvc.perform(get("/api/v1/employees"))
                .andExpect(status().isForbidden());
    }

    @Test
    void mapsMissingWarehouseTo404() throws Exception {

        when(warehouses.get(99L))
                .thenThrow(ApiException.missing());

        mvc.perform(get("/api/v1/warehouses/99"))
                .andExpect(status().isNotFound());
    }

    @Test
    void returnsCreatedStatusForNewProduct() throws Exception {

        when(catalog.save(isNull(), any(ProductWrite.class)))
                .thenReturn(Map.of("id", "10"));

        mvc.perform(post("/api/v1/products")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{}"))
                .andExpect(status().isCreated())
                .andExpect(jsonPath("$.id").value("10"));
    }

    @Test
    void returnsNoContentForProductDeletion() throws Exception {

        mvc.perform(delete("/api/v1/products/10"))
                .andExpect(status().isNoContent());

        verify(catalog).delete(10L);
    }
}
