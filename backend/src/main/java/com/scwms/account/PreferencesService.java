package com.scwms.account;

import com.scwms.security.Actor;
import com.scwms.common.ApiException;
import org.springframework.data.mongodb.core.MongoTemplate;
import org.springframework.data.mongodb.core.query.*;
import org.springframework.stereotype.Service;
import org.bson.Document;

import java.time.Instant;
import java.util.*;
import static com.scwms.common.Api.*;
@Service
public class PreferencesService {
    public record Write(String theme,Integer pageSize,Boolean emailNotifications) {
    }
    private final MongoTemplate mongo;
    private final Actor actor;
    public PreferencesService(MongoTemplate mongo,Actor actor) {
        this.mongo=mongo;
        this.actor=actor;
    }
    public Map<String,Object> get() {
        var q= Query.query(Criteria.where("employeeId").is(actor.id()));
        var d=mongo.findOne(q,Document.class,"user_preferences");
        if(d==null)return m("theme","LIGHT","pageSize",20,"emailNotifications",false);
        return m("theme",d.get("theme"),"pageSize",d.get("pageSize"),"emailNotifications",false);
    }
    public Map<String,Object> put(Write r) {
        if(r.theme()==null||!Set.of("LIGHT","DARK","SYSTEM").contains(r.theme())||r.pageSize()==null||!Set.of(10,20,25,50,100).contains(r.pageSize()))throw ApiException.bad("Invalid preferences");
        if(Boolean.TRUE.equals(r.emailNotifications()))throw ApiException.bad("Employee email notifications are not enabled");
        mongo.upsert(Query.query(Criteria.where("employeeId").is(actor.id())),new Update().set("theme",r.theme()).set("pageSize",r.pageSize()).setOnInsert("emailNotifications",new Document("purchaseApprovals",false).append("lowStock",false).append("deliveryDelays",false)).set("updatedAt",Instant.now()),"user_preferences");
        return get();
    }
}
