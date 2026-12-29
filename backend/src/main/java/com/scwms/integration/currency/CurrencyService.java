package com.scwms.integration.currency;

import java.util.Map;

/** Contract for CurrencyService; implemented by Spring-managed CurrencyServiceImpl. */
public interface CurrencyService {
    Map<String,Object> rate(String base,String quote);

}
