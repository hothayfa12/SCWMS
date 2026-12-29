# SCWMS â€” Backend Finalization Report

> **December 28 follow-up:** This report records the verified December 24 baseline. For the subsequent CSV enhancements and service-interface refactoring, see [CSV_AND_SERVICE_ABSTRACTIONS.md](CSV_AND_SERVICE_ABSTRACTIONS.md). Its new tests are not included in the historical passing results below.

**Project:** Enterprise Supply Chain & Warehouse Management System (SCWMS)
**Component:** Backend
**Date:** December 24, 2026
**Status:** Backend implementation and verification completed; final integration and deployment pending.

## 1. Technology Stack

| Technology | Purpose |
|---|---|
| Java 21 | Backend programming language |
| Spring Boot 4.0.10 | Application framework |
| Spring MVC | REST API development |
| Spring Security | Authentication and authorization |
| Spring Data JPA / Hibernate | Relational database persistence |
| TiDB Cloud | Cloud relational database |
| MongoDB Atlas | Document-based data storage |
| Gmail API / OAuth 2.0 | Email integration |
| Maven | Dependency management and application builds |
| Docker | Containerization and isolated testing |
| JUnit, Mockito and MockMvc | Automated testing |

## 2. Completed Backend Improvements

### 2.1 Employee and Warehouse Validation

- Active Warehouse Officers must have at least one assigned warehouse when created, updated, or assigned.
- Warehouse assignments are validated before persistence.
- Invalid assignments are rejected by the backend.

### 2.2 Optimistic Concurrency Control

The `expectedVersion` field is now mandatory when updating:

- Products
- Suppliers
- Customers
- Warehouses

Missing versions return HTTP 400. Outdated versions return HTTP 409 Conflict, preventing silent overwrites of concurrent changes.

### 2.3 User Preferences

The backend supports three user settings:

1. Application theme.
2. Number of rows per page.
3. Email notifications.

Preferences are stored in the MongoDB `user_preferences` collection.

API endpoints:

- `GET /api/v1/me/preferences`
- `PUT /api/v1/me/preferences`

The `emailNotifications` field accepts both `true` and `false`.

### 2.4 Business Lifecycle Tracking

Additional lifecycle information is now recorded for:

- Purchase order submission, approval, rejection, receipt and cancellation.
- Sales order cancellation.
- Employee last login.
- Warehouse assignment responsibility.

These improvements use existing relational database fields and improve operational traceability.

## 3. Gmail API Integration

The backend integrates with Gmail API using OAuth 2.0 authentication.

Two email workflows are supported:

### 3.1 Supplier Correspondence

- Purchase order email dispatch.
- Scheduled email processing.
- Email delivery status tracking.
- Gmail message and thread identifiers.
- Correspondence synchronization with MongoDB.

### 3.2 Employee Email Notifications

Employee notifications are generated for:

| Event | Description |
|---|---|
| Purchase Approval | A purchase order has been approved. |
| Low Stock | Available stock crosses the configured low-stock threshold. |
| Delivery Overdue | An outstanding purchase order exceeds its expected arrival date. |

The notification service includes:

- User preference verification.
- Recipient eligibility and warehouse access checks.
- Duplicate prevention using unique event keys.
- Notification persistence in MongoDB.
- Email delivery status tracking.
- Post-commit processing for transaction-related notifications.
- Scheduled overdue delivery checks.

A live Gmail test successfully delivered an email, recorded its delivery status and provider message ID in MongoDB, and verified duplicate prevention.

Supplier correspondence and employee notifications use the same Gmail integration but maintain separate processing workflows.

## 4. Spring Boot Framework Features

| Feature | Application and Purpose |
|---|---|
| Dependency Injection | Connects controllers, services and persistence components while reducing coupling. |
| Spring MVC | Provides REST endpoints and HTTP request handling. |
| Spring Security | Implements session-based authentication, role-based access control, CSRF protection and CORS configuration. |
| Spring Data JPA | Manages relational persistence and entity relationships. |
| Hibernate | Provides ORM, schema validation and entity version management. |
| MongoTemplate | Manages user preferences, notifications and email correspondence. |
| Bean Validation | Validates incoming request data. |
| Transaction Management | Maintains consistency during inventory, purchasing, sales and reservation operations. |
| Database Locking | Protects sensitive operations against concurrent updates. |
| Scheduling | Processes email queues, correspondence synchronization and overdue delivery notifications. |
| Spring Profiles | Separates local, cloud and production configurations. |
| Externalized Configuration | Keeps environment-specific settings and credentials outside the source code. |
| RestClient | Communicates with external Gmail and exchange-rate APIs. |
| Spring Boot Actuator | Provides application health and information endpoints. |
| Spring Boot Testing | Supports unit, API, security and integration testing. |

## 5. Automated Testing

