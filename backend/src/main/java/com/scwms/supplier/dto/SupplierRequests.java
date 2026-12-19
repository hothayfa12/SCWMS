package com.scwms.supplier.dto;

public final class SupplierRequests {
    public record Write(String name,String contactPerson,String email,String phone,String status,String address,String notes,Long expectedVersion){}
    public record Offer(String productId,String unitPrice,String currency,Integer leadTimeDays){}
}