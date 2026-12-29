package com.scwms.catalog;

import java.time.Instant;
import java.util.List;
import java.util.Map;

/** Persistence port for an import summary; never stores the uploaded file. */
public interface ImportJobHistory {
    void record(String fileName, Long uploadedBy, String status, int rows, int created,
                int failed, List<Map<String, Object>> errors, Instant startedAt, Instant finishedAt);
}
