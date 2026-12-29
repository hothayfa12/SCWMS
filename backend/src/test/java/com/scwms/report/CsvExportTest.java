package com.scwms.report;

import org.apache.commons.csv.CSVFormat;
import org.junit.jupiter.api.Test;

import java.io.IOException;
import java.io.StringReader;
import java.nio.charset.StandardCharsets;
import java.util.List;
import java.util.Map;

import static org.junit.jupiter.api.Assertions.*;

class CsvExportTest {
    private final CsvExport csv = new CsvExportImpl();

    private String text(String type, List<Map<String,Object>> rows) {
        return new String(csv.export(type, rows), StandardCharsets.UTF_8);
    }

    @Test
    void exportsAllReportHeadersInExistingOrder() {
        assertEquals("warehouseName,sku,productName,unit,usablePhysical,reserved,available,incoming,damaged,stockStatus\r\n", text("inventory", List.of()));
        assertEquals("orderNumber,supplier,warehouse,orderDate,expectedArrival,status,paymentStatus,currency,total\r\n", text("procurement", List.of()));
        assertEquals("orderNumber,customer,warehouse,createdAt,deliveredAt,status,currency,total\r\n", text("sales", List.of()));
    }

    @Test
    void preservesUnicodeQuotesCommasAndLineBreaks() throws IOException {
        String name = "منتج, \"USB\"\nCable";
        try (var parser = CSVFormat.DEFAULT.builder().setHeader().setSkipHeaderRecord(true).get().parse(new StringReader(
                text("inventory", List.of(Map.of("sku", "T-1", "productName", name)))))) {
            var records = parser.getRecords();
            assertEquals(1, records.size());
            assertEquals(name, records.getFirst().get("productName"));
            assertEquals("", records.getFirst().get("unit"));
        }
    }

    @Test
    void flattensNamedReferencesAndKeepsAmounts() throws IOException {
        try (var parser = CSVFormat.DEFAULT.builder().setHeader().setSkipHeaderRecord(true).get().parse(new StringReader(
                text("procurement", List.of(Map.of("supplier", Map.of("id", "1", "name", "Vendor"), "total", "125.5000")))))) {
            var row = parser.getRecords().getFirst();
            assertEquals("Vendor", row.get("supplier"));
            assertEquals("125.5000", row.get("total"));
        }
    }

    @Test
    void protectsSpreadsheetFormulaPrefixes() throws IOException {
        var values = List.of("=1+1", "+SUM(1,2)", "-1+2", "@SUM(1)", "  =1+1", "\tbad", "\rtest", "\ntext");
        List<Map<String,Object>> rows = values.stream().map(value -> Map.<String,Object>of("productName", value)).toList();
        try (var parser = CSVFormat.DEFAULT.builder().setHeader().setSkipHeaderRecord(true).get().parse(new StringReader(text("inventory", rows)))) {
            var records = parser.getRecords();
            for (int i=0; i<values.size(); i++) assertEquals("'" + values.get(i), records.get(i).get("productName"));
        }
    }

    @Test
    void rejectsUnknownReportType() {
        assertThrows(IllegalArgumentException.class, () -> csv.export("unknown", List.of()));
    }
}
