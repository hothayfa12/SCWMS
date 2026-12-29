# SCWMS — Local Deployment & Startup Guide (Windows PowerShell)

## Prerequisites
- **Docker Desktop** (running, WSL2 engine)
- **Java 21 JDK** (`java -version`)
- **Flutter SDK 3.x / Dart 3.7+** (`flutter --version`)
- **Python 3** (for serving the production `build/web` static bundle locally)

---

## Step 1: Start Isolated Local Databases (MySQL 8.4 + MongoDB 8.0)

Ensure a local gitignored `.env` exists at the repository root (`SCWMS/.env`, copied from `.env.example`) with your local Docker credentials and `FRONTEND_ORIGIN=http://localhost:8072`.

```powershell
cd SCWMS
docker compose up -d mysql mongodb
docker ps --format "table {{.Names}}\t{{.Status}}\t{{.Ports}}"
```

---

## Step 2: Run Backend Tests & Start Spring Boot (`http://localhost:8070`)

```powershell
cd backend
.\mvnw.cmd test
.\mvnw.cmd spring-boot:run
```

Verify health:
```powershell
Invoke-RestMethod -Uri "http://localhost:8070/actuator/health"
```
Expected: `status: UP`.

---

## Step 3: Build & Serve Flutter Web in Real API Mode (`http://localhost:8072`)

```powershell
cd frontend
flutter pub get
dart analyze lib test
flutter test
flutter build web --pwa-strategy=none --dart-define=API_BASE_URL=http://localhost:8070
python -m http.server 8072 --bind 127.0.0.1 --directory build\web
```

Open **`http://localhost:8072/#/login`** in Chrome/Edge.
