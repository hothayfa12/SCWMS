package com.scwms.common;

import java.math.*;
import java.util.*;
import java.time.*;
public final class Api {
    private Api() {
    }
    public static Map<String,Object> m(Object... kv) {
        var map=new LinkedHashMap<String,Object>();
        for(int i=0;i<kv.length;i+=2)map.put((String)kv[i],kv[i+1]);
        return map;
    }
    public static String id(Long n) {
        return n==null?null:n.toString();
    }
    public static String dec(BigDecimal n) {
        return n==null?null:n.toPlainString();
    }
    public static Long key(String s) {
        try {
            long v=Long.parseLong(s);
            if(v<=0)throw new NumberFormatException();
            return v;
        }
        catch(Exception e) {
            throw ApiException.bad("Invalid ID");
        }
    }
    public static String text(String s,int max) {
        if(s==null||s.isBlank()||s.strip().length()>max)throw ApiException.bad("Required text or invalid length");
        return s.strip();
    }
    public static String optional(String s,int max) {
        if(s==null)return null;
        if(s.length()>max)throw ApiException.bad("Text too long");
        return s.strip();
    }
    public static String email(String s) {
        s=text(s,254).toLowerCase(Locale.ROOT);
        if(!s.matches("[A-Za-z0-9.!#$%&'*+/=?^_`{|}~-]+@[A-Za-z0-9.-]+\\.[A-Za-z]{2,63}"))throw ApiException.bad("Invalid email");
        return s;
    }
    public static <E extends Enum<E>> E en(Class<E> type,String s) {
        try {
            return Enum.valueOf(type,s);
        }
        catch(Exception e) {
            throw ApiException.bad("Invalid "+type.getSimpleName());
        }
    }
    public static BigDecimal number(String s,int precision,int scale,boolean positive) {
        try {
            if(s==null||s.length()>40||!s.matches("[0-9]+(\\.[0-9]+)?"))throw new ArithmeticException();
            var v=new BigDecimal(s).setScale(scale,RoundingMode.UNNECESSARY);
            if(v.precision()>precision||v.signum()<0||(positive&&v.signum()==0))throw new ArithmeticException();
            return v;
        }
        catch(Exception e) {
            throw ApiException.bad("Invalid decimal value");
        }
    }
    public static BigDecimal qty(String s) {
        return number(s,15,3,true);
    }
    public static BigDecimal nonnegativeQty(String s) {
        return number(s,15,3,false);
    }
    public static BigDecimal money(String s) {
        return number(s,19,4,false);
    }
    public static BigDecimal total(BigDecimal a,BigDecimal b) {
        var v=a.multiply(b).setScale(4,RoundingMode.HALF_UP);
        if(v.precision()>19)throw ApiException.bad("Amount too large");
        return v;
    }
    public static String usd(String s) {
        if(!"USD".equals(s))throw ApiException.bad("Order currency must be USD");
        return s;
    }
    public static String currency(String s) {
        try {
            return Currency.getInstance(s).getCurrencyCode();
        }
        catch(Exception e) {
            throw ApiException.bad("Invalid currency");
        }
    }
    public static void version(Long actual,Long expected) {
        if(expected==null)throw ApiException.bad("expectedVersion required");
        if(!Objects.equals(actual,expected))throw ApiException.conflict("VERSION_CONFLICT","Reload the resource and retry");
    }
    public static void state(boolean ok) {
        if(!ok)throw ApiException.conflict("INVALID_TRANSITION","Action is not allowed in current state");
    }
    public static String number(String prefix) {
        return prefix+"-"+Year.now(ZoneOffset.UTC)+"-"+UUID.randomUUID().toString().replace("-","").substring(0,16).toUpperCase(Locale.ROOT);
    }
    public static <T> List<T> items(List<T> items) {
        if(items==null||items.isEmpty()||items.size()>200||items.stream().anyMatch(Objects::isNull))throw ApiException.bad("Provide 1–200 items");
        return items;
    }
}
