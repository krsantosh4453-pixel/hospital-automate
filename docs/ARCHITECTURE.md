# Hospital Automate — Architecture

**Last verified:** 2026-12-02, against branch `ui/redesign-2026-10-25` at `0f33039` (in sync with `origin`). Facts below were read from the code at that commit; test figures come from runs listed in [DOCUMENTATION_SYNCHRONIZATION_REPORT_2026-12-02.md](DOCUMENTATION_SYNCHRONIZATION_REPORT_2026-12-02.md) §13.
The previous version of this page described the code of 2026-10-25 (branch `audit/production-readiness-2026-10-24`); it is in git history.

Related: [DATABASE.md](DATABASE.md) (data model), [API_DOCUMENTATION.md](API_DOCUMENTATION.md) (endpoints), [ENVIRONMENT.md](ENVIRONMENT.md) (settings), [DOCKER.md](DOCKER.md) (local stack), [DEPLOYMENT.md](DEPLOYMENT.md) (production), [KNOWN_LIMITATIONS.md](KNOWN_LIMITATIONS.md).

## 1. Overview

One Django backend serves two clients. Both clients hold no database of their own.

```
React web app (browser) ──HTTPS──> nginx ──┬─ /            static build (frontend container)
                                           ├─ /api/        Django + DRF (gunicorn)   ← web app (cookie sessions)
                                           ├─ /api/v1/     same views                 ← Flutter app (bearer tokens)
                                           ├─ /health/     health checks
                                           └─ /media/      404: files only via the audited API
Flutter app (Android, iOS) ──HTTPS────────────┘

Django ── PostgreSQL 16 (data) ── Redis 7 (cache, rate limits, Celery broker) ── Celery worker + beat
Django ── external, all optional and none verified with real credentials (DEFERRED):
          Twilio Verify / Messaging / Voice, SMTP, STT (Whisper API or local), LLM (OpenAI-compatible),
          Google sign-in, ABDM gateway
```

It is a modular monolith: one Django project, one database, one deployable. Every staff request acts in **one hospital** (section 4). Patients sign in separately and see only their own records.

## 2. Web application (`src/`)

| Item | Value (verified 2026-12-02) |
|---|---|
| Stack | React 19.2, Vite 8.3, React Router 7.18, Tailwind CSS 4.3 (`package-lock.json`) |
| Routes (`src/App.jsx`) | 5 sign-in/onboarding routes (`/staff-login`, `/patient-login`, `/login`, `/register`, `/staff-invite/:uid/:token`), 8 patient-portal routes under `/patient`, 33 staff routes |
| Pages | `src/pages/` (28 files: staff pages plus the sign-in, registration, invite and guest pages), `src/pages/admin/` (10), `src/pages/patient/` (9, incl. the booking modal) |
| HTTP client | `src/services/api.js` is the only client. Base `VITE_API_BASE_URL` (default `/api`), 8-second timeout, sends `X-Hospital-ID` for the selected hospital |
| Session | httpOnly cookies set by the server for `X-Auth-Mode: cookie` requests, CSRF token on writes (`backend/config/auth_cookies.py`). `localStorage` keeps only a signed-in flag, the account kind (`hms_account`) and the selected hospital; legacy token keys are removed on start |
| Languages | English and Hindi (`LanguageContext`, `t()`); Hindi page text is lazy-loaded (`hiPages` chunk) |
| Build | Route-level code splitting. Main chunk 469 kB (133 kB gzip) in the 2026-12-02 build |
| Tests | Vitest + jsdom: 55 files, 278 tests (2026-12-02). Playwright: 21 specs in `e2e/` (78 tests), run in CI |

Staff routes are wrapped in `ProtectedRoute audience="staff"`; patient routes in the patient layout. Menus come from `RoleContext` / `src/config/navigation.js`, but **the server enforces every permission**; the menu is only a convenience.

Context providers (`src/assets/context/`): `AuthProvider`, `HospitalsContext`, `PatientProvider`, `RoleProvider` + `RoleAuthBridge`, `LanguageProvider`, `PrescriptionProvider`, `PharmacyProvider`, `SidebarContext`, `ProtectedAction`.

