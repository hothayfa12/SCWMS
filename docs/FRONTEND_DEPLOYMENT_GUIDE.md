# SCWMS — Frontend Deployment Guide

## 1. Current Deployment Status
- **Local Production Build (`USE_FIXTURES=false`)**: **VERIFIED & READY** (`flutter build web --pwa-strategy=none --dart-define=API_BASE_URL=<BACKEND_URL>`).
- **Public Production URL**: **NOT YET DEPLOYED** — blocked pending a publicly accessible HTTPS backend URL from the backend team.

---

## 2. Environment Configuration (No Hardcoded Localhost)
`frontend/lib/core/config/app_config.dart` reads the API origin at compile time via `--dart-define`:
```powershell
flutter build web --release --pwa-strategy=none --dart-define=API_BASE_URL=https://api.your-scwms-domain.example
```
- `USE_FIXTURES` defaults to `false` and must NEVER be enabled in staging/production builds.
- Zero credentials, OAuth secrets, or database URIs exist in the frontend bundle.

---

## 3. Recommended Free / Low-Cost Static Hosting Options (Awaiting Team Approval)
1. **Cloudflare Pages (Recommended — Free Tier)**: Automatic GitHub CI/CD from `frontend/build/web`, global HTTPS CDN, SPA fallback support.
2. **Firebase Hosting (Free Spark Plan)**: Fast HTTPS CDN, simple `firebase.json` rewrite rules for Flutter Web hash/path routing.
3. **Netlify / Vercel (Free Hobby Tier)**: Direct GitHub integration with environment-based build commands.

---

## 4. Production Cross-Origin Checklist (Frontend + Backend Coordination)
Once the backend is publicly hosted over HTTPS:
1. Configure `FRONTEND_ORIGIN` on Spring Boot to match the exact HTTPS frontend origin.
2. Ensure backend session cookies use `Secure; HttpOnly; SameSite=None` (if frontend and backend are on different domains) or `SameSite=Lax` (if behind the same domain/reverse proxy).
3. Verify `GET /api/v1/auth/csrf`, `POST /api/v1/auth/login`, page reload `GET /api/v1/me`, and `POST /api/v1/auth/logout` from an incognito browser session.
