package com.scwms.common.idempotency;

import com.scwms.common.ApiException;
import com.scwms.security.Actor;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Service;
import tools.jackson.databind.ObjectMapper;
import tools.jackson.core.type.TypeReference;
import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.util.*;
import java.util.function.Supplier;
@Service("idempotencyService")
public class IdempotencyServiceImpl implements IdempotencyService {
    private final JdbcTemplate jdbc;
    private final ObjectMapper json;
    private final Actor actor;
    public IdempotencyServiceImpl(JdbcTemplate jdbc,ObjectMapper json,Actor actor) {
        this.jdbc=jdbc;
        this.json=json;
        this.actor=actor;
    }
    // Called inside the same MySQL transaction as the domain mutation; unique key serializes concurrent retries.
    @Override public Map<String,Object> execute(String operation,String key,Object payload,int status,Supplier<Map<String,Object>> command) {
        if(key==null||!key.matches("[A-Za-z0-9._:-]{1,128}"))throw ApiException.bad("Idempotency-Key required");
        Long who=actor.id();
        String hash;
        try {
            hash=HexFormat.of().formatHex(MessageDigest.getInstance("SHA-256").digest(json.writeValueAsString(payload).getBytes(StandardCharsets.UTF_8)));
        }
        catch(Exception e) {
            throw new IllegalStateException(e);
        }
        jdbc.update("insert into idempotency_records(actor_id,operation,request_key,request_hash,created_at) values(?,?,?,?,UTC_TIMESTAMP(6)) on duplicate key update id=id",who,operation,key,hash);
        var row=jdbc.queryForMap("select request_hash,result_body from idempotency_records where actor_id=? and operation=? and request_key=? for update",who,operation,key);
        if(!hash.equals(row.get("request_hash")))throw ApiException.conflict("IDEMPOTENCY_CONFLICT","Key was used for another payload");
        if(row.get("result_body")!=null)return json.readValue(row.get("result_body").toString(),new TypeReference<Map<String,Object>>() {
        }
        );
        var result=command.get();
        jdbc.update("update idempotency_records set result_body=?,result_status=? where actor_id=? and operation=? and request_key=?",json.writeValueAsString(result),status,who,operation,key);
        return result;
    }
    @Override @org.springframework.scheduling.annotation.Scheduled(cron="0 0 * * * *") public void purge() {
        jdbc.update("delete from idempotency_records where created_at < UTC_TIMESTAMP(6) - INTERVAL 24 HOUR");
    }
}
