package com.scwms.common.idempotency;

import java.util.Map;
import java.util.function.Supplier;

/** Contract for IdempotencyService; implemented by Spring-managed IdempotencyServiceImpl. */
public interface IdempotencyService {
    Map<String,Object> execute(String operation,String key,Object payload,int status,Supplier<Map<String,Object>> command);

    void purge();

}
