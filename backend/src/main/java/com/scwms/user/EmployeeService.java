package com.scwms.user;

import com.scwms.user.entity.Employee;
import com.scwms.user.dto.EmployeeRequests.*;
import com.scwms.warehouse.entity.*;
import com.scwms.security.Actor;
import com.scwms.audit.AuditService;
import com.scwms.common.*;
import com.scwms.common.domain.*;
import com.scwms.common.persistence.Store;
import com.scwms.common.persistence.Store.Filter;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import java.util.*;
import java.time.Instant;
import static com.scwms.common.Api.*;
@Service @Transactional
public class EmployeeService {
    private final Store db;
    private final Actor actor;
    private final PasswordEncoder encoder;
    private final AuditService audit;
    public EmployeeService(Store db,Actor actor,PasswordEncoder encoder,AuditService audit) {
        this.db=db;
        this.actor=actor;
        this.encoder=encoder;
        this.audit=audit;
    }
    public Map<String,Object> profile(Employee e) {
        var ids=actor.assignments(e.id());
        return m("id",id(e.id()),"fullName",e.fullName(),"email",e.email(),"role",e.role(),"status",e.status(),"warehouseIds",ids.stream().map(Api::id).toList(),"warehouses",ids.stream().map(x-> {
            var w=db.get(Warehouse.class,x);return m("id",id(x),"name",w.name(),"code",w.code());
        }
        ).toList(),"permissions",actor.permissions(e.role()),"lastPasswordChangedAt",e.lastPasswordChangedAt(),"mustChangePassword",e.mustChangePassword(),"version",e.version());
    }
    public Map<String,Object> me() {
        return profile(actor.employee());
    }
    public Map<String,Object> list(Map<String,String> q) {
        actor.require(Role.ADMIN);
        var f=new Filter().search(q.get("q"),"fullName","email");
        if(q.containsKey("role"))f.eq("role",en(Role.class,q.get("role")));
        if(q.containsKey("status"))f.eq("status",en(RecordStatus.class,q.get("status")));
        if(q.containsKey("warehouseId"))f.in("id",db.all(EmployeeWarehouse.class,"e.warehouseId=:id",Map.of("id",key(q.get("warehouseId")))).stream().map(EmployeeWarehouse::employeeId).toList());
        return db.page(Employee.class,f,q,Set.of("fullName","email","createdAt","role","status"),this::profile);
    }
    public Map<String,Object> get(Long id) {
        actor.require(Role.ADMIN);
        return profile(db.get(Employee.class,id));
    }
    public static void passwordPolicy(String password) {
        if(password==null||password.length()<12||password.getBytes(java.nio.charset.StandardCharsets.UTF_8).length>72)throw ApiException.bad("Password must be at least 12 characters and at most 72 UTF-8 bytes");
    }
    public Map<String,Object> create(Create r) {
        actor.require(Role.ADMIN);
        passwordPolicy(r.initialPassword());
        var e=db.add(new Employee().fullName(text(r.fullName(),160)).email(email(r.email())).role(en(Role.class,r.role())).status(en(RecordStatus.class,r.status())).passwordHash(encoder.encode(r.initialPassword())).mustChangePassword(true).lastPasswordChangedAt(Instant.now()));
        replace(e,r.warehouseIds());
        db.flush();
        audit.record("EMPLOYEE_CREATE","EMPLOYEE",e.id(),null,null,null);
        return profile(e);
    }
    public Map<String,Object> update(Long id,Update r) {
        actor.require(Role.ADMIN);
        var e=db.lock(Employee.class,id);
        version(e.version(),r.expectedVersion());
        if(id.equals(actor.id())&&(r.role()!=null&&!r.role().equals("ADMIN")||r.status()!=null&&!r.status().equals("ACTIVE")))throw ApiException.conflict("INVALID_TRANSITION","Cannot remove own administrative access");
        if(r.fullName()!=null)e.fullName(text(r.fullName(),160));
        if(r.email()!=null)e.email(email(r.email()));
        if(r.role()!=null)e.role(en(Role.class,r.role()));
        if(r.status()!=null)e.status(en(RecordStatus.class,r.status()));
        if (r.warehouseIds() != null) {
            replace(e, r.warehouseIds());
        } else {
            validateWarehouseAssignment(
                    e, actor.assignments(e.id())
            );
        }
        e.updatedAt(Instant.now());
        db.flush();
        audit.record("EMPLOYEE_UPDATE","EMPLOYEE",id,null,null,null);
        return profile(e);
    }
    public Map<String,Object> assign(Long id,Assign r) {
        actor.require(Role.ADMIN);
        var e=db.lock(Employee.class,id);
        version(e.version(),r.expectedVersion());
        if(r.warehouseIds()==null)throw ApiException.bad("warehouseIds required");
        replace(e,r.warehouseIds());
        e.updatedAt(Instant.now());
        db.flush();
        audit.record("WAREHOUSE_ASSIGN","EMPLOYEE",id,null,null,null);
        return profile(e);
    }

