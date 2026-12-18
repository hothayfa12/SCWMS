package com.scwms.inventory;
import com.scwms.common.ApiException;
import org.junit.jupiter.api.Test;
import java.math.BigDecimal;
import static org.junit.jupiter.api.Assertions.*;
class StockRulesTest {
    private BigDecimal q(String s) {
        return new BigDecimal(s);
    }
    @Test void reserveThenDispatchPreservesAvailable() {
        var usable=q("100");
        var reserved=q("20").add(q("10"));
        assertEquals(q("70"),StockRules.available(usable,reserved));
        StockRules.check(usable,reserved,q("5"));
        usable=usable.subtract(q("10"));
        reserved=reserved.subtract(q("10"));
        assertEquals(q("70"),StockRules.available(usable,reserved));
        StockRules.check(usable,reserved,q("5"));
    }
    @Test void rejectsOverReservation() {
        assertThrows(ApiException.class,()->StockRules.check(q("100"),q("101"),q("0")));
    }
    @Test void rejectsNegativeBalances() {
        assertThrows(ApiException.class,()->StockRules.check(q("-1"),q("0"),q("0")));
        assertThrows(ApiException.class,()->StockRules.check(q("5"),q("-1"),q("0")));
        assertThrows(ApiException.class,()->StockRules.check(q("5"),q("0"),q("-1")));
    }
    @Test void damageIsNotAvailable() {
        StockRules.check(q("42"),q("0"),q("1"));
        assertEquals(q("42"),StockRules.available(q("42"),q("0")));
    }
}
