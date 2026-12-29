package com.scwms.integration.notification;

import java.math.BigDecimal;

/** Contract for EmployeeNotificationService; implemented by Spring-managed EmployeeNotificationServiceImpl. */
public interface EmployeeNotificationService {
    public enum Type {

        PO_APPROVED("purchaseApprovals"),
        LOW_STOCK("lowStock"),
        DELIVERY_OVERDUE("deliveryDelays");

        private final String preference;

        Type(String preference) {
            this.preference = preference;
        }

        public String preference() {
            return preference;
        }
    }

    public record Alert(
            Long employeeId,
            Long warehouseId,
            Type type,
            String title,
            String message,
            String relatedEntityType,
            Long relatedEntityId,
            String eventKey
    ) {}

    void notifyEmployee(Alert alert);

    void afterCommit(Runnable action);

    void purchaseApproved(
            Long employeeId,
            Long warehouseId,
            Long orderId,
            String orderNumber,
            Long version);

    void lowStock(
            Long warehouseId,
            Long productId,
            String productName,
            BigDecimal available,
            String eventKey);

    void checkOverdueDeliveries();

}
