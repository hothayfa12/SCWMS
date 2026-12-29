## 1. Compatibility goals

The package-by-feature modular monolith and existing layered design are retained. Existing controller routes, request/response field names, domain entities, SQL mappings, repository interfaces, inventory transactions, scheduling intervals, authorization checks, profiles, application configuration, Maven dependencies and Dockerfile are unchanged except for the additive CSV template and preview endpoints and the CSV-specific improvements described below. Existing Spring bean names are explicitly retained on the implementations. The Maven wrapper properties file was normalized to LF and given a final newline to allow the Unix wrapper to read its distribution URL; the Maven version is unchanged.

## 2. CSV import and export

### Import API

- `POST /api/v1/products/import` accepts `multipart/form-data`, part name `file`, as before.
- Procurement Officer (`PO`) authorization and session/CSRF security remain in place.
- Required headers: `sku,name,categoryId,unitId,salePrice,status`.
- Optional headers: `currency,lowStockThreshold,description`.
- Existing create-only behavior, validation rules, 1,000-row limit, 2 MB file limit, and individual SQL transactions via `CatalogService.save` remain in place. Valid rows are committed independently; rejected rows do not roll back successful rows.
- The parser now skips an optional UTF-8 BOM, stops reading at the first row beyond the limit, and maps malformed CSV parsing failures to the existing validation-error contract. Parsing and header checks finish before any product is saved.
- The existing JSON response remains `importedCount`, `rejectedCount`, and `errors` (each row error retains `row`, `code`, and `message`). As before, row numbers are logical CSV record numbers plus the header, not physical line numbers for records containing embedded line breaks.

### Template API (new, additive)

`GET /api/v1/products/import/template` returns an empty CSV template as `text/csv;charset=UTF-8`, with attachment filename `products-import-template.csv`. Access is restricted to the same `PO` role as the import operation. Existing UI clients need no change; the frontend may optionally expose a download button.

```csv
sku,name,categoryId,unitId,salePrice,currency,lowStockThreshold,status,description
```

Valid category and unit IDs must be obtained from the existing catalog endpoints or the target database. A sample with intentional bad rows already exists in the repository at `database/samples/products-import-sample.csv`.

### Preview and confirmation (added December 29, 2026)

`POST /api/v1/products/import/preview` accepts the same multipart field `file` and uses the same PO authorization, file size, row limit, header and BOM handling as the actual import. It invokes `CatalogService.validateNewProduct`, a read-only transactional operation on the existing service contract. The shared `applyProductFields` helper preserves the existing product create/update validation. Existing SKUs are checked using the database; valid rows with repeated trimmed, case-normalized SKUs within the upload are also identified. A rejected row does not reserve a SKU. No products, audit records or MongoDB import-history records are written by preview.

Example response (illustrative):

```json
{
  "totalCount": 2,
  "validCount": 1,
  "rejectedCount": 1,
  "rows": [
    {"row": 2, "sku": "ELC-101", "name": "USB Cable", "categoryId": "1", "unitId": "1", "salePrice": "5.50", "status": "ACTIVE", "currency": null, "lowStockThreshold": null, "description": null, "valid": true},
    {"row": 3, "sku": "ELC-101", "name": "Duplicate", "categoryId": "1", "unitId": "1", "salePrice": "5.50", "status": "ACTIVE", "currency": null, "lowStockThreshold": null, "description": null, "valid": false}
  ],
  "errors": [{"row": 3, "code": "DUPLICATE_SKU", "message": "Duplicate SKU inside CSV file"}]
}
```

All row fields other than `row` and `valid` are raw CSV strings or null for missing/blank fields. A null optional currency means USD by default and a null low-stock threshold means zero at save time. Row numbers identify logical records, not physical lines if the CSV contains blank lines or multiline quoted values. The response is HTTP 200 for a parsed file even if some or all rows are rejected. File-level errors use the existing error envelope (400 for invalid/missing CSV, 413 for upload limit); auth and infrastructure errors are not successful previews.

