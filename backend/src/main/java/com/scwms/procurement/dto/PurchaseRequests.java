package com.scwms.procurement.dto;

import java.util.List;
public final class PurchaseRequests {
    public record Item(String productId,String quantity,String unitPrice,String supplierProductId){}
    public record Write(String supplierId,String warehouseId,String orderDate,String currency,String notes,List<Item> items,Long expectedVersion){}
    public record Version(Long expectedVersion){}
    public record Reason(Long expectedVersion,String reason){}
    public record Confirmation(Long expectedVersion,String expectedArrival,String supplierReference,String notes){}
    public record Payment(Long expectedVersion,String paymentStatus,String notes){}
    public record ReceiptLine(String purchaseOrderItemId,String acceptedQty,String damagedQty,String inspectionNotes){}
    public record Receive(Long expectedVersion,List<ReceiptLine> items){}
}