# Docker: development stack and how the apps connect

> **Status on 2026-12-02:** this guide and the files it describes are **uncommitted** work from 2026-12-01: `compose.yaml`, `.env.docker.example`, `scripts/docker/init-env.sh` and this file are untracked; `docker-compose.dev.yml`, `.dockerignore` and `backend/config/settings/development.py` are modified but not committed. The committed `docker-compose.dev.yml` at `HEAD` differs. The stack was verified by the session that built it (backend tests on the Docker PostgreSQL, mobile role walk, Playwright via the Vite proxy); **this documentation audit did not start any container**.

One Docker environment runs the backend and its supporting services. The React
web app, the Android app and the iOS app all talk to that same backend.

| Piece | Where it runs | File |
|---|---|---|
| Django API (runserver, `DEBUG=True`) | container `hms-backend-dev` | `backend/Dockerfile` (target `runtime`) |
| PostgreSQL 16 | container `hms-postgres-dev`, volume `hms-dev_postgres_dev_data` | `docker-compose.dev.yml` |
| Redis 7 (Celery broker) | container `hms-redis-dev` | `docker-compose.dev.yml` |
| Celery worker + beat (optional) | `--profile workers` | `docker-compose.dev.yml` |
| React web (Vite, hot reload) | natively on your Mac | `vite.config.js` proxies `/api` to the backend |
| Flutter Android / iOS | natively (emulator, simulator, phone) | `--dart-define=API_ORIGIN=…` |

