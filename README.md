# Hospital Management System (HMS)

Multi-hospital management system: React (Vite) frontend, Django REST Framework backend, strict per-hospital data isolation.

**Status (last verified 2026-12-02, commit `0f33039`): NOT PRODUCTION READY.** The web app, the Flutter mobile app (Android, iOS) and the Django API cover the hospital workflows below, and their automated suites pass (backend 1,569 tests, web 278 Vitest + 78 Playwright, mobile 783). Still missing before real patients: a real-host staging deployment, clinical safety sign-off, a penetration test and a DPDP assessment. Twilio (OTP, SMS, WhatsApp, voice), Whisper/speech-to-text and LLM integrations are **DEFERRED / ON HOLD** until credentials are provided. Details: [`docs/DOCUMENTATION_SYNCHRONIZATION_REPORT_2026-12-02.md`](docs/DOCUMENTATION_SYNCHRONIZATION_REPORT_2026-12-02.md), [`docs/KNOWN_LIMITATIONS.md`](docs/KNOWN_LIMITATIONS.md); documentation index: [`docs/README.md`](docs/README.md).

---

## 1. Project Overview

### Technology Stack

| Layer | Technology |
|-------|------------|
| **Web frontend** | React 19, Vite 8, React Router 7, Tailwind CSS 4 |
| **Mobile** | Flutter 3.47 (Android, iOS), `hospital-automate-mobile/` |
| **Backend** | Django 6.0, Django REST Framework 3.18, SimpleJWT |
| **Database** | PostgreSQL 16 (production), SQLite (development and tests) |
| **Cache/Queue** | Redis 7, Celery 5 |
| **Authentication** | Staff: password, plus SMS OTP through Twilio Verify when enabled (Twilio is ON HOLD). Patients: mobile/email OTP, password, Google. Web: httpOnly cookie sessions; mobile: bearer tokens. Staff join by invitation only |
| **API Documentation** | drf-spectacular: `/api/schema/`, `/api/docs/`, `/api/redoc/`; route table in `docs/API_DOCUMENTATION.md` |
| **Deployment** | Docker Compose, nginx |

