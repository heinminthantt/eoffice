# eOffice

Secure document review platform: a Laravel API backend with a Flutter app for tablet, iPad and Windows.

| Path | Stack | Docs |
|------|-------|------|
| `backend/` | Laravel, Vue, PostgreSQL, Redis, ClamAV (Docker Compose) | `backend/file-system.md`, `backend/.env.example` |
| `client/` | Flutter / Dart | `client/README.md` |

## Run locally

```bash
# Backend (app on http://localhost:8000)
cd backend
# create .env.docker using the variables listed in .env.example
docker compose up --build

# Client
cd client
flutter pub get
flutter run
```
