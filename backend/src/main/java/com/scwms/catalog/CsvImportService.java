package com.scwms.catalog;

import org.springframework.web.multipart.MultipartFile;
import java.util.Map;

/** Contract for CsvImportService; implemented by Spring-managed CsvImportServiceImpl. */
public interface CsvImportService {
    byte[] template();

    Map<String,Object> preview(MultipartFile file);

    Map<String,Object> importFile(MultipartFile file);

}
