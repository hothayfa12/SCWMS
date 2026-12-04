# SCWMS

**Supply Chain & Warehouse Management System**

A cloud-based management system designed to streamline procurement,
warehouse operations, inventory, sales, and order fulfillment through
a unified, role-based platform.

## Technology Stack

- **Backend:** Java 21, Spring Boot 4.0.10, Spring Security, Spring Data JPA
- **Frontend:** Flutter Web & Dart
- **Databases:** MySQL 8.4 & MongoDB 8.0
- **Build Tool:** Maven
- **Infrastructure:** Docker & Docker Compose
- **Architecture:** Modular Monolith, Package by Feature
- **Version Control:** Git & GitHub

## Project Structure

```text
SCWMS/
├── backend/           # Spring Boot application
├── frontend/          # Flutter Web application 
├── database/          # Schema, seed, ERD and database scripts
├── compose.yml        # Local development services
├── .env.example       # Environment configuration template
├── .gitignore
└── README.md
```

## Prerequisites

- JDK 21 (Eclipse Temurin)
- IntelliJ IDEA
- Git
- Docker Desktop
- Flutter SDK 

## Getting Started

### 1. Clone the repository

```bash
git clone https://github.com/hothayfa12/SCWMS.git
cd SCWMS
```

### 2. Configure environment variables

Create a local `.env` file from the provided template:

```powershell
Copy-Item .env.example .env
```

Set your local database credentials inside `.env`.

### 3. Start the database services

```bash
docker compose up -d
docker compose ps
```

MySQL tables, seed data, and MongoDB collections are initialized
automatically when their database volumes are created for the first time.

### 4. Run the backend

Open the project in IntelliJ IDEA using JDK 21,
load the Maven project, and run `BackendApplication`.

Alternatively, on Windows:

```powershell
cd backend
.\mvnw.cmd spring-boot:run
```

## Local Services

| Service     | Address |
|-------------|---------|
| Spring Boot | http://localhost:8070 |
| phpMyAdmin  | http://localhost:8071 |
| Flutter Web | http://localhost:8072 |
| MySQL       | localhost:3306 |
| MongoDB     | localhost:27017 |
| Health Check | http://localhost:8070/actuator/health |

## Database Management

- `schema.sql` — Tables, relationships and constraints.
- `seed.sql` — Roles, permissions and reference data.
- `mongo-init.js` — MongoDB collections and indexes.
- `updates/` — Versioned database changes.

Each developer uses independent local databases with a shared schema.
Existing databases must receive new SQL updates manually.

## Development Workflow

- Create feature branches from the latest `main`.
- Follow the established project architecture.
- Commit meaningful, tested changes.
- Submit pull requests for review before merging.
- Never commit credentials or `.env` files.

## Security

Local development credentials must remain private.
Production databases and secrets are managed separately.

## Project Status

Backend foundation and database infrastructure initialized.

