package com.scwms.common.persistence;

import java.util.*;
import java.util.function.Function;

/** Contract for Store; implemented by Spring-managed StoreImpl. */
public interface Store {
    <T extends BaseEntity> T get(Class<T> c,Long id);

    <T extends BaseEntity> T lock(Class<T> c,Long id);

    <T extends BaseEntity> T add(T t);

    void flush();

    void remove(BaseEntity t);

    <T> List<T> query(Class<T> c,String where,Map<String,Object> params,String order,int offset,int limit);

    <T> List<T> all(Class<T> c,String where,Map<String,Object> params);

    <T> List<T> all(Class<T> c);

    <T> Optional<T> first(Class<T> c,String where,Map<String,Object> params);

    <T> long count(Class<T> c,String where,Map<String,Object> params);

    <T> Map<String,Object> page(Class<T> c,Filter f,Map<String,String> input,Set<String> sortFields,Function<T,?> mapper);

    public static final class Filter {
        private final List<String> clauses=new ArrayList<>();
        private final Map<String,Object> params=new LinkedHashMap<>();
        public Filter eq(String field,Object value) {
            if(value!=null) {
                String k="p"+params.size();
                clauses.add("e."+field+" = :"+k);
                params.put(k,value);
            }
            return this;
        }
        public Filter in(String field,Collection<?> values) {
            if(values==null)return this;
            if(values.isEmpty()) {
                clauses.add("1=0");
                return this;
            }
            String k="p"+params.size();
            clauses.add("e."+field+" in :"+k);
            params.put(k,values);
            return this;
        }
        public Filter compare(String field,String op,Object value) {
            if(value!=null) {
                String k="p"+params.size();
                clauses.add("e."+field+" "+op+" :"+k);
                params.put(k,value);
            }
            return this;
        }
        public Filter search(String q,String... fields) {
            if(q==null||q.isBlank())return this;
            String k="p"+params.size();
            clauses.add("("+String.join(" or ",Arrays.stream(fields).map(x->"lower(e."+x+") like :"+k).toList())+")");
            params.put(k,"%"+q.toLowerCase(Locale.ROOT)+"%");
            return this;
        }
        public Filter raw(String fixedClause) {
            clauses.add(fixedClause);
            return this;
        }
        public String where() {
            return clauses.isEmpty()?"1=1":String.join(" and ",clauses);
        }
        public Map<String,Object> params() {
            return params;
        }
    }

}
