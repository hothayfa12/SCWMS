package com.scwms.catalog;

import org.bson.Document;
import org.springframework.data.mongodb.core.MongoTemplate;
import org.springframework.stereotype.Repository;

import java.time.Instant;
import java.util.Date;
import java.util.List;
import java.util.Map;

/** Adapter for the existing product_import_jobs collection and its JSON schema. */
@Repository
public class MongoImportJobHistory implements ImportJobHistory {
    private final MongoTemplate mongo;

    public MongoImportJobHistory(MongoTemplate mongo) {
        this.mongo = mongo;
    }

    @Override
    public void record(String fileName, Long uploadedBy, String status, int rows, int created,
                       int failed, List<Map<String, Object>> errors, Instant startedAt, Instant finishedAt) {
        // The schema accepts row/message (and optional sku/field), not the API error code.
        var details = errors.stream()
                .limit(1000)
                .map(error -> new Document("row", ((Number) error.get("row")).intValue())
                        .append("message", error.get("message")))
                .toList();
        var job = new Document("fileName", fileName)
                .append("uploadedBy", uploadedBy)
                .append("mode", "CREATE_ONLY")
                .append("status", status)
                .append("totals", new Document("rows", rows).append("created", created)
                        .append("updated", 0).append("failed", failed))
                .append("errors", details)
                .append("startedAt", Date.from(startedAt))
                .append("finishedAt", Date.from(finishedAt));
        mongo.insert(job, "product_import_jobs");
    }
}
