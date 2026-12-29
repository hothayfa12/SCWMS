# Multi-stage Dockerfile for SCWMS Flutter Web + Nginx reverse proxy
# Build same-origin (recommended with compose.prod.yml):
#   docker build -t scwms-frontend:1.0.0 ./frontend
# Build split-origin (external HTTPS API):
#   docker build --build-arg API_BASE_URL=https://api.example.com -t scwms-frontend:1.0.0 ./frontend

FROM ghcr.io/cirruslabs/flutter:3.29.1 AS build

WORKDIR /app

COPY pubspec.yaml pubspec.lock ./
RUN flutter pub get

COPY . .

# Empty default uses same-origin relative URLs (/api/v1/...) proxied by Nginx to backend:8070
ARG API_BASE_URL=
RUN flutter build web --release --no-pub --pwa-strategy=none \
    --dart-define=API_BASE_URL=${API_BASE_URL} \
    --dart-define=USE_FIXTURES=false

FROM nginx:1.27-alpine

COPY nginx.conf /etc/nginx/conf.d/default.conf
COPY --from=build /app/build/web /usr/share/nginx/html

EXPOSE 80

HEALTHCHECK --interval=30s --timeout=5s --start-period=10s --retries=3 \
    CMD wget -qO- http://127.0.0.1/index.html >/dev/null 2>&1 || exit 1
