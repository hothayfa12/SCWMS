package com.scwms.user.dto;

import java.util.List;
public final class EmployeeRequests {
    public record Create(String fullName,String email,String role,String status,String initialPassword,List<String> warehouseIds){}
    public record Update(String fullName,String email,String role,String status,List<String> warehouseIds,Long expectedVersion){}
    public record Assign(List<String> warehouseIds,Long expectedVersion){}
    public record Profile(String fullName,String email){}
    public record Password(String currentPassword,String newPassword){}
    public record Disable(String reason,Long expectedVersion){}
}