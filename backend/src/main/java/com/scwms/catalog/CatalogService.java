package com.scwms.catalog;

import com.scwms.catalog.dto.CatalogRequests.*;
import com.scwms.catalog.entity.Product;
import java.util.Map;

/** Contract for CatalogService; implemented by Spring-managed CatalogServiceImpl. */
public interface CatalogService {
    Map<String,Object> product(Product x);

    Map<String,Object> list(Map<String,String> q);

    Map<String,Object> get(Long id);

    Map<String,Object> save(Long id,ProductWrite r);

    void validateNewProduct(ProductWrite request);

    void delete(Long id);

    Map<String,Object> categories(Map<String,String> q);

    Map<String,Object> units(Map<String,String> q);

    Map<String,Object> category(Long id,NamedRecordWrite r);

    Map<String,Object> unit(Long id,NamedRecordWrite r);

    void deleteCategory(Long id);

    void deleteUnit(Long id);

}
