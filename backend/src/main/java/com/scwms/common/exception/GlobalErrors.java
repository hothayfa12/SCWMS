package com.scwms.common.exception;

import com.scwms.common.ApiException;
import static com.scwms.common.Api.m;
import jakarta.servlet.http.HttpServletRequest;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.bind.MethodArgumentNotValidException;
import org.springframework.http.converter.HttpMessageNotReadableException;
import org.springframework.web.method.annotation.MethodArgumentTypeMismatchException;
import org.springframework.dao.DataIntegrityViolationException;
import org.springframework.dao.OptimisticLockingFailureException;
import org.springframework.security.access.AccessDeniedException;
import org.slf4j.LoggerFactory;
import java.util.*;
@RestControllerAdvice
public class GlobalErrors {
    private static final org.slf4j.Logger LOG=LoggerFactory.getLogger(GlobalErrors.class);
    private ResponseEntity<Object> error(int status,String code,String msg,Object fields) {
        return ResponseEntity.status(status).body(m("code",code,"message",msg,"fieldErrors",fields,"traceId",UUID.randomUUID().toString()));
    }
    @ExceptionHandler(ApiException.class) public ResponseEntity<Object> api(ApiException e) {
        return error(e.status(),e.code(),e.getMessage(),List.of());
    }
    @ExceptionHandler(MethodArgumentNotValidException.class) public ResponseEntity<Object> invalid(MethodArgumentNotValidException e) {
        return error(400,"VALIDATION_ERROR","Invalid input",e.getBindingResult().getFieldErrors().stream().map(f->m("field",f.getField(),"message",f.getDefaultMessage())).toList());
    }
    @ExceptionHandler({
        HttpMessageNotReadableException.class,MethodArgumentTypeMismatchException.class,org.springframework.web.bind.MissingRequestHeaderException.class,org.springframework.web.bind.MissingServletRequestParameterException.class,org.springframework.web.multipart.support.MissingServletRequestPartException.class
    }
    ) public ResponseEntity<Object> bad(Exception e) {
        return error(400,"VALIDATION_ERROR","Invalid or missing request data",List.of());
    }
    @ExceptionHandler(DataIntegrityViolationException.class) public ResponseEntity<Object> conflict(Exception e) {
        return error(409,"LINKED_RECORD","Duplicate or linked record",List.of());
    }
    @ExceptionHandler(OptimisticLockingFailureException.class) public ResponseEntity<Object> version(Exception e) {
        return error(409,"VERSION_CONFLICT","Reload and retry",List.of());
    }
    @ExceptionHandler(AccessDeniedException.class) public ResponseEntity<Object> denied(Exception e) {
        return error(403,"ACCESS_DENIED","Access denied",List.of());
    }
    @ExceptionHandler(org.springframework.web.servlet.resource.NoResourceFoundException.class) public ResponseEntity<Object> notFound(Exception e) {
        return error(404,"NOT_FOUND","Resource not found",List.of());
    }
    @ExceptionHandler(org.springframework.web.HttpRequestMethodNotSupportedException.class) public ResponseEntity<Object> method(Exception e) {
        return error(405,"METHOD_NOT_ALLOWED","Method not allowed",List.of());
    }
    @ExceptionHandler(org.springframework.web.multipart.MaxUploadSizeExceededException.class) public ResponseEntity<Object> tooLarge(Exception e) {
        return error(413,"FILE_TOO_LARGE","Upload exceeds limit",List.of());
    }
    @ExceptionHandler(org.springframework.dao.PessimisticLockingFailureException.class) public ResponseEntity<Object> locked(Exception e) {
        return error(409,"CONCURRENT_UPDATE","Retry the operation with the same idempotency key",List.of());
    }
    @ExceptionHandler(Exception.class) public ResponseEntity<Object> other(Exception e) {
        LOG.error("Unexpected request failure: {}",e.getClass().getName());
        return error(500,"INTERNAL_ERROR","Unexpected server error",List.of());
    }
}
