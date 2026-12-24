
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

    public record Write(
            String theme,
            Integer pageSize,
            Boolean emailNotifications
    ) {}

    private final MongoTemplate mongo;
    private final Actor actor;

    public PreferencesService(MongoTemplate mongo, Actor actor) {
        this.mongo = mongo;
        this.actor = actor;
    }

    public Map<String, Object> get() {
        var q = Query.query(
                Criteria.where("employeeId").is(actor.id())
        );

        var d = mongo.findOne(
                q, Document.class, "user_preferences"
        );

        if (d == null) {
            return m(
                    "theme", "LIGHT",
                    "pageSize", 20,
                    "emailNotifications", false
            );
        }

        Object settings = d.get("emailNotifications");
        boolean enabled = false;

        if (settings instanceof Document flags) {
            enabled =
                    Boolean.TRUE.equals(flags.get("purchaseApprovals"))
                            || Boolean.TRUE.equals(flags.get("lowStock"))
                            || Boolean.TRUE.equals(flags.get("deliveryDelays"));
        } else if (settings instanceof Boolean legacy) {
            enabled = legacy;
        }

        return m(
                "theme", d.get("theme"),
                "pageSize", d.get("pageSize"),
                "emailNotifications", enabled
        );
    }

    public Map<String, Object> put(Write r) {
        if (r.theme() == null
                || !Set.of("LIGHT", "DARK", "SYSTEM").contains(r.theme())
                || r.pageSize() == null
                || !Set.of(10, 20, 25, 50, 100).contains(r.pageSize())) {
            throw ApiException.bad("Invalid preferences");
        }

        var update = new Update()
                .set("theme", r.theme())
                .set("pageSize", r.pageSize())
                .set("updatedAt", Instant.now());

        if (r.emailNotifications() != null) {
            boolean enabled = r.emailNotifications();

            update.set("emailNotifications",
                    notificationSettings(enabled));
        } else {
            update.setOnInsert("emailNotifications",
                    notificationSettings(false));
        }

        mongo.upsert(
                Query.query(
                        Criteria.where("employeeId").is(actor.id())
                ),
                update,
                "user_preferences"
        );

        return get();
    }

    private Document notificationSettings(boolean enabled) {
        return new Document("purchaseApprovals", enabled)
                .append("lowStock", enabled)
                .append("deliveryDelays", enabled);
    }
}
