package com.scwms.dashboard;

import java.util.Map;

/** Contract for DashboardService; implemented by Spring-managed DashboardServiceImpl. */
public interface DashboardService {
    Map<String,Object> dashboard(Map<String,String> q);

}