The backend test suite was expanded from 9 to 121 tests across 16 test source files.

### 5.1 Test Distribution

| Test Class | Tests |
|---|---:|
| BackendApplicationTests | 1 |
| ApiTest | 4 |
| StockRulesTest | 4 |
| PreferencesServiceTest | 10 |
| EmployeeNotificationServiceTest | 11 |
| EmployeeServiceTest | 8 |
| ExpectedVersionTest | 8 |
| ActorTest | 12 |
| InventoryServiceTest | 12 |
| SalesServiceTest | 6 |
| RestApiTest | 12 |
| SecurityApiTest | 12 |
| IdempotencyServiceTest | 6 |
| DatabaseConcurrencyTest | 4 |
| BusinessLifecycleTest | 10 |
| LiveNotificationTest | 1 |
| **Total** | **121** |

### 5.2 Test Coverage

The tests cover:

- Authentication and role-based permissions.
- API validation and HTTP responses.
- Employee warehouse assignments.
- Mandatory version validation.
- User preferences.
- Notification eligibility and duplicate prevention.
- Inventory calculations and stock movements.
- Stock reservations and cancellation.
- Purchase order lifecycle operations.
- Sales and shipment operations.
- Transaction rollback.
- Database locking and concurrent updates.
- Idempotency.
- Cloud database connectivity.
- Live Gmail delivery.

### 5.3 Test Results

| Execution | Passed | Skipped | Failures | Errors |
|---|---:|---:|---:|---:|
| Default test suite | 105 | 16 | 0 | 0 |
| Local integration suite | 120 | 1 | 0 | 0 |
| Dedicated live email test | 1 | 0 | 0 | 0 |
| Final cloud connectivity test | 1 | 0 | 0 | 0 |

All 121 distinct tests passed across their respective execution modes. Integration and live email tests are opt-in and are intentionally excluded from the default test execution.

Local integration and concurrency testing used isolated MySQL and MongoDB Docker containers.

Scheduled tasks are disabled during application-context tests to prevent unintended background operations.

### 5.4 Running the Tests

Default tests:

```bash
mvn clean test
```

Local integration tests, with the required isolated databases and test fixtures running:

```bash
mvn test -Dscwms.integration.tests=true -Dspring.profiles.active=local
```

Cloud connectivity verification:

```bash
mvn test -Dspring.profiles.active=cloud -Dscwms.integration.tests=true -Dtest=BackendApplicationTests
```

The dedicated live email test requires valid Gmail credentials, an isolated test database and an explicitly configured test recipient.

## 6. Cloud Database Verification

Final verification was completed on December 24, 2026.

### 6.1 TiDB Cloud

- Cloud database connection established successfully.
- Database: `scwms_v2`.
- TLS connection with server identity verification.
- TiDB Hibernate dialect initialized successfully.
- Hibernate schema validation completed.
- SQL connectivity and employee table read verified.

### 6.2 MongoDB Atlas

- Cloud replica set connection established successfully.
- Primary and secondary servers discovered.
- MongoDB ping completed successfully.
- Read access to `user_preferences` verified.

### 6.3 Final Verification Result

```text
SQL connection verified successfully.
MongoDB connection verified successfully.

Tests run: 1
Failures: 0
Errors: 0
Skipped: 0

BUILD SUCCESS
```

The verification was performed with Gmail, employee notifications, scheduled tasks and administrator bootstrapping disabled.

This confirms cloud connectivity, read access and relational schema compatibility. Full cloud business workflows remain part of the final end-to-end verification.

## 7. Docker Configuration

### 7.1 Backend Dockerfile

The backend uses a multi-stage Dockerfile:

- Maven and Java 21 for dependency resolution, testing and application packaging.
- Java 21 JRE for application execution.
- A non-root runtime user.
- Application port `8070`.
- Automated default tests during image construction.

A `.dockerignore` file excludes unnecessary build artifacts, IDE files, logs and environment files.

### 7.2 Local Database Environment

The existing root `compose.yml` provides:

- MySQL 8.4.
- MongoDB 8.0.
- phpMyAdmin.
- Persistent database volumes.
- Database initialization scripts.

This configuration is intended for local development and testing, not production deployment.

### 7.3 Proposed Production Architecture

Production deployment should use:

- A Flutter Web frontend container.
- A Spring Boot backend container.
- Nginx or an equivalent reverse proxy.
- TiDB Cloud.
- MongoDB Atlas.
- Gmail API.
- HTTPS.

A separate `compose.prod.yml` should manage the application containers.

The recommended approach is a single public HTTPS origin, with API requests forwarded internally to the backend. This simplifies browser session and cookie handling.

Final Docker image construction and production deployment remain pending frontend integration.

## 8. Environment Configuration

The root `.env.example` documents the environment variables required by the application.

