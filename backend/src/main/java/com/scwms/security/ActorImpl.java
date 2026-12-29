package com.scwms.security;

import com.scwms.user.entity.Employee;
import com.scwms.warehouse.entity.EmployeeWarehouse;
import com.scwms.common.persistence.Store;
import com.scwms.common.domain.*;
import com.scwms.common.ApiException;
import org.springframework.security.core.context.SecurityContextHolder;
import org.springframework.stereotype.Component;
import java.util.*;
@Component("actor")
public class ActorImpl implements Actor {
    private final Store store;
    public ActorImpl(Store store) {
        this.store=store;
    }
    @Override public Employee employee() {
        var a=SecurityContextHolder.getContext().getAuthentication();
        if(a==null||!a.isAuthenticated()||"anonymousUser".equals(a.getName()))throw new ApiException(401,"INVALID_SESSION","Login required");
        try {
            var e=store.get(Employee.class,Long.valueOf(a.getName()));
            if(e.status()!=RecordStatus.ACTIVE)throw new ApiException(401,"INVALID_SESSION","Login required");
            return e;
        }
        catch(NumberFormatException e) {
            throw new ApiException(401,"INVALID_SESSION","Login required");
        }
    }
    @Override public Long id() {
        return employee().id();
    }
    @Override public Role role() {
        return employee().role();
    }
    @Override public void require(Role... roles) {
        if(!Arrays.asList(roles).contains(role()))throw ApiException.forbidden();
    }
    @Override public List<Long> assignments(Long id) {
        return store.all(EmployeeWarehouse.class,"e.employeeId = :id",Map.of("id",id)).stream().map(EmployeeWarehouse::warehouseId).toList();
    }
    @Override public List<Long> scope() {
        var e=employee();
        return e.role()==Role.ADMIN?null:assignments(e.id());
    }
    @Override public void warehouse(Long id) {
        var scope=scope();
        if(scope!=null&&!scope.contains(id))throw ApiException.missing();
    }
    @Override public List<String> permissions(Role role) {
        var common=new ArrayList<>(List.of("DASHBOARD_READ","PRODUCT_READ","WAREHOUSE_READ","INVENTORY_READ","ACCOUNT_MANAGE","PREFERENCE_MANAGE"));
        common.addAll(switch(role) {
            case ADMIN->List.of("USER_MANAGE","WAREHOUSE_MANAGE","WAREHOUSE_ASSIGN","PURCHASE_READ","PURCHASE_APPROVE","SUPPLIER_READ","SALE_READ","SHIPMENT_READ","CUSTOMER_READ","MOVEMENT_READ","AUDIT_READ","REPORT_INVENTORY","REPORT_PROCUREMENT","REPORT_SALES");case PO->List.of("PRODUCT_MANAGE","PRODUCT_IMPORT","SUPPLIER_READ","SUPPLIER_MANAGE","PURCHASE_READ","PURCHASE_MANAGE","PURCHASE_PAYMENT","REPORT_PROCUREMENT");case WO->List.of("PURCHASE_READ","RECEIPT_POST","SALE_READ","SHIPMENT_READ","SHIPMENT_MANAGE","MOVEMENT_READ","REPORT_INVENTORY");case SO->List.of("CUSTOMER_READ","CUSTOMER_MANAGE","SALE_READ","SALE_MANAGE","SHIPMENT_READ","REPORT_SALES");
        }
        );
        return common;
    }
}