**Mock / placeholder on the web (verified 2026-12-02):** the Compounder page (`src/pages/Compounter.jsx`) keeps local-only lists for patients, orders, vitals and billing; only its compounder list is loaded from the API. Treat those tabs as a placeholder. Its identity is real since the 2026-12-02 fix: the signed-in user's name and contact details, and the role and department of their membership at the selected hospital (`src/utils/staffIdentity.js`); it previously showed a hard-coded "Rakesh Kumar".

## 3. Mobile application (`hospital-automate-mobile/`)

| Item | Value (verified 2026-12-02) |
|---|---|
| Stack | Flutter 3.47.9 / Dart 3.13 (`pubspec.yaml`; CI pins the same), `dio`, `go_router`, `flutter_secure_storage`, `printing`/`pdf`, `file_picker`, `record` |
| Package | `hms_mobile`, Android id `com.hospitalautomate.hms_mobile`, version `1.0.0+1` |
| Structure | Feature-first: 23 feature folders under `lib/features/` (admin, ai, auth, billing, bloodbank, dashboard, doctor, doctors, emergency, hospital, inventory, ipd, laboratory, navigation, nursing, operations, patient, pharmacy, radiology, reception, reports, services, system); 238 Dart files in `lib/` |
| API | `<origin>/api/v1/` with bearer tokens (`Authorization`), `X-Hospital-ID`, `X-Request-ID`; refresh on 401. Tokens in `flutter_secure_storage` |
| Routing | `lib/core/routing/app_router.dart`: the same paths as the web app; role-aware redirects. `ModuleScreen` ("not in the mobile app yet") remains only as a fallback for a nav item without a screen |
| Tests | `flutter analyze`: no issues; `flutter test`: 783 passed, 59 skipped (opt-in live tests) on 2026-12-02. `integration_test/role_walk_test.dart` walks 8 roles on a device (reported in commit `c1def91`; not re-run for this page) |

Web/mobile feature parity: the parity programme (`reports/mobile-web-parity-2026-11-25.md`) was carried out in phases 1–8 (commits `ccdcdb2` … `69f13b2`). Remaining differences are listed in [KNOWN_LIMITATIONS.md](KNOWN_LIMITATIONS.md) §"Web and mobile differences".

Platform status: Android debug APK builds in CI (Mobile CI, `flutter build apk --debug`, success on `0f33039`). Android release signing is BLOCKED (no upload keystore, M-1). iOS: a simulator build and role walk are reported in commit `c1def91` (2026-12-01); no signed device or App Store build exists. See [DOCUMENTATION_SYNCHRONIZATION_REPORT_2026-12-02.md](DOCUMENTATION_SYNCHRONIZATION_REPORT_2026-12-02.md) §9.

## 4. Backend (`backend/`)

**Stack (from `requirements-lock.txt`):** Django 6.0.9, DRF 3.18.3, SimpleJWT, django-cors-headers, drf-spectacular 0.30, django-csp 4.0, Celery 5.6 with django-celery-beat (database scheduler), redis-py 5.3, gunicorn 26.2, twilio 9.12. `requirements.txt` gives the ranges.

**Settings modules:** `config/settings/base.py`, `development.py` (SQLite, or `DATABASE_URL` when set — used by the Docker dev stack), `testing.py`, `e2e.py` (Playwright backend), `production.py` (refuses to start without its required variables; see [ENVIRONMENT.md](ENVIRONMENT.md)).

### 4.1 Apps

