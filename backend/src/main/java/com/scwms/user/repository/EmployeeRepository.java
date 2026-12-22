package com.scwms.user.repository;

import com.scwms.user.entity.Employee;
import org.springframework.data.jpa.repository.JpaRepository;
public interface EmployeeRepository extends JpaRepository<Employee, Long> {
    java.util.Optional<Employee> findByEmail(String email);
}
