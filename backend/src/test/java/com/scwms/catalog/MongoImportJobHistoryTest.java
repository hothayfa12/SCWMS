package com.scwms.catalog;

import org.bson.Document;
import org.junit.jupiter.api.Test;
import org.mockito.ArgumentCaptor;
import org.springframework.data.mongodb.core.MongoTemplate;

import java.time.Instant;
import java.util.Date;
import java.util.List;
import java.util.Map;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.Mockito.*;

class MongoImportJobHistoryTest {
    @Test
    void writesExistingMongoSchemaWithIntCountsAndBsonDates() {
        MongoTemplate mongo = mock(MongoTemplate.class);
        ImportJobHistory history = new MongoImportJobHistory(mongo);
        var start = Instant.parse("2026-12-28T12:00:00Z");
        var end = start.plusSeconds(1);
        history.record("products.csv", 2L, "COMPLETED_WITH_ERRORS", 2, 1, 1,
                List.of(Map.of("row", 3L, "code", "VALIDATION_ERROR", "message", "Invalid price")), start, end);
        var captured = ArgumentCaptor.forClass(Document.class);
        verify(mongo).insert(captured.capture(), eq("product_import_jobs"));
        Document job = captured.getValue();
        assertEquals("products.csv", job.getString("fileName"));
        assertEquals(2L, job.getLong("uploadedBy"));
        assertEquals("CREATE_ONLY", job.getString("mode"));
        assertEquals("COMPLETED_WITH_ERRORS", job.getString("status"));
        assertEquals(new Document("rows", 2).append("created", 1).append("updated", 0).append("failed", 1), job.get("totals"));
        assertEquals(List.of(new Document("row", 3).append("message", "Invalid price")), job.getList("errors", Document.class));
        assertEquals(Date.from(start), job.getDate("startedAt"));
        assertEquals(Date.from(end), job.getDate("finishedAt"));
    }
}