    private void validateWarehouseAssignment(
            Employee e, Collection<Long> warehouseIds) {

        if (e.role() == Role.WO
                && e.status() == RecordStatus.ACTIVE
                && warehouseIds.isEmpty()) {

            throw ApiException.bad(
                    "Active Warehouse Officer must have at least one warehouse"
            );
        }
    }

    private void replace(Employee e, List<String> ids) {

        var selected = ids == null
                ? Set.<Long>of()
                : new LinkedHashSet<>(
                ids.stream().map(Api::key).toList()
        );

        validateWarehouseAssignment(e, selected);

        for (Long w : selected) {
            if (db.get(Warehouse.class, w).status()
                    != RecordStatus.ACTIVE) {

                throw ApiException.bad("Inactive warehouse");
            }
        }

        db.all(
                EmployeeWarehouse.class,
                "e.employeeId=:id",
                Map.of("id", e.id())
        ).forEach(db::remove);

        db.flush();

        for (Long w : selected) {
            db.add(new EmployeeWarehouse()
                    .employeeId(e.id())
                    .warehouseId(w))
                    .assignedBy(actor.id());
        }
    }
    public Map<String,Object> disable(Long id,Disable r) {
        actor.require(Role.ADMIN);
        if(id.equals(actor.id()))throw ApiException.conflict("INVALID_TRANSITION","Cannot disable own account");
        var e=db.lock(Employee.class,id);
        version(e.version(),r.expectedVersion());
        e.status(RecordStatus.INACTIVE);
        db.flush();
        audit.record("EMPLOYEE_DISABLE","EMPLOYEE",id,null,null,text(r.reason(),500));
        return profile(e);
    }
    public Map<String,Object> updateMe(Profile r) {
        var e=db.lock(Employee.class,actor.id());
        if(r.fullName()!=null)e.fullName(text(r.fullName(),160));
        if(r.email()!=null)e.email(email(r.email()));
        db.flush();
        audit.record("PROFILE_UPDATE","EMPLOYEE",e.id(),null,null,null);
        return profile(e);
    }
    public void changePassword(Password r) {
        var e=db.lock(Employee.class,actor.id());
        if(r.currentPassword()==null||!encoder.matches(r.currentPassword(),e.passwordHash()))throw ApiException.bad("Current password is incorrect");
        passwordPolicy(r.newPassword());
        if(encoder.matches(r.newPassword(),e.passwordHash()))throw ApiException.bad("Choose a different password");
        e.passwordHash(encoder.encode(r.newPassword())).mustChangePassword(false).lastPasswordChangedAt(Instant.now());
        audit.record("PASSWORD_CHANGE","EMPLOYEE",e.id(),null,null,null);
    }
    public Map<String,Object> warehouseEmployees(Long w,Map<String,String> q) {
        actor.require(Role.ADMIN);
        db.get(Warehouse.class,w);
        var f=new Filter().in("id",db.all(EmployeeWarehouse.class,"e.warehouseId=:id",Map.of("id",w)).stream().map(EmployeeWarehouse::employeeId).toList());
        return db.page(Employee.class,f,q,Set.of("fullName","email"),this::profile);
    }
}