**Frontend integration:** Download the template if needed, select the UTF-8 CSV, retain its bytes, and post it to `/api/v1/products/import/preview` with `multipart/form-data` part `file`, the session cookie and `X-CSRF-TOKEN`. Allow the browser's multipart encoder to set the boundary. Display `rows`, counts and row errors (match by `row`), with Confirm disabled when `validCount` is zero. If the selected file changes, invalidate the preview. Cancel simply discards the selected file and preview. Confirm resends the original complete file to `POST /api/v1/products/import`. Display the actual `importedCount`, `rejectedCount` and `errors` from that response; refresh the product list. The actual import revalidates each row and keeps partial success, independent SQL transactions and best-effort MongoDB history. No preview token or server-side staging is introduced. The existing direct import remains callable for compatibility, so confirmation is enforced by the frontend workflow, not by the backend. Preview results are advisory: concurrent changes and database collation rules may produce different final outcomes. Do not automatically retry an interrupted or ambiguous import.

### MongoDB import history (new)

`CsvImportServiceImpl` depends on the `ImportJobHistory` interface. `MongoImportJobHistory` implements it via `MongoTemplate` and writes to the existing `product_import_jobs` collection. The document shape was checked against the repository's `database/mongo-init.js` validator:

```json
{
  "fileName": "products.csv",
  "uploadedBy": 2,
  "mode": "CREATE_ONLY",
  "status": "COMPLETED_WITH_ERRORS",
  "totals": {"rows": 3, "created": 1, "updated": 0, "failed": 2},
  "errors": [
    {"row": 3, "message": "Duplicate SKU or invalid reference"},
    {"row": 4, "message": "Invalid decimal value"}
  ],
  "startedAt": "<BSON Date>",
  "finishedAt": "<BSON Date>"
}
```

Illustrative shape only: error details in a real document correspond to all rejected records (up to the schema limit of 1,000). `uploadedBy` is a BSON long; counters and error row numbers are BSON integers, and timestamps are BSON dates. Error codes remain in the API response but are omitted from MongoDB error subdocuments to conform to the existing schema. Only the sanitized basename and summary are retained; the uploaded file is not stored. No new collection, schema, SQL table, configuration variable or migration is required if the current database already has the repository schema.

One summary is written after each authorized import attempt reaching the service. It uses `COMPLETED`, `COMPLETED_WITH_ERRORS`, or `FAILED`. For invalid files that cannot be parsed, row 1 represents the file/header error and totals are zero because no product rows were processed. For an unexpected interruption after parsing, `FAILED` totals count all rows not successfully imported (including any not attempted); the SQL outcome must be reviewed before retrying. Uploads rejected by Spring's multipart limit or security before the service runs are not recorded. No history-read endpoint or new import modes were added. The new history write is best-effort and outside the per-row SQL transaction: failure is logged without changing the original API result or rolling back already committed products. This design does not guarantee a history document if MongoDB is unavailable or the process stops before the final write. The backend now uses four of the five existing MongoDB collections; `exchange_rate_snapshots` remains reserved.

### Export API (unchanged)

- `GET /api/v1/reports/inventory/export`
- `GET /api/v1/reports/procurement/export`
- `GET /api/v1/reports/sales/export`
- The existing `?format=csv` option remains available on report routes.

`ReportService` applies existing authorization, warehouse scope and filters. `CsvExportImpl` implements the unchanged CSV serialization behavior, including UTF-8, the existing report columns and spreadsheet formula-prefix protection.

## 3. Service contracts and implementations

All 20 existing `@Service` classes now implement service contracts. Five additional existing collaborators (`GmailGateway`, `CsvExport`, `Store`, `References`, `Actor`) were also split into contracts and implementations, so dependency injection uses abstractions across the important service and persistence boundaries. The new `ImportJobHistory` port and its MongoDB adapter form the 26th pair.

The existing names and packages are retained as interface names. Each existing implementation is named `<OriginalName>Impl` and remains within the same feature package. The new history adapter is `MongoImportJobHistory`. Spring annotations such as `@Service`, `@Component`, `@Repository`, `@Transactional`, `@Scheduled`, `@Value` and `@PersistenceContext` remain on the concrete implementations (where applicable). Constructor injection points keep the contract type, and existing controllers continue to use the same service names. Public nested records, enums, constants and existing static utility methods remain available under their original enclosing names, avoiding changes to API DTOs and existing call sites.

Example:

```text
CatalogController -> CatalogService (interface)
                        ^
                        | implements
                  CatalogServiceImpl -> Store (interface)
                                            ^
                                            | implements
                                         StoreImpl -> EntityManager
```

