package com.scwms.security;

import com.scwms.user.entity.Employee;
import com.scwms.common.domain.Role;
import java.util.List;

/** Contract for Actor; implemented by Spring-managed ActorImpl. */
public interface Actor {
    Employee employee();

    Long id();

    Role role();

    void require(Role... roles);

    List<Long> assignments(Long id);

    List<Long> scope();

    void warehouse(Long id);

    List<String> permissions(Role role);

}
