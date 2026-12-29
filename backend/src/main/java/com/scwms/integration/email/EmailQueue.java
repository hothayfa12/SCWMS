package com.scwms.integration.email;

import com.scwms.procurement.entity.PurchaseOrder;
import com.scwms.procurement.entity.PurchaseOrderItem;
import java.util.List;

/** Contract for EmailQueue; implemented by Spring-managed EmailQueueImpl. */
public interface EmailQueue {
    void enqueue(PurchaseOrder order,List<PurchaseOrderItem> lines);

    void sendPending();

    void recoverAmbiguous();

    void syncMongo();

}
