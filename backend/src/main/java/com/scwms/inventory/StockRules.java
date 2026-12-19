package com.scwms.inventory;

import java.math.BigDecimal;
import com.scwms.common.ApiException;
public final class StockRules {
    private StockRules() {
    }
    public static void check(BigDecimal usable,BigDecimal reserved,BigDecimal damaged) {
        if(usable.signum()<0||reserved.signum()<0||damaged.signum()<0||reserved.compareTo(usable)>0)throw ApiException.conflict("INSUFFICIENT_STOCK","Invalid stock balance or insufficient available stock");
    }
    public static BigDecimal available(BigDecimal usable,BigDecimal reserved) {
        return usable.subtract(reserved);
    }
}
