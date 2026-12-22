package com.scwms.common;

public final class ApiException extends RuntimeException {
    private final int status; private final String code;
    public ApiException(int status,String code,String message){super(message);this.status=status;this.code=code;}
    public int status(){return status;} public String code(){return code;}
    public static ApiException bad(String msg){return new ApiException(400,"VALIDATION_ERROR",msg);}
    public static ApiException forbidden(){return new ApiException(403,"ACCESS_DENIED","Access denied");}
    public static ApiException missing(){return new ApiException(404,"NOT_FOUND","Resource not found");}
    public static ApiException conflict(String code,String msg){return new ApiException(409,code,msg);}
}