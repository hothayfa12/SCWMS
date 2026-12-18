package com.scwms.sales.dto;

import java.util.List;
public final class SalesRequests {
    public record Item(String productId,String quantity,String unitPrice){}
    public record Address(String addressId){}
    public record Write(String customerId,String warehouseId,Address deliveryAddress,String notes,List<Item> items,String currency){}
    public record Cancel(Long expectedVersion,String reason){}
    public record Version(Long expectedVersion){}
}