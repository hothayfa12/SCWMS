package com.scwms.report;

import java.util.List;
import java.util.Map;

/** Contract for CsvExport; implemented by Spring-managed CsvExportImpl. */
public interface CsvExport {
    byte[] export(String type,List<Map<String,Object>> rows);

}
