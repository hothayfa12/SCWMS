package com.scwms.report;

import org.apache.commons.csv.*;
import org.springframework.stereotype.Component;
import java.io.*;
import java.util.*;
import java.nio.charset.StandardCharsets;
@Component("csvExport")
public class CsvExportImpl implements CsvExport {
    @Override public byte[] export(String type,List<Map<String,Object>> rows) {
        List<String> columns=switch(type) {
            case "inventory"->List.of("warehouseName","sku","productName","unit","usablePhysical","reserved","available","incoming","damaged","stockStatus");
            case "procurement"->List.of("orderNumber","supplier","warehouse","orderDate","expectedArrival","status","paymentStatus","currency","total");
            case "sales"->List.of("orderNumber","customer","warehouse","createdAt","deliveredAt","status","currency","total");
            default->throw new IllegalArgumentException("Report type");
        }
        ;
        try {
            var out=new StringWriter();
            try(var csv=new CSVPrinter(out,CSVFormat.DEFAULT)) {
                csv.printRecord(columns);
                for(var row:rows)csv.printRecord(columns.stream().map(c->safe(row.get(c))).toList());
            }
            return out.toString().getBytes(StandardCharsets.UTF_8);
        }
        catch(IOException e) {
            throw new UncheckedIOException(e);
        }
    }
    private String safe(Object o) {
        if(o instanceof Map<?,?> map)o=map.get("name");
        String s=Objects.toString(o,"");
        String stripped=s.stripLeading();
        if(!stripped.isEmpty()&&"=+-@".indexOf(stripped.charAt(0))>=0||s.startsWith("\t")||s.startsWith("\r")||s.startsWith("\n"))return "'"+s;
        return s;
    }
}