Installed apps with models (133 models in 25 apps; counts from Django's app registry on 2026-12-02):

| App | Models | Purpose |
|---|---|---|
| `users` | 5 | Staff profiles and per-hospital memberships, Google accounts, device sessions, `PlatformStaff`; auth, staff invites, permissions, scoped base viewsets |
| `patients` | 5 | Shared patient identity, per-hospital registration (`PatientHospital`, UHID), UHID sequence, documents, family/caregiver `ProxyAccess` |
| `hospital` | 6 | Hospital, department, ward, room, bed, per-hospital role restrictions |
| `doctors`, `appointments`, `compounder` | 1 each | Doctor directory (linked to logins), appointments, compounders |
| `encounters` | 3 | Visits, queue tokens, doctor schedules |
| `clinical` | 13 | Vitals, allergies, notes, diagnoses, service orders, procedures, prescriptions (+ revisions), certificates, referrals, immunizations |
| `nurses` | 9 | Nurses, ward assignments, assessments, notes, care tasks, MAR orders and administrations, medication rounds |
| `laboratory` | 9 | Tests, samples, dispatches, results (+ rejections), reference ranges, verification policy, imaging studies (radiology) |
| `pharmacy` | 3 | Medicines (stock), sales, returns |
| `procurement` | 13 | Suppliers, purchase orders, GRNs, stock ledger, requisitions, quotations, issues, supplier returns, consignment |
| `ipd` | 5 | Admissions, bed allocations, discharge plan / summary / notes |
| `emergency` | 6 | ER visits, triage, vitals, orders, medications, notes |
| `billing` | 9 | Invoices (+ sequence, waivers), lines, price list, payments/refunds, insurance claims, advance accounts and ledger |
| `bloodbank` | 3 | Inventory, requests, transactions |
| `notifications` | 5 | Notifications, delivery log, consent, OTP rows, voice-call fallback |
| `audit` | 3 | Audit log, AI interactions, break-glass grants |
| `consent` | 4 | Consent records, record shares and their access log, DPDP data-rights requests |
| `ai_scribe` | 6 | Consultation sessions, transcripts, AI drafts, doctor reviews, extraction schemas, prompt templates |
| `hospital_services` | 11 | Operating theatres and bookings, ambulances and trips, mortuary, CSSD sets and cycles, laundry, staff leave, patient feedback, text templates |
| `reports` | 10 | Report templates, saved and scheduled reports, KPI snapshots; ML tables (`MLModel`, `MLPrediction`, …) exist but no model is trained or served (K9 is deliberately not built) |
| `terminology` | 1 | ICD-10 codes (≈190 common codes ship; `load_icd10` loads a full release) |
| `abdm` | 1 | ABHA links |

Apps without models: `home` (dashboard stats), `ai_advanced` (AI discharge-summary assist), and the URL-only modules `fhir` and `documents` (not in `INSTALLED_APPS`; mounted by URL). `interoperability/` holds FHIR serializer code that no route serves.

### 4.2 URL layout

`config/urls.py` mounts one list of API routes twice: at `/api/v1/` (the contract the mobile app uses and the OpenAPI schema documents) and at `/api/` (the web app's prefix). Both run the same views, permissions and rate limits (`config/api_paths.py` normalises the path for rate-limit keys). On 2026-12-02 the URL resolver had 480 routes under `/api/` (plus the same 474 API routes under `/api/v1/`); the full table is in [API_DOCUMENTATION.md](API_DOCUMENTATION.md).

Mounted groups: `auth/`, `users/`, `patients/`, `patient-hospitals/`, `doctors/`, `appointments/`, `compounder/`, `pharmacy/`, `pharmacy-sales/`, `laboratory/`, `home/`, `nurses/`, `hospital/`, `encounters/`, `clinical/`, `ipd/`, `emergency/`, `billing/`, `bloodbank/`, `notifications/`, `audit/`, `procurement/`, `ai/discharge/`, `ai/`, `reports/`, `fhir/` (off unless `FHIR_ENABLED`), `abdm/` (off unless `ABDM_ENABLED`), `documents/`, `consent/`, `terminology/`, `services/`. Outside the API: `/health/`, `/health/live/`, `/health/ready/`, `/api/schema/`, `/api/docs/`, `/api/redoc/` (platform-admin only in production unless `API_DOCS_PUBLIC`), and the Django admin at `ADMIN_URL`.

HL7 v2 is not mounted (`HL7_ENABLED` settings exist; there is no HL7 route).

### 4.3 Tenancy (`users/viewsets.py`)

- `HospitalScopedViewSet` / `ReadOnlyHospitalScopedViewSet` resolve each model's path to its owning hospital (`resolve_hospital_lookup`) and filter to the user's active memberships, narrowed to the acting hospital. Scoping **fails closed**: a model with no path returns nothing.
- Writes run `_check_tenancy`: the record's hospital must be one of the user's, related objects must belong to the same hospital, and any patient must be registered there.
- Acting hospital: `?hospital=`, a body `hospital` field, or `X-Hospital-ID`. Malformed values return 400; a hospital the user is not an active member of returns 403.
- Evidence: `security_tests/test_tenant_isolation` reported "LEAKS: none" and "SERVER ERRORS: none" in the 2026-12-02 backend run. It lists 23 models as "unrouted" (reached only through a parent endpoint or not exposed).

### 4.4 Authentication and sessions

| Who | How |
|---|---|
| Staff | Password, then SMS OTP through Twilio Verify with a signed single-use challenge when `STAFF_LOGIN_REQUIRE_OTP` (production default `True`). Lockout after 5 failures for 15 minutes; staff and patient sign-in share one per-account counter. Staff join only through a hospital invitation (`users/staff_invite.py`); accepting a Doctor or Nurse invite creates or links the Doctor/Nurse profile |
| Patients | Mobile OTP (`PATIENT_OTP_DELIVERY=sms`), email OTP, verified-email password, Google |
| Family / caregivers | View-only tokens tied to a `ProxyAccess` grant (`/api/auth/proxy/*`) |
| Platform staff | `PlatformStaff` (`platform_admin`, `platform_support`): hospital list and delete, OTP log, report templates; no patient data without a hospital membership |

- Every sign-in creates a `DeviceSession`; tokens carry its id (`sid`) and no roles. `GET /api/auth/sessions/`, revoke, and `logout-all/` manage them.
- JWT lifetimes: access 15 min / refresh 7 days in base settings; **production: access 10 min, refresh 1 day, RS256** (`config/settings/production.py`). Refresh tokens rotate and are blacklisted; reuse of a rotated token more than 30 s later ends that session.
- Web: tokens in httpOnly cookies (`X-Auth-Mode: cookie`) with CSRF. Mobile: bearer tokens in secure storage.
- Twilio Verify has **never been exercised with real credentials** (DEFERRED / ON HOLD). Production can run without it only with `STAFF_LOGIN_REQUIRE_OTP=False` and `PATIENT_OTP_DELIVERY=off`.

### 4.5 Authorization (`users/permissions.py`)

- Roles come from `StaffHospitalMembership.role` in the acting hospital. A role held in another hospital grants nothing.
- Roles (from `users/models.py`): Admin, Hospital Manager, Doctor, Nurse, Receptionist, Pharmacist, Compounder, Lab Staff, Radiology Staff, Blood Bank Staff, Billing Staff, Inventory Staff.
- `GET /api/auth/me/contexts/` returns per-hospital `permissions` (`<Module>.<Action>`) after the hospital's `RoleModuleRestriction`s. An Admin can only narrow a role per module (view only / no access) for the modules in `src/config/restrictableModules.js`.
- Doctors and Nurses see only patients in their care; break-glass (`/emergency-access`) opens time-limited access with a reason, signed off by an Admin or Hospital Manager.

### 4.6 Domain services and safety rules (enforced server-side)

- Money: Decimal totals, locked and idempotent payments, refunds, advance ledger (`billing/services.py`, `billing/advances.py`); consultation, lab and bed-day charges are captured automatically and cannot be hand-added; `price-list/unbilled/` sweep.
- Stock: atomic `UPDATE … WHERE quantity >= n` with a ledger row in the same transaction.
- Laboratory: per-hospital reference ranges; the server flags values (L/H/LL/HH), critical values wait for a doctor's acknowledgement; results can be rejected before release (`LabResultRejection`); patients see Released results only.
- MAR: only doctors order; doses start Scheduled; PRN orders may carry a minimum interval and 24-hour maximum, enforced under a row lock.
- AI scribe: output is labelled "AI Draft — Pending Review"; recording needs consent; approval needs the signed-in user's Doctor profile; mock providers are refused in production.
- Records are never erased: removal marks them "entered in error" with a reason (`all_objects` still reads them).
- Every write is audited with previous values; sensitive reads are audited per request.

### 4.7 Background jobs

`config/celery.py`, Redis broker, `django_celery_beat` database scheduler.

| Task | Trigger |
|---|---|
| `notifications.tasks.cleanup_expired_otp` | Beat, hourly |
| `audit.tasks.cleanup_old_audit_logs` | Beat, daily (only when `AUDIT_LOG_RETENTION_DAYS > 0`) |
| `notifications.tasks.send_notification_channel` | Per external message (SMS/WhatsApp/email), 5 retries with exponential backoff, every attempt logged |
| `notifications.tasks.place_voice_call` | Voice fallback after SMS/WhatsApp fail (provider `noop` by default) |
| `ai_scribe.tasks.transcribe_consultation`, `generate_draft` | When the client asks for asynchronous processing (the mobile app does) |

Management commands: `seed_demo` (DEBUG only), `assign_tenant_hospital`, `report_duplicate_uhids`, `assign_missing_uhids`, `report_duplicate_bookings`, `close_stale_queue_tokens`, `attribute_nursing_records`, `load_icd10`, `check_providers`.

## 5. External integrations

All of these exist as code with honest failure paths and tests against mocks. **None has been run with real credentials.** Per the owner's instruction they are DEFERRED / ON HOLD.

| Integration | Code | Status |
|---|---|---|
| Twilio Verify (staff and patient SMS OTP) | `users/` OTP views | DEFERRED — awaiting credentials |
| Twilio Messaging (SMS, WhatsApp) | `notifications/services/providers.py` | DEFERRED — implemented, never sent a real message; without credentials attempts are logged as skipped |
| Twilio Voice (call fallback) | `notifications/services/voice.py` | DEFERRED — default provider `noop` dials nothing |
| Speech-to-text (Whisper API, local Whisper, Google) | `ai_scribe/services/stt.py` | DEFERRED — awaiting provider choice and keys |
| LLM (OpenAI-compatible, Anthropic, Google, local) | `ai_scribe/services/llm.py` | DEFERRED — awaiting provider choice and keys |
| Email (SMTP) | Django mail backend | NOT VERIFIED with a real mailbox in production settings |
| Google sign-in | `GOOGLE_CLIENT_ID` | NOT VERIFIED with a real client id |
| ABDM / ABHA | `abdm/` | BLOCKED — sandbox credentials and certification |
| FHIR R4 read API | `fhir/` | Off by default (`FHIR_ENABLED`); no conformance review |

## 6. Deployment shapes

| Shape | Files | Status |
|---|---|---|
| Native development | `scripts/dev.sh` (`npm run dev:all`): venv and bytecode cache outside the iCloud folder, Django on 8000, Vite on 5173 | Committed |
| Docker development | `compose.yaml` → `docker-compose.dev.yml` (project `hms-dev`): PostgreSQL 16 on `127.0.0.1:55432`, Redis, Django `runserver`; Celery only with `--profile workers` | **Uncommitted** on 2026-12-02 (`compose.yaml`, `.env.docker.example`, `scripts/docker/init-env.sh`, `docs/DOCKER.md` are untracked; `docker-compose.dev.yml`, `.dockerignore`, `development.py` modified). See [DOCKER.md](DOCKER.md) |
| Production | `docker-compose.prod.yml`: postgres:16-alpine, redis, backend (gunicorn), celery-worker, celery-beat, frontend, nginx (TLS, rate limits, private media) | Rehearsed only on local Docker with synthetic secrets (2026-10-26, 2026-11-18). **No real-host staging yet** |

CI (`.github/workflows/ci.yml`, `mobile.yml`): backend lint and tests (SQLite and PostgreSQL 16 service), frontend lint and build, Playwright E2E, security scan (Bandit, pip-audit, npm audit, Trivy), Docker build test, mobile analyze/test/debug APK. All passed on `0f33039` (2026-12-01). The deploy jobs are placeholders (`echo`).

## 7. Known architecture limitations

See [KNOWN_LIMITATIONS.md](KNOWN_LIMITATIONS.md). The main ones:

- No external integration has run with real credentials (section 5).
- No real-host staging deployment; CI deploy steps are placeholders.
- The web app still uses `/api/`; the cookie refresh path is `/api/auth/`, so a browser cannot use `/api/v1/` yet.
- The development folder is iCloud-synced and stalls Python and Node; every verification in this audit ran in a `git archive` copy.
- 11 `.pyc` files under `backend/**/__pycache__/` are tracked in git (e.g. `backend/config/__pycache__/urls.cpython-314.pyc`); they should be removed from the index in a separate change.
