package com.scwms.catalog.dto;

public final class CatalogRequests {
    public record ProductWrite(String sku,String name,String categoryId,String unitId,String salePrice,String status,String lowStockThreshold,String description,String currency,Long expectedVersion) {
    }
    public record NamedRecordWrite(String name,String code,Integer quantityScale) {
    }
}