Architecture: [`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md). Data model: [`docs/DATABASE.md`](docs/DATABASE.md).

## 2. Module Status

Requirement rows in [`docs/REQUIREMENTS_TRACEABILITY.md`](docs/REQUIREMENTS_TRACEABILITY.md), recounted 2026-12-02 (116 rows): 64 verified, 28 implemented, 9 "done" (read as implemented), 11 partial, 0 missing, 3 blocked, 1 not applicable. The table below was checked against the code on 2026-12-02; it covers web and mobile unless stated.

| Module | Status |
|---|---|
| Tenancy, roles, staff auth, audit | Verified by tests |
| Patient registration and portal, consent, record sharing | Working, incl. self sign-up with hospital choice and UHID, family/caregiver view-only access, DPDP rights requests |
| Appointments, OPD queue, consultation, prescriptions | Working, incl. ICD-10 search (≈190 codes ship), structured note sections, certificates, referrals |
| Laboratory, radiology | Working order → sample → result → verify → release; per-hospital reference ranges, server flags, critical-value acknowledgement, reject-before-release; radiology studies with images. No screen to manage reference ranges (API only) |
| Pharmacy, inventory, procurement | Ledgered stock and dispensing, returns, H1 register, paper-prescription transcription; suppliers, POs, GRN, requisitions, issues. Drug alerts are a starter set only (allergy, duplicate salt, 8 interactions); **no dose-range checking** (hazard H-08) |
| IPD, nursing, MAR, discharge, emergency, blood bank | Working; discharge requires a finalized summary; PRN dose limits |
| Billing | Server-side Decimal totals, idempotent payments, refunds, advance payments, price list with automatic consultation/lab/bed charges, unbilled-work sweep |
| AI scribe | Draft → clinician approval only. **DEFERRED:** no real STT/LLM provider configured; production answers 503 (mocks are disabled there) |
| Notifications | In-app with consent and delivery log. SMS/WhatsApp (Twilio Messaging) and voice fallback are coded but **DEFERRED**: never sent a real message |
| Reports, hospital services | Server-side KPIs; OT, ambulance, mortuary, CSSD, laundry, leave, feedback, templates |
| FHIR, HL7, ABDM | FHIR R4 read API and ABDM routes mounted but **off** unless `FHIR_ENABLED` / `ABDM_ENABLED`; ABDM needs sandbox credentials; HL7 v2 not mounted |
| Interface language | English / Hindi on web and mobile (Hindi written by engineering; needs review) |
| Compounder page (web) | **Partly placeholder**: shows the signed-in user and their role at the selected hospital (fixed 2026-12-02); its patient, order, vitals and billing lists are still local-only; the compounder list is real |

AI output is always labelled **"AI Draft — Pending Review"** until a linked doctor approves it.

---

## 3. Quick Start Guide

### Prerequisites

| Tool | Version | Purpose |
|------|---------|---------|
| Python | 3.11+ | Backend runtime |
| Node.js | 20+ | Frontend build tooling |
| npm | 10+ | Package manager |
| PostgreSQL | 16+ | Production database |
| Redis | 7+ | Cache, Celery broker |
| Docker | 24+ | Containerization (optional) |
| Git | 2.40+ | Version control |

### Clone Repository

```bash
git clone <repository-url>
cd hospital-automate
```

### One-command local start (recommended on macOS)

After the one-time setup below (`.env` filled in, `npm install`), start everything with:

```bash
npm run dev:all          # same as: bash scripts/dev.sh start
```

It builds a Python virtualenv in `~/.local/share/hospital-automate/venv` (first run only,
and again whenever `backend/requirements-lock.txt` changes), backs up `backend/db.sqlite3`
and applies pending migrations, starts Django on `http://127.0.0.1:8000` and Vite on
`http://localhost:5173`, and checks that Vite's proxy reaches Django. It never starts a second
copy, never stops a program it did not start, and shows Django's own error if startup fails.

| Command | What it does |
|---------|--------------|
| `npm run dev:all` | Start backend + frontend (both keep running after the terminal closes) |
| `npm run dev:status` | Show what is running and whether `/api` reaches Django |
| `npm run dev:logs` | Follow the Django log (`npm run dev:logs -- frontend` for Vite) |
| `npm run dev:restart -- backend` | Restart one service (`backend`, `frontend` or `all`) |
| `npm run dev:stop` | Stop what `dev:all` started |
| `npm run dev:setup` | Only build the virtualenv and apply migrations |

After a reboot, run `npm run dev:all` again. Optional settings: `HMS_BACKEND_PORT` (default
8000), `HMS_DEV_HOME`, `HMS_VENV`, `HMS_BACKEND_TIMEOUT`, `HMS_SKIP_MIGRATE=1` (see the header of
`scripts/dev.sh`).

#### Troubleshooting "HTTP 502" when signing in or creating an account

Vite answers `/api` with 502 when nothing is listening at `VITE_PROXY_TARGET`
(default `http://127.0.0.1:8000`), i.e. Django is not running. Run `npm run dev:status`.

- **Django seems to hang at startup (no error, 0% CPU).** This checkout is on an iCloud-synced
  Desktop with "Optimize Mac Storage": macOS evicts files (on 2026-11-24, 97% of `backend/venv`
  and 592 of 942 `__pycache__/*.pyc` files), and Python waits for each one to download.
  `scripts/dev.sh` avoids this by keeping the virtualenv and Python's bytecode cache
  (`PYTHONPYCACHEPREFIX`) in `~/.local/share/hospital-automate`. The lasting fix is to move the
  project out of Desktop/Documents.
- **HTTP 500 after Django starts** often means unapplied migrations; `npm run dev:setup` applies them
  (after a backup in `~/.local/share/hospital-automate/db-backups`).
- **Port 8000 is taken** by another program: `HMS_BACKEND_PORT=8010 npm run dev:all`
  (restart Vite too, so its proxy follows: `npm run dev:restart -- frontend`).
- Health checks: `curl http://127.0.0.1:8000/health/ready/` (Django directly) and
  `curl http://localhost:5173/health/` (through the Vite proxy).

### Backend Setup

```bash
cd backend

# Create virtual environment
python -m venv venv
source venv/bin/activate  # Linux/macOS
# venv\Scripts\activate   # Windows

# Install dependencies
pip install -r requirements.txt

# Configure environment
cp ../.env.example .env
# Edit .env with your values (see docs/ENVIRONMENT.md)

# Run migrations
python manage.py migrate

# Create superuser (optional, for Django admin)
python manage.py createsuperuser

# Create staff user (if management command exists)
# python manage.py create_staff_user --username admin --password <pwd> --role Admin

# Start development server
python manage.py runserver 0.0.0.0:8000
```

**Backend runs at:** `http://localhost:8000`
**API Base URL:** `http://localhost:8000/api`
**Admin:** `http://localhost:8000/admin/` (or `ADMIN_URL` from env)
**API Docs:** `http://localhost:8000/api/docs/` (Swagger), `http://localhost:8000/api/redoc/` (ReDoc)
**Health Checks:** `http://localhost:8000/health/`, `/health/live/`, `/health/ready/`

### Frontend Setup

```bash
cd hospital-automate  # project root

# Install dependencies
npm install

# Start development server
npm run dev
```

**Frontend runs at:** `http://localhost:5173` (proxies `/api` to `http://localhost:8000`)

### Available Frontend Commands

| Command | Description |
|---------|-------------|
| `npm run dev` | Start Vite dev server with HMR |
| `npm run build` | Production build to `dist/` |
| `npm run lint` | Run ESLint |
| `npm test` | Run frontend unit tests (Vitest) |
| `npm run preview` | Preview production build |

### Running with Docker Compose (Development)

Django + PostgreSQL + Redis in Docker; the React and Flutter apps run natively
and connect to it. Full guide (networking per platform, data safety): **`docs/DOCKER.md`**.

```bash
scripts/docker/init-env.sh     # once: .env.docker with random dev secrets
docker compose up --build      # API on http://127.0.0.1:8000 (HMS_DEV_BACKEND_PORT to change)
docker compose exec backend python manage.py seed_demo --password='<10+ chars>'   # synthetic data
npm run dev                    # web on http://localhost:5173, proxied to the API
docker compose down            # stop; the database volume is kept (down -v deletes it)
```

PostgreSQL is on `127.0.0.1:55432`; Redis is not published.

### Running with Docker Compose (Production)

Follow **`docs/STAGING_DEPLOYMENT.md`** and **`docs/DEPLOYMENT.md`**. In short: copy `.env.production.example` to `.env.production` and fill it in, put TLS files in `./ssl/`, then:

```bash
docker compose --env-file .env.production -f docker-compose.prod.yml build
docker compose --env-file .env.production -f docker-compose.prod.yml up -d
```

The backend container migrates and collects static files on start. Never run `down -v` on production: it deletes the database volume.

---

## 4. Environment Variables

See **`docs/ENVIRONMENT.md`** for complete documentation of all environment variables.

**Quick Reference — Required for Development:**

```bash
# .env (development)
DJANGO_ENV=development
DJANGO_SECRET_KEY=django-insecure-dev-key-change-in-production
DATABASE_URL=postgres://hms_user:hms_password@localhost:5432/hms_dev
REDIS_URL=redis://localhost:6379/0
CORS_ALLOWED_ORIGINS=http://localhost:5173,http://127.0.0.1:5173
VITE_API_BASE_URL=/api
AI_SCRIBE_ENABLED=False  # Disable if no API key
```

**Production requires** (startup fails without them): `DJANGO_SECRET_KEY`, `ALLOWED_HOSTS`, `CORS_ALLOWED_ORIGINS`, `DATABASE_URL`, `REDIS_URL`, `JWT_PRIVATE_KEY` / `JWT_PUBLIC_KEY`, `EMAIL_HOST_USER` / `EMAIL_HOST_PASSWORD`, `GOOGLE_CLIENT_ID`, and Twilio Verify credentials **unless** `STAFF_LOGIN_REQUIRE_OTP=False` and `PATIENT_OTP_DELIVERY=off`. See `docs/ENVIRONMENT.md` and `docs/DEPLOYMENT.md`.

---

## 5. Project Structure

Three applications share one repository and one Django backend (the single source of truth and the only database):

| Application | Folder | Stack | Dependencies | Tests |
|-------------|--------|-------|--------------|-------|
| Web app | repository root (`src/`, `public/`, `index.html`) | React + Vite | `package.json` | `npm test` (Vitest, `src/**/*.test.jsx`), `npm run test:e2e` (Playwright, `e2e/`) |
| Mobile app | `hospital-automate-mobile/` | Flutter (Android, iOS) | `hospital-automate-mobile/pubspec.yaml` | `flutter test` in that folder; see its [README](hospital-automate-mobile/README.md) |
| Backend API | `backend/` | Django + DRF | `backend/requirements*.txt` | `python manage.py test` in `backend/` |

CI: `.github/workflows/ci.yml` (backend and web), `.github/workflows/mobile.yml` (mobile; runs only when `hospital-automate-mobile/**` changes).

```
hospital-automate/
├── backend/                    # Django project
│   ├── config/                 # Django settings, URLs, WSGI/ASGI
│   │   ├── settings/
│   │   │   ├── base.py         # Shared settings
│   │   │   ├── development.py  # Dev overrides
│   │   │   ├── production.py   # Prod overrides
│   │   │   └── testing.py      # Test overrides
│   │   ├── urls.py             # Root URL configuration
│   │   └── ...
│   ├── users/                  # Authentication, staff profiles
│   ├── patients/               # Patient registration, documents
│   ├── hospital/               # Hospital, Department, Ward, Room, Bed
│   ├── doctors/                # Doctor management
│   ├── appointments/           # Appointment scheduling
│   ├── encounters/             # Visits, QueueTokens, DoctorSchedule
│   ├── clinical/               # Vitals, Notes, Diagnoses, Prescriptions
│   ├── ipd/                    # Admissions, Bed management, Discharge
│   ├── emergency/              # Emergency visits, Triage
│   ├── pharmacy/               # Medicine inventory, Sales
│   ├── procurement/            # Suppliers, PO, GRN, Stock transactions
│   ├── laboratory/             # Lab tests, Samples, Results
│   ├── bloodbank/              # Blood inventory, Requests, Transactions
│   ├── billing/                # Invoices, Payments, Insurance claims
│   ├── nurses/                 # Nurses, Assessments, MAR, Care tasks
│   ├── notifications/          # Notifications, Consent, OTP
│   ├── audit/                  # Audit logs, AI interactions
│   ├── ai_scribe/              # AI Medical Scribe (provider DEFERRED; dev mocks only)
│   ├── reports/                # Analytics, Forecasting
│   ├── abdm/                   # ABDM/ABHA verify-and-link (off unless ABDM_ENABLED)
│   ├── fhir/                   # FHIR R4 read API (off unless FHIR_ENABLED)
│   ├── interoperability/       # FHIR serializers no route serves
│   ├── consent/ terminology/ hospital_services/ ai_advanced/ home/ documents/ compounder/
│   └── manage.py
│
├── src/                        # React frontend (Vite)
│   ├── pages/                  # Page components
│   │   ├── admin/              # Admin pages
│   │   ├── patient/            # Patient portal pages
│   │   └── *.jsx               # Staff pages
│   ├── components/             # Reusable components
│   ├── layouts/                # Layout wrappers
│   ├── assets/context/         # React Context providers
│   ├── services/               # API service layer
│   ├── utils/                  # Utilities
│   ├── App.jsx                 # Routes & providers
│   └── main.jsx                # Entry point
│
├── hospital-automate-mobile/   # Flutter mobile app (own pubspec.yaml, README, tests)
│   ├── lib/                    # Dart sources: core/, features/, shared/, l10n/
│   ├── test/                   # Flutter unit and widget tests (+ opt-in live tests)
│   ├── android/  ios/          # Platform projects
│   └── assets/fonts/           # Inter font
│
├── docs/                       # Documentation (this folder)
│   ├── ARCHITECTURE.md
│   ├── DATABASE.md
│   ├── API_DOCUMENTATION.md
│   ├── ENVIRONMENT.md
│   ├── DEPLOYMENT.md
│   ├── DISASTER_RECOVERY.md
│   ├── ROLLBACK_STRATEGY.md
│   ├── SECURITY_AUDIT.md
│   └── README.md               # index of every document
│
├── .env.example                # Environment template (Stage 7)
├── docker-compose.dev.yml      # Dev Docker Compose
├── docker-compose.prod.yml     # Prod Docker Compose
├── nginx.conf, nginx.conf.template, nginx-entrypoint.sh   # nginx (production image)
├── vite.config.js              # Vite config
├── package.json                # Frontend dependencies
└── README.md                   # This file
```

---

## 6. Development Workflow

### Code Style

- **Backend:** Black, isort, flake8 (configured in `pyproject.toml` if present)
- **Frontend:** ESLint 9 with React hooks plugin, Prettier (via Tailwind)

### Running Tests

```bash
cd backend
python manage.py check --settings=config.settings.testing
python manage.py test --settings=config.settings.testing   # 1,569 tests, 38 skipped (2026-12-02)
# Same suite on PostgreSQL (as CI does):
# TEST_DATABASE_URL=postgres://user:pass@localhost:5432/dbname python manage.py test --settings=config.settings.testing

cd ..
npm run lint     # 0 errors expected
npm test         # Vitest
npm run build
```

No `.env` is needed to run the tests. Latest results: `docs/DOCUMENTATION_SYNCHRONIZATION_REPORT_2026-12-02.md` §13. Mobile: `cd hospital-automate-mobile && flutter analyze && flutter test`. If the repo sits in an iCloud-synced folder, run Python with `PYTHONPYCACHEPREFIX=/tmp/hms-pycache` or move the project out of iCloud (see `docs/OPERATIONS_RUNBOOK.md`). For a reproducible environment install `backend/requirements-lock.txt`.

### Database Migrations

```bash
# Create migration
python manage.py makemigrations <app_name>

# Apply migrations
python manage.py migrate

# Show migration status
python manage.py showmigrations
```

### Adding a New Backend App

1. Create app: `python manage.py startapp <name>`
2. Add to `INSTALLED_APPS` in `config/settings/base.py`
3. Create models, serializers, views, URLs
4. Include URLs in `config/urls.py`
5. Run migrations

---

## 7. Deployment

See **`docs/DEPLOYMENT.md`** (Docker Compose, single server), **`docs/OPERATIONS_RUNBOOK.md`**, `docs/ROLLBACK_STRATEGY.md` and `docs/DISASTER_RECOVERY.md`. Backups: `backend/scripts/backup.py`, run from the host.

---

## 8. Security

Findings, fixes and open items: **`docs/SECURITY_AUDIT.md`**. Deployment checklist: `docs/SECURITY_AUDIT_CHECKLIST.md`.

- Hospital isolation is enforced server-side (fail-closed `HospitalScopedViewSet`, per-hospital roles), tested across every routed model ("LEAKS: none" on 2026-12-02).
- Staff sign-in: password, lockout, SMS OTP bound to the password step, OTP password reset.
- Every write is audited with previous values; patient documents are only served through an authenticated, audited API.
- Frontend role hiding is UI only; the server is the security boundary.
- Web sessions use httpOnly cookies with CSRF (since 2026-10-26); `db.sqlite3` was purged from git history (2026-10-26).
- **Open:** no penetration test or DPDP assessment; external providers never run with real credentials.

---

## 9. Contributing

1. Fork the repository
2. Create feature branch: `git checkout -b feature/name`
3. Make changes with tests
4. Run lint/typecheck: `npm run lint` / backend linters
5. Submit PR with description

---

## 10. License

Proprietary — Internal Hospital Management System.

---

## 11. Support & Contacts

| Role | Contact |
|------|---------|
| Backend Team | backend@hospital.local |
| Frontend Team | frontend@hospital.local |
| DevOps | devops@hospital.local |
| Security | security@hospital.local |

---

*Last verified against the code: 2026-12-02 (commit `0f33039`). Earlier revisions: 2026-10-10, 2026-10-06.*