`compose.yaml` only includes `docker-compose.dev.yml`, so plain `docker compose …`
in the repo root always means the **development** stack. Production is a
separate file with its own env (see [Production](#production)).

The dev stack holds **synthetic data only**. Never restore a real database dump,
`backend/db.sqlite3` or patient media into it.

---

## First start

Requirements: Docker with Compose v2.24+ (on this Mac: `colima start`).

```bash
scripts/docker/init-env.sh        # once: writes .env.docker with random dev secrets
docker compose up --build         # build, migrate, then serve on http://127.0.0.1:8000
```

The backend container waits for PostgreSQL, runs `migrate`, loads the ICD-10
seed and `collectstatic`, then starts runserver. The first start applies every
migration (about 30 s). Check it:

```bash
curl http://127.0.0.1:8000/health/ready/   # {"status": "ready", "checks": {"database": "healthy", ...}}
```

Load the synthetic demo hospital (14 staff logins across 12 roles, one portal
patient; the command refuses to run unless `DEBUG=True`):

```bash
docker compose exec backend python manage.py seed_demo --password='<at least 10 characters>'
```

Staff then sign in as `demo.admin`, `demo.doctor1`, `demo.nurse`, … and the
patient as `demo.patient@example.test`. OTP codes and e-mails are printed in
`docker compose logs backend`; nothing is sent by SMS, WhatsApp or e-mail.

**Port 8000 already in use?** (a native `runserver`, another session) Pick
another host port; every command below accepts it:

```bash
HMS_DEV_BACKEND_PORT=8210 docker compose up -d --build
```

---

## Everyday commands

| Command | What it does | Data |
|---|---|---|
| `docker compose up --build` | Build and start in the foreground (Ctrl-C stops) | Safe |
| `docker compose up -d --build` | Same, in the background | Safe |
| `docker compose ps` | Containers and health | Safe |
| `docker compose logs -f` / `logs -f backend` | Follow logs | Safe |
| `docker compose restart` / `restart backend` | Restart containers | Safe |
| `docker compose stop` | Stop, keep containers | Safe |
| `docker compose down` | Remove containers and network; **volumes stay** | Safe: database kept |
| `docker compose watch` | Sync edits in `backend/` into the running container (runserver reloads) | Safe |
| `docker compose exec backend python manage.py <cmd>` | Run a management command | Depends on the command |
| `docker compose --profile workers up -d` | Also run the Celery worker and beat | Safe |
| `docker compose down -v` | **Deletes the database, Redis and media volumes** | **Destroys all dev data.** Only on purpose |
| `docker volume rm hms-dev_postgres_dev_data` | Deletes the dev database | **Destroys all dev data** |

The backend code is baked into the image (no bind mount, so the iCloud-synced
folder is never read live and `backend/db.sqlite3` is never visible to the
container). After editing code either run `docker compose watch`, or rebuild with
`docker compose up -d --build`. A change to `backend/requirements-lock.txt`
needs the rebuild.

Restart policy is `"no"` in development: after `colima stop`/reboot nothing
starts by itself. Production uses `unless-stopped`.

---

## Connecting the apps

The backend publishes **127.0.0.1:8000** by default (`HMS_DEV_BACKEND_PORT`
changes the port, `HMS_DEV_BIND` the address). Django's development
`ALLOWED_HOSTS` already contains `localhost`, `127.0.0.1` and `10.0.2.2`.

| Client | Backend address it uses | How |
|---|---|---|
| React web (Vite) | `http://localhost:5173` → proxy → `127.0.0.1:8000` | `npm run dev` (default target). Other port: `VITE_PROXY_TARGET=http://127.0.0.1:8210 npm run dev` |
| Android emulator | `http://10.0.2.2:8000` | the app's debug default; other port: `--dart-define=API_ORIGIN=http://10.0.2.2:8210` |
| iOS simulator | `http://localhost:8000` | the app's debug default; other port: `--dart-define=API_ORIGIN=http://localhost:8210` |
| Physical Android / iPhone (same Wi-Fi) | `http://<Mac LAN IP>:8000` | see below |
| Production | `https://<your domain>` | `--dart-define=APP_ENV=production --dart-define=API_ORIGIN=https://…` (release builds refuse `http://`) |

The web app keeps same-origin requests through the Vite proxy, so the
httpOnly auth cookies, CSRF checks and CORS rules work exactly as with a native
runserver. Dev CSRF trusts `localhost`/`127.0.0.1` ports 5173–5199, so run Vite
in that range. The mobile apps use bearer tokens and the `X-Hospital-ID`
header; hospital scoping is enforced by the server either way.

### Physical phone

1. Find the Mac's LAN address: `ipconfig getifaddr en0` (say `192.168.1.20`).
2. Add it to `.env.docker`: `DEV_EXTRA_ALLOWED_HOSTS=192.168.1.20`
3. Publish on all interfaces (the dev server has `DEBUG=True`; do this only on a
   network you trust, and switch back afterwards):
   ```bash
   HMS_DEV_BIND=0.0.0.0 docker compose up -d
   ```
4. Run the app: `flutter run --dart-define=API_ORIGIN=http://192.168.1.20:8000`

Debug builds allow plain `http://` to the local network (Android debug manifest
`usesCleartextTraffic`, iOS `NSAllowsLocalNetworking`). macOS may ask to allow
incoming connections for the Docker/colima process.

---

## Database: SQLite, PostgreSQL and safe migration

- **Native development is unchanged.** `config.settings.development` still uses
  `backend/db.sqlite3` unless `DATABASE_URL` is set. Only the Docker stack sets
  it (to `postgres://…@postgres:5432/hms_dev`), and it accepts only
  `postgres://`/`postgresql://` URLs.
- **Production and CI already use PostgreSQL 16** (`docker-compose.prod.yml`,
  `.github/workflows/ci.yml`), so the code is PostgreSQL-tested. The schema has
  no raw SQL, no `RunSQL` migrations and no SQLite- or PostgreSQL-only features.
  `select_for_update` (row locks) only takes effect on PostgreSQL; the
  concurrency tests in `security_tests.test_concurrency` need it.
- **No data is copied automatically.** The Docker database starts empty, is
  migrated, and is filled with `seed_demo`. Your SQLite file and its backups
  stay where they are.
- **If you ever need existing non-patient reference data** (departments,
  services, price lists) in PostgreSQL, export only those apps from a copy of
  the SQLite file and review the JSON before loading:
  ```bash
  # on a COPY of db.sqlite3, never the original
  python manage.py dumpdata hospital_services --indent 2 > services.json
  docker compose cp services.json backend:/tmp/ && docker compose exec backend python manage.py loaddata /tmp/services.json
  ```
  Never dump `patients`, `encounters`, `clinical`, `laboratory`, `billing`,
  `documents`, `audit` or any other app that holds patient records into a dev
  or test environment.

### Backend tests against the Docker PostgreSQL

The test runner creates and drops its own database (`test_hms_dev`); the dev
data in `hms_dev` is not touched. From `backend/` with your local venv:

```bash
PW=$(grep '^POSTGRES_PASSWORD=' ../.env.docker | cut -d= -f2)
TEST_DATABASE_URL="postgres://hms_dev:$PW@127.0.0.1:55432/hms_dev" \
DJANGO_SETTINGS_MODULE=config.settings.testing python manage.py test --noinput
```

PostgreSQL is published on `127.0.0.1:55432` (`HMS_DEV_POSTGRES_PORT`), loopback
only and off 5432 so it never collides with a PostgreSQL installed on the Mac.

### Lost or changed `.env.docker`

PostgreSQL keeps the password from the volume's first start. A new
`.env.docker` with a new password cannot log in to the old volume. Either put
the old password back, or (dev data only) delete the volume on purpose with
`docker compose down -v` and start again. `init-env.sh` never overwrites an
existing `.env.docker` for this reason.

---

## Celery

Development runs Celery tasks in-process (`CELERY_TASK_ALWAYS_EAGER=True`), so
no worker is needed. To exercise the real queue:

1. In `.env.docker` set `CELERY_TASK_ALWAYS_EAGER=False`.
2. `docker compose --profile workers up -d --build`

The worker consumes the same queues as production
(`config/test_celery_routes.py` checks both compose files). Beat schedules only
OTP and audit-log cleanup.

---

## What never enters an image

`.dockerignore` excludes, **at any depth**: `.env*` files, keys and
certificates, SQLite files and their backups, `*.dump`/`*.sql`/`*.bak`,
`media/` (patient documents, consultation audio), `logs/` and `*.log`,
virtualenvs and caches, `node_modules`, the Flutter app, test reports and docs.
Docker matches a bare pattern only at the context root, so every such pattern
is written `**/…`; keep it that way when adding entries.

Secrets reach containers only at run time from `.env.docker` (development) or
`.env.production` (production); both are git-ignored. Check an image with:

```bash
docker compose exec backend sh -c 'cd /app && find . \( -name ".env*" -o -name "*.sqlite3*" -o -name "*.log" \) | head'
```

---

## Security notes

- Containers run as the non-root `django` user (uid 999).
- PostgreSQL and the backend are published on 127.0.0.1 only; Redis is not
  published at all. `HMS_DEV_BIND=0.0.0.0` is an explicit, temporary opt-in.
- Development settings are not hardened (`DEBUG=True`, console OTP). Never
  expose the dev stack to the internet or load real data into it.
- Twilio, SMS, WhatsApp, voice, Whisper and external LLM integrations are on
  hold: `.env.docker.example` leaves every key blank and sets console delivery.

---

## Production

Production is `docker-compose.prod.yml` (gunicorn, Celery worker and beat,
nginx with TLS, the built React app, `unless-stopped`, log rotation, resource
limits). It always names its env file:

```bash
cp .env.production.example .env.production   # fill in real values; never commit
docker compose --env-file .env.production -f docker-compose.prod.yml up -d --build
docker compose --env-file .env.production -f docker-compose.prod.yml ps
```

Full procedure, TLS, backups and rollback: `docs/STAGING_DEPLOYMENT.md` and
`docs/DEPLOYMENT.md`. Never run `down -v` against production: it deletes the
patient database volume.

---

## Troubleshooting

| Symptom | Cause / fix |
|---|---|
| `Bind for 127.0.0.1:8000 failed: port is already allocated` | Something else holds 8000: `lsof -iTCP:8000 -sTCP:LISTEN`; use `HMS_DEV_BACKEND_PORT=8210` |
| postgres: `superuser password is not specified` | No `.env.docker`: run `scripts/docker/init-env.sh` |
| backend: `password authentication failed` | `.env.docker` changed after the volume was created (see above) |
| backend: `DJANGO_SECRET_KEY environment variable is required` | No `.env.docker` |
| Web shows "Rate limit exceeded" on sign-in | Development keeps the real sign-in limit (5 per minute); wait a minute |
| Emulator/app: "Cannot reach the server" | Wrong origin for the platform (table above) or the backend is not healthy (`docker compose ps`) |
| First `--build` sits on "transferring context" for minutes | The repo is on an iCloud-synced Desktop and iCloud downloads evicted files one by one (measured: 6.5 min for 6 MB). Later builds send only changes. Moving the repo off the Desktop fixes it for good |
| `/health/ready/` shows `"redis": "not_configured_or_unhealthy"` | Expected in development: the Django cache is in-memory; only Celery uses Redis |
