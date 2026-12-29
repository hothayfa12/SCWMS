package com.scwms.account;

import java.util.Map;

/** Contract for PreferencesService; implemented by Spring-managed PreferencesServiceImpl. */
public interface PreferencesService {
    public record Write(
            String theme,
            Integer pageSize,
            Boolean emailNotifications
    ) {}

    Map<String, Object> get();

    Map<String, Object> put(Write r);

}