This demonstrates Dependency Injection, Inversion of Control, abstraction and the Dependency Inversion Principle at the dependency boundaries. It is still a layered modular monolith, not a claim that the entire project is framework-independent Clean Architecture. The implementations still legitimately depend on Spring and persistence libraries.

## 4. Testing

The existing 121 `@Test` methods are retained. Nine existing test classes needed only constructor references/import changes to instantiate the new implementations; their original assertions were not modified. Five new classes add 25 test methods:

| Class | Tests | Coverage |
|---|---:|---|
| CsvImportServiceTest | 14 | Valid/partial imports, BOM, optional fields, malformed files, row limit, authorization, history failure, template, safe file name |
| MongoImportJobHistoryTest | 1 | Mongo document shape, numeric and date types |
| CsvExportTest | 5 | Column order, Unicode, escaping, named references, formula injection, invalid type |
| CsvApiTest | 4 | Multipart response, template attachment, forbidden error, report export route and filter forwarding |
| CsvIntegrationTest | 1 | Opt-in isolated MySQL/MongoDB import, real per-row transactions, validator-compatible history, injected service proxy, procurement export and cleanup |

December 28 subtotal: **146 test methods across 21 test classes**. On December 29, 13 more test methods were added: 7 in `CsvImportServiceTest`, 2 in `CsvApiTest`, and 4 in the new `CatalogPreviewValidationTest`. The existing opt-in `CsvIntegrationTest` was extended to assert zero product, audit and history writes before confirmation. Current total: **159 test methods across 22 test classes**. The previous report's passing results refer only to the December 24 baseline.

### Verification performed in the editing environment

- Java 21 compiler syntax parsing: all 161 Java source files (including the existing standalone script) parsed successfully.
- The existing independent `CoreCheck` program compiled and passed all 16 assertions.
- Structural comparison with the uploaded baseline: all 169 method/constructor bodies and their existing method annotations, 12 nested type declarations and 92 fields in the 24 non-CSV-import refactored classes were preserved. The CSV import class was intentionally enhanced.
- Partial Java type-check of the 26 interface contracts and 15 implementations succeeded using the archived compiled project entities/DTOs and temporary minimal external API stubs. This was not a full dependency-backed build; these stubs and the archived compiled output are not included in the delivered source archive.
- Full Maven compilation/JUnit execution could not be performed: Maven is not installed in the editing environment and the wrapper could not download Maven from Maven Central. No database, Gmail or Docker test was executed here. Do not treat these tests as passed until the actual build runs. On December 29, Java 21 syntax parsing passed for all 162 Java source files and the standalone CoreCheck passed all 16 assertions again. An exact source comparison confirmed the original CatalogServiceImpl.save rules are unchanged after extracting the shared validation helper. Maven wrapper execution was attempted again, but downloading Maven 3.9.12 from Maven Central failed. Full compilation and JUnit/integration execution remain pending.

### Run on the existing Windows development machine

From the `backend` directory:

```powershell
.\mvnw.cmd clean test
```

CSV-focused tests without databases:

```powershell
.\mvnw.cmd test "-Dtest=CsvImportServiceTest,CatalogPreviewValidationTest,MongoImportJobHistoryTest,CsvExportTest,CsvApiTest"
```

After starting the existing isolated `scwms-test` MySQL and MongoDB containers with the current schema and demo data (from `backend`):

```powershell
docker compose --env-file ../.env.test -f ../compose.yml -p scwms-test up -d mysql mongodb
.\mvnw.cmd test "-Dspring.profiles.active=local" "-Dscwms.integration.tests=true"
```

The new CSV integration test uses the same existing local test database credentials and disables scheduled tasks, real Gmail, notifications and admin bootstrap. Do not run it against live cloud databases. The existing dedicated live Gmail test remains separate and opt-in.

### Deployment and handoff

No frontend or database changes are necessary for existing APIs. The frontend can wire the template, preview and existing import endpoints using the confirmation workflow described above; the backend does not add a frontend UI. Once the real build and tests pass, update the joint report's MongoDB collection usage from 3/5 to 4/5, document the service abstractions, and include the newly measured test results. No GitHub push, merge or production change was performed by this editing task.
