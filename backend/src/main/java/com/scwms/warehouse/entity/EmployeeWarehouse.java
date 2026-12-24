package com.scwms.warehouse.entity;

import jakarta.persistence.*;
import java.time.*;
import java.math.BigDecimal;
import lombok.*;
import lombok.experimental.Accessors;
import com.scwms.common.domain.*;
import com.scwms.common.persistence.BaseEntity;
@Getter @Setter @Accessors(fluent=true, chain=true) @NoArgsConstructor
@Entity @Table(name="employee_warehouses")
public class EmployeeWarehouse extends BaseEntity {
    @Column(name="employee_id") private Long employeeId;
    @Column(name="warehouse_id") private Long warehouseId;
    @Column(name="assigned_by")
    private Long assignedBy;
}