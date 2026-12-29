package com.scwms.catalog;

import com.scwms.common.ApiException;
import com.scwms.common.exception.GlobalErrors;
import com.scwms.report.CsvExport;
import com.scwms.report.CsvExportImpl;
import com.scwms.report.ReportController;
import com.scwms.report.ReportService;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.http.HttpHeaders;
import org.springframework.mock.web.MockMultipartFile;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.setup.MockMvcBuilders;
import static org.mockito.Mockito.mock;

import java.nio.charset.StandardCharsets;
import java.util.List;
import java.util.Map;

import static org.mockito.Mockito.*;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.*;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.*;

class CsvApiTest {
    private MockMvc mvc;
    private CsvImportService imports;
    private ReportService reports;

    @BeforeEach
    void setUp() {
        imports = mock(CsvImportService.class);
        reports = mock(ReportService.class);
        CsvExport csv = new CsvExportImpl();

        mvc = MockMvcBuilders.standaloneSetup(
                new CsvImportController(imports),
                new ReportController(reports, csv)
        ).setControllerAdvice(new GlobalErrors()).build();
    }

    @Test
    void multipartEndpointKeepsExistingResponse() throws Exception {
        when(imports.importFile(any())).thenReturn(Map.of("importedCount", 1, "rejectedCount", 0, "errors", List.of()));
        mvc.perform(multipart("/api/v1/products/import").file(new MockMultipartFile("file", "products.csv", "text/csv", new byte[]{1})))
                .andExpect(status().isOk()).andExpect(jsonPath("$.importedCount").value(1))
                .andExpect(jsonPath("$.rejectedCount").value(0));
    }

    @Test
    void downloadsTemplateAsCsvAttachment() throws Exception {
        byte[] header = "sku,name\r\n".getBytes(StandardCharsets.UTF_8);
        when(imports.template()).thenReturn(header);
        mvc.perform(get("/api/v1/products/import/template"))
                .andExpect(status().isOk()).andExpect(header().string(HttpHeaders.CONTENT_DISPOSITION, "attachment; filename=products-import-template.csv"))
                .andExpect(content().contentType("text/csv;charset=UTF-8")).andExpect(content().bytes(header));
    }

    @Test
    void reportsUnauthorizedTemplateRequest() throws Exception {
        when(imports.template()).thenThrow(ApiException.forbidden());
        mvc.perform(get("/api/v1/products/import/template")).andExpect(status().isForbidden());
    }

    @Test
    void exportsFilteredReportAndPreservesCsvQueryOption() throws Exception {
        var report = new ReportService.Report("inventory", List.of(Map.of("sku", "T-1")), Map.of(), Map.of(), null);
        when(reports.report(eq("inventory"), anyMap())).thenReturn(report);
        mvc.perform(get("/api/v1/reports/inventory/export").param("warehouseId", "1"))
                .andExpect(status().isOk()).andExpect(content().contentType("text/csv;charset=UTF-8"))
                .andExpect(header().string(HttpHeaders.CONTENT_DISPOSITION, "attachment; filename=inventory.csv"));
        verify(reports).report("inventory", Map.of("warehouseId", "1"));
        mvc.perform(get("/api/v1/reports/inventory").param("format", "csv"))
                .andExpect(status().isOk()).andExpect(content().contentType("text/csv;charset=UTF-8"));
        verify(reports).report("inventory", Map.of("format", "csv"));
    }

    @Test
    void previewEndpointReturnsRowsAndDoesNotInvokeImport() throws Exception {
        when(imports.preview(any())).thenReturn(Map.of("totalCount", 1, "validCount", 1,
                "rejectedCount", 0, "rows", List.of(Map.of("row", 2, "sku", "T-1", "valid", true)), "errors", List.of()));
        mvc.perform(multipart("/api/v1/products/import/preview")
                        .file(new MockMultipartFile("file", "products.csv", "text/csv", new byte[]{1})))
                .andExpect(status().isOk()).andExpect(jsonPath("$.totalCount").value(1))
                .andExpect(jsonPath("$.validCount").value(1)).andExpect(jsonPath("$.rejectedCount").value(0))
                .andExpect(jsonPath("$.rows[0].sku").value("T-1"))
                .andExpect(jsonPath("$.rows[0].valid").value(true));
        verify(imports).preview(any());
        verify(imports, never()).importFile(any());
    }

    @Test
    void previewEndpointPreservesForbiddenAndInvalidFileErrors() throws Exception {
        when(imports.preview(any())).thenThrow(ApiException.forbidden(), ApiException.bad("Invalid CSV"));
        var file = new MockMultipartFile("file", "products.csv", "text/csv", new byte[]{1});
        mvc.perform(multipart("/api/v1/products/import/preview").file(file))
                .andExpect(status().isForbidden()).andExpect(jsonPath("$.code").value("ACCESS_DENIED"));
        mvc.perform(multipart("/api/v1/products/import/preview").file(file))
                .andExpect(status().isBadRequest()).andExpect(jsonPath("$.code").value("VALIDATION_ERROR"));
        verify(imports, never()).importFile(any());
    }
}
