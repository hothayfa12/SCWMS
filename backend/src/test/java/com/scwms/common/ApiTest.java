package com.scwms.common;
import org.junit.jupiter.api.Test;
import java.math.BigDecimal;
import static org.junit.jupiter.api.Assertions.*;
class ApiTest {
    @Test void validatesExactScaleAndPositiveQuantities() {
        assertEquals(new BigDecimal("1.250"),Api.qty("1.25"));
        assertThrows(ApiException.class,()->Api.qty("0"));
        assertThrows(ApiException.class,()->Api.qty("1.0001"));
        assertThrows(ApiException.class,()->Api.money("-1"));
    }
    @Test void computesDecimalMoney() {
        assertEquals(new BigDecimal("24.6000"),Api.total(Api.qty("3"),Api.money("8.2")));
    }
    @Test void rejectsVersionConflict() {
        assertEquals(409,assertThrows(ApiException.class,()->Api.version(2L,1L)).status());
        Api.version(2L,2L);
    }
    @Test void normalizesEmailAndRejectsHeaderInjection() {
        assertEquals("abc@example.com",Api.email(" ABC@example.com "));
        assertThrows(ApiException.class,()->Api.email("abc@example.com,b@example.com"));
        assertThrows(ApiException.class,()->Api.email("abc@example.com\r\nBcc: x@y.com"));
    }
}
