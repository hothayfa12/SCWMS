package com.scwms.common.persistence;

import jakarta.persistence.*;
import org.springframework.stereotype.Repository;
import java.util.*;
import java.util.function.Function;
import static com.scwms.common.Api.*;
import com.scwms.common.ApiException;
@Repository
public class Store {
    @PersistenceContext private EntityManager em;
    public <T extends BaseEntity> T get(Class<T> c,Long id) {
        T t=em.find(c,id);
        if(t==null)throw ApiException.missing();
        return t;
    }
    public <T extends BaseEntity> T lock(Class<T> c,Long id) {
        T t=em.find(c,id,LockModeType.PESSIMISTIC_WRITE);
        if(t==null)throw ApiException.missing();
        em.refresh(t,LockModeType.PESSIMISTIC_WRITE);
        return t;
    }
    public <T extends BaseEntity> T add(T t) {
        em.persist(t);
        return t;
    }
    public void flush() {
        em.flush();
    }
    public void remove(BaseEntity t) {
        em.remove(t);
    }
    public <T> List<T> query(Class<T> c,String where,Map<String,Object> params,String order,int offset,int limit) {
        var q=em.createQuery("select e from "+c.getSimpleName()+" e where "+where+" order by "+order,c);
        params.forEach(q::setParameter);
        if(offset>0)q.setFirstResult(offset);
        if(limit>0)q.setMaxResults(limit);
        return q.getResultList();
    }
    public <T> List<T> all(Class<T> c,String where,Map<String,Object> params) {
        return query(c,where,params,"e.id asc",0,0);
    }
    public <T> List<T> all(Class<T> c) {
        return all(c,"1=1",Map.of());
    }
    public <T> Optional<T> first(Class<T> c,String where,Map<String,Object> params) {
        return query(c,where,params,"e.id asc",0,1).stream().findFirst();
    }
    public <T> long count(Class<T> c,String where,Map<String,Object> params) {
        var q=em.createQuery("select count(e) from "+c.getSimpleName()+" e where "+where,Long.class);
        params.forEach(q::setParameter);
        return q.getSingleResult();
    }
    public <T> Map<String,Object> page(Class<T> c,Filter f,Map<String,String> input,Set<String> sortFields,Function<T,?> mapper) {
        int p=integer(input.getOrDefault("page","0")),s=integer(input.getOrDefault("size","20"));
        if(p<0||s<1||s>100||p>1000000)throw ApiException.bad("Invalid pagination");
        String order="e.id desc";
        String sort=input.get("sort");
        if(sort!=null) {
            var parts=sort.split(",",-1);
            if(parts.length>2||!sortFields.contains(parts[0])||(parts.length==2&&!Set.of("asc","desc").contains(parts[1])))throw ApiException.bad("Unsupported sort");
            order="e."+parts[0]+" "+(parts.length==2?parts[1]:"asc")+", e.id asc";
        }
        long n=count(c,f.where(),f.params());
        var items=query(c,f.where(),f.params(),order,p*s,s).stream().map(mapper).toList();
        return m("items",items,"page",p,"size",s,"totalElements",n,"totalPages",(n+s-1)/s);
    }
    private int integer(String v) {
        try {
            return Integer.parseInt(v);
        }
        catch(Exception e) {
            throw ApiException.bad("Invalid pagination");
        }
    }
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
