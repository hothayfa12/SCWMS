package com.scwms.common.persistence;

import jakarta.persistence.*;
import org.springframework.stereotype.Repository;
import java.util.*;
import java.util.function.Function;
import static com.scwms.common.Api.*;
import com.scwms.common.ApiException;
@Repository("store")
public class StoreImpl implements Store {
    @PersistenceContext private EntityManager em;
    @Override public <T extends BaseEntity> T get(Class<T> c,Long id) {
        T t=em.find(c,id);
        if(t==null)throw ApiException.missing();
        return t;
    }
    @Override public <T extends BaseEntity> T lock(Class<T> c,Long id) {
        T t=em.find(c,id,LockModeType.PESSIMISTIC_WRITE);
        if(t==null)throw ApiException.missing();
        em.refresh(t,LockModeType.PESSIMISTIC_WRITE);
        return t;
    }
    @Override public <T extends BaseEntity> T add(T t) {
        em.persist(t);
        return t;
    }
    @Override public void flush() {
        em.flush();
    }
    @Override public void remove(BaseEntity t) {
        em.remove(t);
    }
    @Override public <T> List<T> query(Class<T> c,String where,Map<String,Object> params,String order,int offset,int limit) {
        var q=em.createQuery("select e from "+c.getSimpleName()+" e where "+where+" order by "+order,c);
        params.forEach(q::setParameter);
        if(offset>0)q.setFirstResult(offset);
        if(limit>0)q.setMaxResults(limit);
        return q.getResultList();
    }
    @Override public <T> List<T> all(Class<T> c,String where,Map<String,Object> params) {
        return query(c,where,params,"e.id asc",0,0);
    }
    @Override public <T> List<T> all(Class<T> c) {
        return all(c,"1=1",Map.of());
    }
    @Override public <T> Optional<T> first(Class<T> c,String where,Map<String,Object> params) {
        return query(c,where,params,"e.id asc",0,1).stream().findFirst();
    }
    @Override public <T> long count(Class<T> c,String where,Map<String,Object> params) {
        var q=em.createQuery("select count(e) from "+c.getSimpleName()+" e where "+where,Long.class);
        params.forEach(q::setParameter);
        return q.getSingleResult();
    }
    @Override public <T> Map<String,Object> page(Class<T> c,Filter f,Map<String,String> input,Set<String> sortFields,Function<T,?> mapper) {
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

}