| Configuration | Variables |
|---|---|
| Spring profiles | `SPRING_PROFILES_ACTIVE` |
| SQL connection | `MYSQL_URL`, `MYSQL_USER`, `MYSQL_PASSWORD` |
| Local MySQL | `MYSQL_DATABASE`, `MYSQL_ROOT_PASSWORD` |
| MongoDB Atlas | `MONGO_URI` |
| Local MongoDB | `MONGO_HOST`, `MONGO_PORT`, `MONGO_DATABASE`, `MONGO_USERNAME`, `MONGO_PASSWORD`, `MONGO_AUTH_DB` |
| Application security | `FRONTEND_ORIGIN`, `SWAGGER_ENABLED`, `SESSION_SECURE`, `SESSION_SAME_SITE` |
| Administrator bootstrap | `ADMIN_EMAIL`, `ADMIN_PASSWORD` |
| Gmail integration | `GMAIL_ENABLED`, `GMAIL_CLIENT_ID`, `GMAIL_CLIENT_SECRET`, `GMAIL_REFRESH_TOKEN`, `GMAIL_SENDER` |
| Employee notifications | `NOTIFICATIONS_ENABLED` |
| Background tasks | `SCHEDULING_ENABLED` |
| Exchange rates | `FX_URL` |

### Recommended Production Settings

For the proposed same-origin HTTPS deployment:

```properties
SPRING_PROFILES_ACTIVE=cloud,prod
FRONTEND_ORIGIN=https://your-domain.example
SWAGGER_ENABLED=false
SESSION_SECURE=true
SESSION_SAME_SITE=lax
GMAIL_ENABLED=true
NOTIFICATIONS_ENABLED=true
SCHEDULING_ENABLED=true
ADMIN_EMAIL=
ADMIN_PASSWORD=
```

Valid database and Gmail credentials must be configured separately.

Employee notifications should only be enabled after verifying recipient email addresses and existing notification preferences.

The actual `.env` file must never be committed to GitHub or included in project documentation. Credentials must be transferred securely and rotated if exposed.

## 9. Known Limitations and Pending Verification

- The latest backend Dockerfile has not yet been verified through a complete Docker image build.
- Production HTTPS, reverse proxy, CORS and session behavior require verification after deployment.
- Cloud connectivity has been verified, but full cloud business workflows require end-to-end testing.
- Employee notifications do not currently provide a complete automatic retry mechanism for failed or uncertain deliveries.
- The live email test verifies the delivery mechanism; all three business notification triggers still require individual end-to-end verification.
- Database concurrency tests verify selected locking, versioning, rollback and idempotency mechanisms, rather than every possible concurrent business workflow.
- Existing employee warehouse assignments and notification preferences should be reviewed before production activation.
- Gmail OAuth credentials must remain valid. Refresh token expiration depends on the OAuth application configuration.
- GitHub Actions CI has been deferred and is not currently configured.
- Automated test success does not represent complete code coverage or guarantee the absence of defects.

## 10. Conclusion

The requested backend improvements have been implemented, including employee validation, mandatory version checks, email notification preferences, Gmail integration and expanded automated testing.

All 121 distinct tests passed across the applicable execution modes. Connectivity to TiDB Cloud and MongoDB Atlas has also been verified successfully.

The backend is prepared for final frontend integration, Docker packaging and cloud deployment.

The remaining project work consists of frontend integration, production configuration, public deployment, end-to-end verification and final delivery.


## 11. Frontend Integration and Deployment Checklist

### 11.1 Frontend Integration

- Restore the **Email Notifications** toggle on the user settings page and connect it to `GET/PUT /api/v1/me/preferences`.
- Ensure `expectedVersion` is included when updating products, suppliers, customers and warehouses.
- Require at least one warehouse assignment for active Warehouse Officers.
- Handle validation errors and version conflicts appropriately.

### 11.2 Docker and Deployment

- Create `frontend/Dockerfile` and `frontend/.dockerignore`.
- Configure Nginx to serve Flutter Web and proxy API requests to the Spring Boot backend.
- Create `compose.prod.yml` for the frontend and backend containers using TiDB Cloud and MongoDB Atlas.
- Preserve the existing `compose.yml` for local development and testing.
- Configure the API base URL, CORS, session cookies, CSRF handling, HTTPS and production environment variables.
- Configure database network access for the deployment server.
- Build and version Docker images.
- Deploy the containers and provide a public application URL.

### 11.3 Final Verification and Delivery

- Perform end-to-end testing on desktop and mobile browsers.
- Verify authentication, permissions, inventory, purchasing, sales, shipments and user preferences.
- Verify supplier email delivery and all three employee notification events.
- Verify that disabling email notifications prevents employee notification emails.
- Update the root `README.md` with setup, configuration and deployment instructions.
- Prepare and tag the final project release.
