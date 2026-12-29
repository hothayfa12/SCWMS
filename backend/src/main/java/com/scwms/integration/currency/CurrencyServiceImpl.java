package com.scwms.integration.currency;

import org.springframework.stereotype.Service;
import org.springframework.web.client.RestClient;
import org.springframework.beans.factory.annotation.Value;
import com.scwms.common.ApiException;
import java.util.*;
import java.math.BigDecimal;
import java.time.*;
import static com.scwms.common.Api.*;
@Service("currencyService")
public class CurrencyServiceImpl implements CurrencyService {
    private final RestClient http;
    private final String url;
    public CurrencyServiceImpl(RestClient http,@Value("${scwms.fx.url}") String url) {
        this.http=http;
        this.url=url;
    }
    @Override public Map<String,Object> rate(String base,String quote) {
        base=currency(base);
        quote=currency(quote);
        if(base.equals(quote))return m("base",base,"quote",quote,"rate","1","date",LocalDate.now(ZoneOffset.UTC),"source","IDENTITY");
        try {
            var r=http.get().uri(url+"/{base}/{quote}",base,quote).retrieve().body(Map.class);
            if(r==null)throw new IllegalStateException();
            var value=new BigDecimal(r.get("rate").toString());
            if(value.signum()<=0)throw new IllegalStateException();
            return m("base",base,"quote",quote,"rate",value.toPlainString(),"date",r.get("date"),"source","Frankfurter");
        }
        catch(Exception e) {
            throw new ApiException(503,"EXCHANGE_RATE_UNAVAILABLE","Exchange rate provider unavailable");
        }
    }
}
