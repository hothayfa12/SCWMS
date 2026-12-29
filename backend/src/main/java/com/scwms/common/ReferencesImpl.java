package com.scwms.common;

import com.scwms.common.persistence.Store;
import com.scwms.catalog.entity.*;
import com.scwms.customer.entity.Customer;
import com.scwms.supplier.entity.Supplier;
import com.scwms.warehouse.entity.Warehouse;
import com.scwms.user.entity.Employee;
import org.springframework.stereotype.Component;
import java.util.Map;
import static com.scwms.common.Api.*;
@Component("references")
public class ReferencesImpl implements References {
    private final Store db;public ReferencesImpl(Store db){this.db=db;}
    @Override public Map<String,Object> product(Long v){var x=db.get(Product.class,v);return m("id",id(v),"name",x.name(),"sku",x.sku());}
    @Override public Map<String,Object> category(Long v){var x=db.get(Category.class,v);return m("id",id(v),"name",x.name());}
    @Override public Map<String,Object> unit(Long v){var x=db.get(Unit.class,v);return m("id",id(v),"name",x.name(),"code",x.code());}
    @Override public Map<String,Object> supplier(Long v){var x=db.get(Supplier.class,v);return m("id",id(v),"name",x.name());}
    @Override public Map<String,Object> warehouse(Long v){var x=db.get(Warehouse.class,v);return m("id",id(v),"name",x.name(),"code",x.code());}
    @Override public Map<String,Object> customer(Long v){var x=db.get(Customer.class,v);return m("id",id(v),"name",x.name());}
    @Override public Map<String,Object> employee(Long v){if(v==null)return null;var x=db.get(Employee.class,v);return m("id",id(v),"name",x.fullName());}
}