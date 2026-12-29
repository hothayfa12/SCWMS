package com.scwms.common;

import java.util.Map;

/** Contract for References; implemented by Spring-managed ReferencesImpl. */
public interface References {
    Map<String,Object> product(Long v);

    Map<String,Object> category(Long v);

    Map<String,Object> unit(Long v);

    Map<String,Object> supplier(Long v);

    Map<String,Object> warehouse(Long v);

    Map<String,Object> customer(Long v);

    Map<String,Object> employee(Long v);

}
