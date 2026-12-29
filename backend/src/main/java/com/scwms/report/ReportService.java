package com.scwms.report;

import java.util.List;
import java.util.Map;

/** Contract for ReportService; implemented by Spring-managed ReportServiceImpl. */
public interface ReportService {
    public record Report(String type,List<Map<String,Object>> rows,Map<String,Object> totals,Map<String,Object> period,List<String> scope) {
    }

    Report report(String type,Map<String,String> q);

    Map<String,Object> response(String type,Map<String,String> q);

}
