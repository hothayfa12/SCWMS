package com.scwms.integration;

import com.scwms.integration.currency.CurrencyService;
import com.scwms.integration.email.entity.EmailDispatch;
import com.scwms.procurement.entity.PurchaseOrder;
import com.scwms.common.domain.Role;
import com.scwms.common.persistence.Store;
import com.scwms.common.persistence.Store.Filter;
import com.scwms.security.Actor;
import org.springframework.web.bind.annotation.*;
import org.springframework.transaction.annotation.Transactional;
import java.util.*;
import static com.scwms.common.Api.*;
@RestController @RequestMapping("/api/v1")
public class IntegrationController {
    private final CurrencyService fx;
    private final Actor actor;
    private final Store db;
    public IntegrationController(CurrencyService fx,Actor actor,Store db) {
        this.fx=fx;
        this.actor=actor;
        this.db=db;
    }
    @GetMapping("/exchange-rates") public Map<String,Object> rates(@RequestParam String base,@RequestParam String quote) {
        actor.require(Role.ADMIN,Role.PO);
        return fx.rate(base,quote);
    }
    @GetMapping("/purchase-orders/{id}/correspondence") @Transactional(readOnly=true) public Map<String,Object> correspondence(@PathVariable String id,@RequestParam Map<String,String> q) {
        actor.require(Role.ADMIN,Role.PO);
        var order=db.get(PurchaseOrder.class,key(id));
        actor.warehouse(order.warehouseId());
        return db.page(EmailDispatch.class,new Filter().eq("orderId",order.id()),q,Set.of("createdAt","sentAt","status"),x->m("id",id(x.id()),"orderId",id(x.orderId()),"supplierId",id(x.supplierId()),"subject",x.subject(),"content",x.content(),"recipient",x.recipient(),"status",x.status(),"messageId",x.messageId(),"threadId",x.threadId(),"sentAt",x.sentAt(),"createdAt",x.createdAt()));
    }
}
