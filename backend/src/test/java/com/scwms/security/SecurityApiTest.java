
package com.scwms.security;

import com.scwms.account.PreferencesController;
import com.scwms.account.PreferencesService;
import com.scwms.common.domain.*;
import com.scwms.common.persistence.Store;
import com.scwms.user.entity.Employee;

import org.junit.jupiter.api.*;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.webmvc.test.autoconfigure.WebMvcTest;
import org.springframework.context.annotation.Import;
import org.springframework.test.context.bean.override.mockito.MockitoBean;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.security.authentication.UsernamePasswordAuthenticationToken;
import org.springframework.security.core.authority.SimpleGrantedAuthority;
import org.springframework.http.MediaType;

import java.util.List;
import java.util.Map;

import static org.mockito.Mockito.*;
import static org.springframework.security.test.web.servlet.request.SecurityMockMvcRequestPostProcessors.*;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.*;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.*;
import org.springframework.security.config.annotation.web.configuration.EnableWebSecurity;

@WebMvcTest(
        controllers = PreferencesController.class,
        properties = "scwms.frontend-origin=http://localhost:8072"
)
@Import(SecurityConfig.class)
@EnableWebSecurity
class SecurityApiTest {

    @Autowired
    private MockMvc mvc;

    @MockitoBean
    private Store store;

    @MockitoBean
    private PreferencesService preferences;

    private Employee employee;

    @BeforeEach
    void setUp() {

        employee = new Employee()
                .role(Role.PO)
                .status(RecordStatus.ACTIVE)
                .mustChangePassword(false);

        employee.id(1L);

        when(store.get(Employee.class, 1L))
                .thenReturn(employee);

        when(preferences.get()).thenReturn(Map.of(
                "theme", "LIGHT",
                "pageSize", 20,
                "emailNotifications", false
        ));
    }

    private UsernamePasswordAuthenticationToken session() {

        var auth =
                UsernamePasswordAuthenticationToken.authenticated(
                        "1", null,
                        List.of(new SimpleGrantedAuthority("ROLE_PO"))
                );

        auth.setDetails(SecurityConfig.passwordEpoch(employee));

        return auth;
    }

    @Test
    void rejectsAnonymousRequest() throws Exception {

        mvc.perform(get("/api/v1/me/preferences"))
                .andExpect(status().isUnauthorized())
                .andExpect(jsonPath("$.code")
                        .value("INVALID_SESSION"));

        verifyNoInteractions(preferences);
    }

    @Test
    void acceptsAuthenticatedRequest() throws Exception {

        mvc.perform(get("/api/v1/me/preferences")
                        .with(authentication(session())))
                .andExpect(status().isOk());
    }

    @Test
    void rejectsMutationWithoutCsrf() throws Exception {

        mvc.perform(put("/api/v1/me/preferences")
                        .with(authentication(session()))
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{}"))
                .andExpect(status().isForbidden());

        verifyNoInteractions(preferences);
    }

    @Test
    void rejectsInvalidCsrf() throws Exception {

        mvc.perform(put("/api/v1/me/preferences")
                        .with(authentication(session()))
                        .with(csrf().useInvalidToken())
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{}"))
                .andExpect(status().isForbidden());

        verifyNoInteractions(preferences);
    }

    @Test
    void acceptsMutationWithValidCsrf() throws Exception {

        when(preferences.put(any())).thenReturn(Map.of(
                "theme", "DARK",
                "pageSize", 20,
                "emailNotifications", true
        ));

        mvc.perform(put("/api/v1/me/preferences")
                        .with(authentication(session()))
                        .with(csrf().asHeader())
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                        {
                          "theme": "DARK",
                          "pageSize": 20,
                          "emailNotifications": true
                        }
                        """))
                .andExpect(status().isOk());
    }

    @Test
    void rejectsInactiveEmployeeSession() throws Exception {

        employee.status(RecordStatus.INACTIVE);

        mvc.perform(get("/api/v1/me/preferences")
                        .with(authentication(session())))
                .andExpect(status().isUnauthorized());
    }

    @Test
    void rejectsSessionAfterRoleChange() throws Exception {

        var auth = session();

        employee.role(Role.WO);

        mvc.perform(get("/api/v1/me/preferences")
                        .with(authentication(auth)))
                .andExpect(status().isUnauthorized());
    }

    @Test
    void rejectsSessionAfterPasswordChange() throws Exception {

        var auth = session();

        employee.lastPasswordChangedAt(
                java.time.Instant.now()
        );

        mvc.perform(get("/api/v1/me/preferences")
                        .with(authentication(auth)))
                .andExpect(status().isUnauthorized());
    }

    @Test
    void blocksUserUntilPasswordChanged() throws Exception {

        employee.mustChangePassword(true);

        mvc.perform(get("/api/v1/me/preferences")
                        .servletPath("/api/v1/me/preferences")
                        .with(authentication(session())))
                .andExpect(status().isForbidden())
                .andExpect(jsonPath("$.code")
                        .value("PASSWORD_CHANGE_REQUIRED"));
    }

    @Test
    void rejectsSwaggerAccessForNonAdmin() throws Exception {

        mvc.perform(get("/v3/api-docs")
                        .with(authentication(session())))
                .andExpect(status().isForbidden());
    }

    @Test
    void acceptsConfiguredCorsOrigin() throws Exception {

        mvc.perform(options("/api/v1/me/preferences")
                        .header("Origin", "http://localhost:8072")
                        .header("Access-Control-Request-Method", "PUT"))
                .andExpect(status().isOk())
                .andExpect(header().string(
                        "Access-Control-Allow-Origin",
                        "http://localhost:8072"
                ));
    }

    @Test
    void rejectsUnknownCorsOrigin() throws Exception {

        mvc.perform(options("/api/v1/me/preferences")
                        .header("Origin", "https://unknown.example")
                        .header("Access-Control-Request-Method", "PUT"))
                .andExpect(status().isForbidden());
    }
}
