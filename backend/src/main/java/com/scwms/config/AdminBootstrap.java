package com.scwms.config;

import com.scwms.common.domain.*;
import com.scwms.common.domain.Role;
import com.scwms.common.persistence.Store;
import com.scwms.user.entity.Employee;
import com.scwms.user.EmployeeService;
import org.springframework.boot.ApplicationRunner;
import org.springframework.context.annotation.*;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.transaction.support.TransactionTemplate;
import org.springframework.security.crypto.password.PasswordEncoder;
import java.time.Instant;
import java.util.Map;

@Configuration
public class AdminBootstrap {
    @Bean ApplicationRunner admin(Store db,TransactionTemplate tx,PasswordEncoder encoder,@Value("${scwms.bootstrap.email}") String email,@Value("${scwms.bootstrap.password}") String password) {
        return args-> {
            if(email.isBlank()&&password.isBlank())return;
            tx.executeWithoutResult(s-> {
                if(db.count(Employee.class,"1=1",Map.of())!=0)return;EmployeeService.passwordPolicy(password);db.add(new Employee().fullName("Administrator").email(com.scwms.common.Api.email(email)).role(Role.ADMIN).status(RecordStatus.ACTIVE).passwordHash(encoder.encode(password)).mustChangePassword(true).lastPasswordChangedAt(Instant.now()));
            }
            );
        }
        ;
    }
}
