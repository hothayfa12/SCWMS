
package com.scwms.common.idempotency;

import com.scwms.common.ApiException;
import com.scwms.security.Actor;

import org.junit.jupiter.api.*;
import org.springframework.jdbc.core.JdbcTemplate;
import tools.jackson.databind.ObjectMapper;

import java.util.Map;
import java.util.HashMap;
import java.util.HexFormat;
import java.util.function.Supplier;
import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.Mockito.*;

class IdempotencyServiceTest {

    private JdbcTemplate jdbc;
    private Actor actor;
    private ObjectMapper json;
    private IdempotencyService service;

    private final Map<String, Object> payload =
            Map.of("quantity", 10);

    @BeforeEach
    void setUp() {

        jdbc = mock(JdbcTemplate.class);
        actor = mock(Actor.class);
        json = new ObjectMapper();

        service = new IdempotencyServiceImpl(jdbc, json, actor);

        when(actor.id()).thenReturn(1L);
    }

    private String hash() throws Exception {

        return HexFormat.of().formatHex(
                MessageDigest.getInstance("SHA-256")
                        .digest(json.writeValueAsString(payload)
                                .getBytes(StandardCharsets.UTF_8))
        );
    }

    private void existing(String hash, String result) {

        var row = new HashMap<String, Object>();

        row.put("request_hash", hash);
        row.put("result_body", result);

        when(jdbc.queryForMap(
                anyString(),
                eq(1L),
                eq("sales:create"),
                eq("key-1")
        )).thenReturn(row);
    }

    @Test
    void rejectsMissingKey() {

        var ex = assertThrows(ApiException.class,
                () -> service.execute(
                        "sales:create", null, payload,
                        201, () -> Map.of()
                ));

        assertEquals(400, ex.status());

        verifyNoInteractions(jdbc);
    }

    @Test
    void rejectsInvalidKey() {

        assertThrows(ApiException.class,
                () -> service.execute(
                        "sales:create", "invalid key!",
                        payload, 201, () -> Map.of()
                ));

        verifyNoInteractions(jdbc);
    }

    @Test
    void rejectsOversizedKey() {

        assertThrows(ApiException.class,
                () -> service.execute(
                        "sales:create", "a".repeat(129),
                        payload, 201, () -> Map.of()
                ));

        verifyNoInteractions(jdbc);
    }

    @Test
    void executesNewCommand() throws Exception {

        existing(hash(), null);

        var result = service.execute(
                "sales:create", "key-1", payload,
                201, () -> Map.of("id", "10")
        );

        assertEquals("10", result.get("id"));
    }

    @Test
    void returnsStoredResultWithoutRepeatingCommand()
            throws Exception {

        existing(hash(), "{\"id\":\"10\"}");

        @SuppressWarnings("unchecked")
        Supplier<Map<String, Object>> command =
                mock(Supplier.class);

        var result = service.execute(
                "sales:create", "key-1",
                payload, 201, command
        );

        assertEquals("10", result.get("id"));

        verifyNoInteractions(command);
    }

    @Test
    void rejectsSameKeyWithDifferentPayload() {

        existing("different-hash", null);

        var ex = assertThrows(ApiException.class,
                () -> service.execute(
                        "sales:create", "key-1",
                        payload, 201, () -> Map.of()
                ));

        assertEquals(409, ex.status());
        assertEquals("IDEMPOTENCY_CONFLICT", ex.code());
    }
}
