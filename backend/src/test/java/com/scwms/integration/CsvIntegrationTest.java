package com.scwms.integration;

import com.scwms.catalog.CatalogService;
import com.scwms.catalog.CsvImportService;
import com.scwms.report.CsvExport;
import com.scwms.report.ReportService;
import org.bson.Document;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.condition.EnabledIfSystemProperty;
import org.springframework.aop.support.AopUtils;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.data.mongodb.core.MongoTemplate;
import org.springframework.data.mongodb.core.query.Criteria;
import org.springframework.data.mongodb.core.query.Query;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.mock.web.MockMultipartFile;
import org.springframework.security.authentication.UsernamePasswordAuthenticationToken;
import org.springframework.security.core.authority.SimpleGrantedAuthority;
import org.springframework.security.core.context.SecurityContextHolder;
import org.springframework.test.context.ActiveProfiles;

import java.nio.charset.StandardCharsets;
import java.util.List;
import java.util.Map;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.*;

/** Opt-in only: requires the isolated local scwms-test MySQL/MongoDB databases and demo data. */
@SpringBootTest(properties = {
        "spring.datasource.url=jdbc:mysql://127.0.0.1:3306/scwms?serverTimezone=UTC",
        "spring.datasource.username=scwms_test",
        "spring.datasource.password=ScwmsTestPass2026",
        "spring.mongodb.uri=mongodb://scwms_test:ScwmsMongoTest2026@127.0.0.1:27017/scwms?authSource=admin",
        "spring.jpa.database-platform=org.hibernate.dialect.MySQLDialect",
        "spring.jpa.hibernate.ddl-auto=validate",
        "scwms.gmail.enabled=false",
        "scwms.notifications.enabled=false",
        "scwms.scheduling.enabled=false",
        "scwms.bootstrap.email=",
        "scwms.bootstrap.password="
})
@ActiveProfiles("local")
@EnabledIfSystemProperty(named = "scwms.integration.tests", matches = "true")
class CsvIntegrationTest {
    @Autowired private CsvImportService imports;
    @Autowired private CatalogService catalog;
    @Autowired private ReportService reports;
    @Autowired private CsvExport export;
    @Autowired private JdbcTemplate jdbc;
    @Autowired private MongoTemplate mongo;

    @Test
    void importsRowsIndependentlyAndWritesMongoHistoryThroughInjectedInterfaces() {
        assertTrue(AopUtils.isAopProxy(catalog), "Catalog transactions must remain Spring-proxied");
        Long po = jdbc.queryForObject("select id from employees where role='PO' and status='ACTIVE' order by id limit 1", Long.class);
        Long category = jdbc.queryForObject("select min(id) from categories", Long.class);
        Long unit = jdbc.queryForObject("select min(id) from units", Long.class);
        assertNotNull(po);
        assertNotNull(category);
        assertNotNull(unit);
        String suffix = UUID.randomUUID().toString();
        String sku = "CSV-TEST-" + suffix;
        String badSku = "CSV-BAD-" + suffix;
        String fileName = "csv-test-" + suffix + ".csv";
        Query job = Query.query(Criteria.where("fileName").is(fileName).and("uploadedBy").is(po));
        var auth = UsernamePasswordAuthenticationToken.authenticated(po.toString(), null, List.of(new SimpleGrantedAuthority("ROLE_PO")));
        SecurityContextHolder.getContext().setAuthentication(auth);
        try {
            String content = "\uFEFFsku,name,categoryId,unitId,salePrice,status\n"
                    + sku + ",CSV integration test," + category + "," + unit + ",5.00,ACTIVE\n"
                    + sku + ",Duplicate SKU," + category + "," + unit + ",5.00,ACTIVE\n"
                    + badSku + ",Bad price," + category + "," + unit + ",abc,ACTIVE\n";
            var file = new MockMultipartFile("file", fileName, "text/csv", content.getBytes(StandardCharsets.UTF_8));
            var preview = imports.preview(file);
            assertEquals(3, preview.get("totalCount"));
            assertEquals(1, preview.get("validCount"));
            assertEquals(2, preview.get("rejectedCount"));
            assertEquals(0L, jdbc.queryForObject("select count(*) from products where sku in (?,?)", Long.class, sku, badSku));
            assertEquals(0L, jdbc.queryForObject("select count(*) from audit_events where entity_type='PRODUCT' and `reference` in (?,?)", Long.class, sku, badSku));
            assertEquals(0L, mongo.count(job, "product_import_jobs"));
            var response = imports.importFile(file);
            assertEquals(1, response.get("importedCount"));
            assertEquals(2, response.get("rejectedCount"));
            assertEquals(1L, jdbc.queryForObject("select count(*) from products where sku=?", Long.class, sku));
            assertEquals(0L, jdbc.queryForObject("select count(*) from products where sku=?", Long.class, badSku));
            Document saved = mongo.findOne(job, Document.class, "product_import_jobs");
            assertNotNull(saved, "Import history must satisfy the existing MongoDB validator");
            assertEquals("COMPLETED_WITH_ERRORS", saved.getString("status"));
            assertEquals(new Document("rows", 3).append("created", 1).append("updated", 0).append("failed", 2), saved.get("totals"));
            assertEquals(2, saved.getList("errors", Document.class).size());
            assertNotNull(saved.getDate("finishedAt"));
            // Existing report access is retained. PO may export procurement reports.
            var report = reports.report("procurement", Map.of());
            assertTrue(new String(export.export("procurement", report.rows()), StandardCharsets.UTF_8).startsWith("orderNumber,supplier,warehouse,"));
        } finally {
            SecurityContextHolder.clearContext();
            try {
                jdbc.update("delete from audit_events where entity_type='PRODUCT' and `reference` in (?,?)", sku, badSku);
                jdbc.update("delete from products where sku in (?,?)", sku, badSku);
            } finally {
                mongo.remove(job, "product_import_jobs");
            }
        }
    }
}
