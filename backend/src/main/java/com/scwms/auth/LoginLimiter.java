package com.scwms.auth;
import com.scwms.common.ApiException;
import org.springframework.stereotype.Component;
import java.time.Instant;
import java.util.HashMap;
import java.util.Map;
@Component
public final class LoginLimiter {
    private record Bucket(long until,int count){}
    private final Map<String,Bucket> buckets=new HashMap<>();
    public synchronized void check(String ip){
        long now=Instant.now().getEpochSecond();
        if(buckets.size()>=10000)buckets.entrySet().removeIf(e->e.getValue().until()<=now);
        var b=buckets.get(ip);
        if(b==null||b.until()<=now){if(buckets.size()>=10000&&!buckets.containsKey(ip))throw limited();b=new Bucket(now+60,0);}
        if(b.count()>=10)throw limited();
        buckets.put(ip,new Bucket(b.until(),b.count()+1));
    }
    private ApiException limited(){return new ApiException(429,"TOO_MANY_ATTEMPTS","Too many login attempts. Try again later.");}
}
