# Local Docker Deployment Report — 2026-12-06

> Dated report: a **local staging rehearsal** on the owner's MacBook Air (M1, 8 GB), not a public or production deployment. Synthetic data only. Nothing was exposed beyond this Mac, no cloud resource was created, and no integration on hold was enabled.
> Related: [DOCKER.md](DOCKER.md) (development stack), [DEPLOYMENT_GUIDE.md](DEPLOYMENT_GUIDE.md), [STAGING_DEPLOYMENT.md](STAGING_DEPLOYMENT.md), [ROLLBACK_GUIDE.md](ROLLBACK_GUIDE.md).

Legend: **PASS** verified · **FAIL** tested and failed · **NOT TESTED** · **BLOCKED** waiting for a decision or an external dependency.

## Summary

The production-shaped stack (`docker-compose.prod.yml`, 7 containers) runs locally at **https://hms.localhost**, built from the CI-verified commit `51df389` (PR #11). It passes the 31 on-host checks and the public checks in LOCAL mode. The clinical workflow was walked over HTTPS with each role's own login, from hospital creation to discharge. Data survives a restart. An encrypted backup was taken and restored into a scratch database.

**Update (same day):** a local, test-only mail catcher (Mailpit) was added with the owner's approval.
- **Now passing:** the patient portal for an online-registered patient (email code, sign-in, join hospital, book and track an appointment) and staff invitations delivered by email.

**Update 2 (same day):** email routes were built on branch `feat/email-auth-fallback` (worktree `~/hms-auth-email`, based on `51df389`; **uncommitted**) and deployed locally as release `auth-email-1`. See §18.
- **Staff password reset:** without SMS, a code is sent by email.
- **Desk-registered patients:** the front desk sends a portal invitation by email.

Both now pass live.

**Still blocked:**
- **Google sign-in:** the frontend build embeds a developer client ID (known P0).

**Not tested:** the mobile apps against this stack.

## 1. Mac hardware and storage

| Check | Measured | Required (estimate) | Status |
|---|---|---|---|
| Model / processor | MacBookAir10,1, Apple M1, 8 cores (4 performance + 4 efficiency), arm64, macOS 26.7.3, Hypervisor available | arm64 with virtualization | PASS |
| Memory | 8 GB. At the start: about 38% free and 3.1 GB of 4 GB swap in use. At the end: **5.1 GB of 6 GB swap in use** | The stack uses about 0.5 GB inside a 4 GB VM | PASS with warning: the Mac is under memory pressure, so keep other heavy apps (Android emulator) closed |
| Free disk | 25 GB before, **22 GB after** | About 3–5 GB | PASS with warning: Colima's disk is 11 GB and may grow to 40 GB |
| Ports | 80, 443 and 8000 free; **5432 held by Homebrew PostgreSQL 17** | 80/443 plus database and backend ports | PASS, using 55440 (database) and 58000 (backend) |

## 2. Docker environment

| Item | Result | Status |
|---|---|---|
| Engine | Colima (VZ, virtiofs), Docker CLI 29.9.2, Compose 5.6.1. Docker Desktop is not installed. | PASS |
| VM size | Was 4 CPU / **6 GB** / 40 GB. **Changed to 4 GB memory** with approval (`colima start --memory 4`). | PASS |
| Existing objects before the deployment | No containers. Volumes `hms-dev_*` (3) and `hms-rc_*` (5). 17 images; postgres, redis and nginx base images already present. | Left untouched |
| Build cache | 9.2 GB, mostly from earlier sessions (6.6 GB reclaimable). Not pruned. | — |

## 3. Initial Git state (project folder)

- Branch `ui/redesign-2026-10-25` at `0f33039`: 74 modified, 36 deleted, 28 untracked (other sessions' work plus the PR #11 files).
- `.git/index.lock`: 0 bytes, dated 2 Dec 00:29, no git process running. Still present; not removed.
- None of this was touched. The deployment was built from a separate copy of commit `51df389` (`git archive` from the `~/hms-cicd-wt` worktree) in `~/hms-local-2026-12-06`, so the iCloud project folder and its uncommitted work were not used.
- An older copy at `~/hms-local` (27 Oct, with its own `.git` and `.env`) was found and left alone.

## 4. Docker architecture used

The production compose file under the project name `hms-local`:

```
browser ──https──> nginx (TLS, :443/:80) ──> frontend (nginx, built React app)
                                       └──> backend (gunicorn, 2 workers) ──> postgres 16
                                                                         └──> redis 7 <── celery worker / beat
```

Production settings apply: `DEBUG=False`, HTTPS redirect, Secure cookies, HSTS, CSP, development sign-in off, and no mock AI providers. The certificate is self-signed for `hms.localhost`. Under that name, HSTS applies only to `hms.localhost`, not to plain `localhost`.

## 5. Services deployed

| Container | Image | Memory used / limit |
|---|---|---|
| hms-nginx-prod | nginx:alpine | 5 MB / 256 MB |
| hms-frontend-prod | hms-frontend:51df389 (116 MB) | 5 MB / 256 MB |
| hms-backend-prod | hms-backend:51df389 (608 MB) | 188 MB / 2 GB |
| hms-celery-worker-prod | same | 161 MB / 2 GB |
| hms-celery-beat-prod | same | 89 MB / 512 MB |
| hms-postgres-prod | postgres:16-alpine | 62 MB / 2 GB |
| hms-redis-prod | redis:7-alpine | 4 MB / 1 GB |
| **Total** | | **about 0.5 GB** |

Volumes: `hms-local_postgres_prod_data`, `hms-local_redis_prod_data`, `hms-local_media`, `hms-local_staticfiles`, `hms-local_app_logs`.

## 6. Environment configuration

`~/hms-local-2026-12-06/.env.production` (mode 600) was generated by `scripts/ci/synthetic-prod-env.sh` and is not in any repository. Secrets are random; provider values are placeholders. Values are not reproduced here.

| Setting | Value |
|---|---|
| `DOMAIN_NAME`, `ALLOWED_HOSTS` | `hms.localhost` |
| `POSTGRES_HOST_PORT`, `BACKEND_HOST_PORT` | 55440, 58000 (both 127.0.0.1 only) |
| `STAFF_LOGIN_REQUIRE_OTP` / `PATIENT_OTP_DELIVERY` / `OTP_PROVIDER` | False / off / disabled |
| `AI_SCRIBE_ENABLED` | False (no speech-to-text or LLM provider registered) |
| E-mail | At first an `smtp.invalid` placeholder. Then `EMAIL_HOST=mailpit`, `EMAIL_PORT=1025`, `EMAIL_USE_TLS=False`, pointing at the local Mailpit container, which catches mail and never delivers it. The previous file is kept as `.env.production.before-mailpit`. |
| `GOOGLE_CLIENT_ID` | placeholder |
| Payments | desk only; no gateway exists in the code |
| `ADMIN_INVITE_CODE` | unset, so Admin self-registration is refused |

## 7. Local URLs

| URL | Purpose |
|---|---|
| https://hms.localhost/ | Web app (accept the self-signed certificate, or trust `ssl/fullchain.pem`) |
| https://hms.localhost/health/ready/ | Readiness (database and cache) |
| https://hms.localhost/`<ADMIN_URL>` | Django admin (path is in `.env.production`) |
| 127.0.0.1:55440 | PostgreSQL (local only) |

## 8. Container status — PASS

`scripts/deploy/deploy.sh 51df389` exited 0 (deployed and verified). All 7 services are healthy; celery-beat has no health check and is running. This held again after a restart.

## 9. Database and Redis — PASS

- **Database:** PostgreSQL 16.0, 207 migrations applied to a new empty database. The worker and beat do not migrate.
- **Persistence:** row counts were the same before and after `docker compose restart`: 2 hospitals, 2 patients, 3 invoices, 1 lab test, 1 imaging study, 1 admission.
- **Redis:** refuses unauthenticated clients. A cache write and read from the backend works. The Celery worker answers `inspect ping` (1 node online).

## 10. Backend and frontend

| Check | Status |
|---|---|
| `verify_host.sh`: 31/31 (`check --deploy` clean, Secure cookies, HSTS, ports bound to loopback, log rotation) | PASS |
| `verify_public.sh hms.localhost` in LOCAL mode: TLS, TLS 1.0/1.1 refused, HTTP→HTTPS redirect, security headers, `/media/` 404, schema needs sign-in, login answers JSON | PASS (closed-port checks skipped on loopback) |
| Web app: `index.html`, JS (469 kB) and CSS (82 kB) served; `/login` deep link 200; Django admin static CSS 200 | PASS |
| Headless Chrome (throwaway profile) renders the sign-in page. No CORS, CSRF or script errors in the console. | PASS |
| Staff sign-in through the API over HTTPS with CSRF and Origin checks (all 11 synthetic staff) | PASS |
| Interactive sign-in by typing into the browser form | NOT TESTED (headless render only) |
| Google sign-in: console shows "The given origin is not allowed for the given client ID". The image embeds the hard-coded developer client ID from `PatientLogin.jsx`, and `Dockerfile.frontend` has no `VITE_GOOGLE_CLIENT_ID` build argument. | **BLOCKED** (P0, needs the hospital's client ID plus a build argument) |
| Sign-in rate limit: a burst of logins got HTTP 429 | PASS (expected protection) |

## 11. Functional workflow (synthetic, over HTTPS, each role's own login)

Hospital A was used for the workflow and hospital B for isolation.

| # | Step | Result |
|---|---|---|
| 1 | Admin self-registration without an invite code refused (403) | PASS |
| 1 | Platform superuser via `createsuperuser`. Two hospital Admin accounts created with the Django shell (equivalent to Django admin, `DEPLOYMENT.md` §5). Each Admin signed in and **created its hospital through the API** (201). | PASS |
| 2 | Staff onboarding: Admins invited 10 staff (receptionist, doctor, nurse, 2 lab, radiology, pharmacist, billing; B: receptionist, doctor). The invite returns the link when email fails (`emailed=false`). Each invitation was accepted through the API. | PASS 10/10 |
| 2 | Invite with a department **name** instead of an ID returns **HTTP 500** instead of 400 | FAIL at `51df389`; **fixed** in `auth-email-2` (§18) |
| 3 | Patient registration by reception (UHID `H1-2026-000001`) | PASS |
| 4 | Appointment booked; check-in issues queue token and visit | PASS |
| 5 | Doctor workflow: diagnosis, prescription; reception refused clinical write (403) | PASS |
| 6 | Nurse records vitals | PASS |
| 7 | Lab: order → collect → dispatch → receive → process → result → same technician cannot verify (403) → second technician verifies → release | PASS 8/8 |
| 8 | Radiology: chest X-ray ordered → performed → image uploaded (multipart) → doctor downloads the same bytes through the API → `/media/` not served (404) → doctor reports | PASS 6/6 |
| 9 | Pharmacy: medicine stock added; dispensing against the prescription; total ₹13.50; stock 100→91 | PASS |
| 10 | OPD billing: invoice ₹313.50, cash payment, status Paid | PASS |
| 11 | IPD: ward, room and bed created; nurse put on ward duty; admission; bed allocated; progress note; discharge started; summary written and finalized; discharge refused before checklist and bill (400); checklist; bed price (a back-dated price was correctly refused); final bill ₹1,000 from the price list; paid; discharged; bed back to Available | PASS 18/18 |
| 12 | Hospital isolation: B staff get 404 for A's patient and invoice and 403 for A's imaging; B's patient list excludes A; a B login with A's `X-Hospital-ID` is refused (403) | PASS 5/5 |
| 13 | Patient portal, first run without email: a self-registered patient gets "Email is not verified" at sign-in. Bypassing it in the database would fake the result, so this was not done. | BLOCKED, then retested below |
| 13 | **Patient portal with Mailpit** (patient who registered online): code requested and delivered; wrong code refused (401); correct code verifies; sign-in with email and password; profile; joins hospital A; booking options show only that hospital; 32 free slots tomorrow; books online; portal shows the appointment (2026-12-07, Scheduled); cannot read another patient (404), sees no other patient's lab results, cannot order tests (403) | **PASS 14/14** |
| 13 | **Desk-registered patient → portal**: the email code works only for an existing patient login. Self-registration is refused when the phone matches a hospital record. The remaining routes are SMS code (on hold) and Google (blocked). | **BLOCKED** (product gap while SMS and Google are off; see §14) |
| 2 | **Staff invitation by email** (Mailpit): `emailed=true`; email "You are invited to Synthetic General Hospital A" with a link to `https://hms.localhost/staff-invite/…`; link sets the password; the same link is refused a second time (400); the new Compounder signs in | **PASS 5/5** |
| 2 | **Staff password reset**: `POST /api/auth/password/reset/` → 503 "Password reset by SMS is not configured". Reset is SMS-only (Twilio Verify), with no email option. | **BLOCKED** (SMS on hold) |
| — | Rate limiting during testing: after many scripted requests from one address, anonymous auth calls got 429 (100/hour). The counters were not cleared; the test was repeated after the window reset. | PASS (expected protection) |

## 12. Android and iOS connectivity — NOT TESTED

- The apps take their address from `--dart-define=API_ORIGIN=…`. The defaults are `http://10.0.2.2:8000` on the Android emulator and `http://localhost:8000` on the iOS simulator (`hospital-automate-mobile/lib/core/config/api_config.dart`). No mobile configuration was changed.
- This stack accepts only `https://hms.localhost` with a self-signed certificate. The direct backend port (127.0.0.1:58000) answers **400** for host `10.0.2.2` or `localhost`.
- So the apps cannot use this stack without one of these changes:
  - (a) the development stack in [DOCKER.md](DOCKER.md), on HTTP port 8000, which the apps already support;
  - (b) trusting the local certificate on the simulator, plus a host name the emulator can resolve.
- Running the emulator was also avoided because the Mac was already swapping.

## 13. Backup, restore and rollback

| Check | Status |
|---|---|
| `backup.sh create`: encrypted database (119 KB) and media (460 B) files, mode 600, in `~/hms-local-2026-12-06/backups/` | PASS |
| `backup.sh verify`: decrypts and checks | PASS |
| `backup.sh restore-check`: restored into the scratch database `hms_restore_check` in 3 s; 152 tables / 207 migrations, same as live; scratch database dropped. This compares tables and migrations, not individual rows. | PASS |
| Restore into a new database and switch | NOT TESTED locally (procedure: [ROLLBACK_GUIDE.md](ROLLBACK_GUIDE.md) case C) |
| Automatic image rollback (`deploy.sh` exit 3) | NOT TESTED locally; CI rehearses it on every run |

## 14. Known limitations and findings

1. **Email-dependent flows** pass locally through Mailpit (test only). A real host needs a real SMTP account.
   - **Desk-registered patients:** while SMS and Google are off, they have no way into the portal. Options: enable SMS OTP later, configure Google, or a product change such as staff sending a portal invitation by email.
   - **Staff password reset:** SMS-only, so unavailable while Twilio is on hold. An Admin can resend the staff invitation instead (`POST /api/users/<id>/invite/`; not tested).
2. **Google sign-in** (BLOCKED, P0): the frontend embeds a developer client ID. Fixing it needs a build argument in `Dockerfile.frontend`, removal of the fallback in `PatientLogin.jsx`, and the hospital's own client ID for its origin.
3. **Minor defect, fixed in §18 (release `auth-email-2`):** `POST /api/users/invite/` with a non-numeric `department` raised `ValueError` in `users/staff_invite.py` `_invite_fields` and returned 500. The same bug was in `PATCH /api/users/<id>/membership/`. Both now return a 400 field error.
4. **Mobile apps** cannot use the production-shaped local stack directly (§12).
5. **Self-signed certificate:** browsers warn until `ssl/fullchain.pem` is trusted. It expires 2027-01-05.
6. **Memory:** the Mac was swapping (5.1 GB of 6 GB) with the stack plus other apps. Stop the stack and Colima when not in use.
7. No real email, SMS, AI or payment traffic is possible by design.

## 15. Remaining tasks

- Decide how desk-registered patients and staff password resets should work while SMS is on hold. An email route would need a code change and approval.
- Fix the Google client ID build path (P0); needs approval. (The invite 500 is fixed on the branch, §18.)
- Test the mobile apps against the development stack, or a trusted certificate, once memory allows.
- Interactive browser sign-in test, for example the Playwright suite pointed at `https://hms.localhost`.
- Optional: rehearse a restore into a new database and a rollback locally.
- Clean-up when finished: commands below (they do not delete data unless the last command is run).

## 16. Commands

Run from `~/hms-local-2026-12-06`. Always set `HMS_RELEASE`; without it Compose looks for `hms-backend:latest`, which does not exist. The running release is recorded in `.hms_release`.

```bash
cd ~/hms-local-2026-12-06
export COMPOSE_PROJECT_NAME=hms-local HMS_RELEASE=$(grep '^RELEASE=' .hms_release | cut -d= -f2)   # now auth-email-1 (§18); 51df389 before
dc() { docker compose --env-file .env.production -f docker-compose.prod.yml "$@"; }

colima start --memory 4                 # Docker engine (if stopped)
dc up -d --no-build --wait              # start (data kept in hms-local_* volumes)
dc ps                                   # status
dc logs --tail 100 backend              # logs (also nginx, celery-worker, postgres)
dc restart                              # restart, keeps data
dc stop                                 # stop, keeps containers and data
colima stop                             # free the Mac's memory

BACKUP_DIR=$PWD/backups scripts/deploy/backup.sh create                     # backup
BACKUP_DIR=$PWD/backups scripts/deploy/backup.sh restore-check backups/<file>.sql.gz.enc
BACKUP_DIR=$PWD/backups scripts/deploy/backup.sh restore backups/<file>.sql.gz.enc <NEWDB>  # never over the live DB

HMS_IMAGE_SOURCE=local BACKUP_DIR=$PWD/backups scripts/deploy/deploy.sh 51df389   # redeploy (backs up first)
scripts/deploy/verify_host.sh
HMS_CONNECT_IP=127.0.0.1 HMS_CA_FILE=$PWD/ssl/fullchain.pem scripts/deploy/verify_public.sh hms.localhost

open http://127.0.0.1:8025              # Mailpit inbox (local test mail only)
docker stop hms-local-mailpit           # stop Mailpit (start: docker start hms-local-mailpit)
# Undo Mailpit: docker rm -f hms-local-mailpit; cp -p .env.production.before-mailpit .env.production; dc up -d --no-build --wait

dc down                                 # remove containers and network, KEEP volumes
# dc down -v                            # DELETES all local data; only on purpose
```

**Rolling back configuration:**
- The deployment lives only in `~/hms-local-2026-12-06` and the `hms-local_*` volumes and images. Stopping it and deleting that folder removes it, and nothing in the project changes.
- To restore Colima's earlier VM size, run `colima stop && colima start --memory 6`.

## 17. Files and resources changed

| What | Change |
|---|---|
| Project repository | **Only this report** (`docs/LOCAL_DOCKER_DEPLOYMENT_REPORT.md`, new, uncommitted). No other project file was modified, staged or committed. |
| `~/hms-local-2026-12-06/` | New: copy of `51df389`, `.env.production` (synthetic), `ssl/` (self-signed), `backups/` (2 encrypted files), `.hms_release`, `.source-commit` |
| Colima | VM memory 6 GB → 4 GB |
| Mailpit (added with approval) | Container `hms-local-mailpit` (`axllent/mailpit:latest`, 64 MB limit) on `hms-prod-network`; web UI on 127.0.0.1:8025 only; SMTP reachable only from the containers. `.env.production` email lines changed; backup `.env.production.before-mailpit`. |
| Docker | Images `hms-backend:51df389` and `hms-frontend:51df389`; 7 containers; volumes `hms-local_*` (5); build cache from the two builds. Existing `hms-dev_*` and `hms-rc_*` volumes and older images untouched. |
| Local database content | Synthetic only: superuser `syn.superuser`, 2 Admins, 10 staff, 2 hospitals, 2 patients and their records. Passwords are random and were kept in a temporary file in the session scratch folder, which is not in the project. |

## 18. Update 2 — email routes while SMS is on hold (branch `feat/email-auth-fallback`)

Approved by the owner on 2026-12-06. The work was done in its own worktree (`~/hms-auth-email`, branch `feat/email-auth-fallback` from `51df389`). Nothing is committed or pushed. The project folder and other sessions' uncommitted changes were not touched.

### What changed

**Staff password reset**
- SMS (Twilio Verify) is still used when it is configured and the account has a mobile number.
- Otherwise a 6-digit code goes to the staff account's email.
- The code is stored only as an HMAC, expires in 5 minutes, allows 5 attempts and is used once. It is spent only after the new password is accepted.
- The reply never reveals whether an account exists, and patient accounts never get a staff reset email.
- `STAFF_PASSWORD_RESET_EMAIL=False` turns the email route off.
- The web and mobile screens are unchanged (same code and new-password form). The mobile message now says "mobile number or email address" in English and Hindi.

**Desk-registered patient → portal**
- A Receptionist or Admin, with the patient present, enters the patient's email in Patients → patient details → "Patient portal access" (`POST /api/patients/{id}/portal-invite/`).
- The set-password link is emailed to the patient only. The staff response contains no link or token.
- The patient sets a password at `/portal-invite/<uid>/<token>`. That marks the email verified, and they then sign in with email and password.
- Refused:
  - other roles (403);
  - another hospital (404);
  - an email already used by another account (400);
  - a patient whose portal is already active (409);
  - reuse of the link;
  - a staff link on this page, and a patient link on the staff invitation page.

Files: backend `users/staff_reset_email.py` (new), `users/portal_invite.py` (new), `users/views.py` (reset section only), `users/staff_invite.py` (accept refuses non-staff links), `users/urls.py`, `patients/views.py` (one action), `config/settings/base.py` (one setting), `config/tenancy_exemptions.py` (one entry), tests `users/test_email_fallbacks.py`. Web: `src/pages/PatientPortalInvite.jsx`, `src/components/patients/PortalInviteCard.jsx` (new), `App.jsx`, `services/api.js`, `pages/Patients.jsx`, `assets/i18n/hiPages.js`, test `src/__tests__/portalInvite.test.jsx`. Mobile: `lib/l10n/app_en.arb`, `app_hi.arb` and the generated localizations.

### Verification

| Check | Result |
|---|---|
| New backend tests (19) | PASS (they failed before the code was written) |
| Full backend suite, SQLite | **PASS 1588** (38 skipped); PostgreSQL run left to CI |
| Web: vitest 282 (4 new), production build, lint 0 errors (none in changed files) | PASS |
| Mobile: `flutter analyze` clean; full `flutter test` 783 | PASS |
| Local deploy `auth-email-1`: backup first, no migrations, 31/31 host checks | PASS |
| Live: staff reset email delivered → wrong code 400 → right code 200 → reused code 400 → sign-in with new password 200, old password 401 | PASS |
| Live: unknown account gets the same answer | Not re-checked live: the per-address limit (3 reset requests/hour) answered 429, as designed. Covered by a unit test. |
| Live: receptionist invites Asha (desk patient) → email with link (no link in staff response) → doctor refused (403) → page served → staff endpoint refuses the patient link → password set → link reuse refused → Asha signs in → sees her released CBC, reported X-ray and appointment → second invitation refused (409) | **PASS 14/14** |
| Headless Chrome: `/portal-invite/…` renders and explains an invalid link, no console errors | PASS |

### Residual risks and open items

- **Insider risk:** a receptionist could type their own address and gain portal access to a desk patient's records. Mitigations:
  - the action is limited to Receptionist and Admin;
  - each invitation is audited (`patients.portal_invite.sent`, `…accepted`);
  - the card tells staff to confirm identity and email in person.
  - Consider an Admin review of these audit events, or a notice to the patient's phone once SMS is enabled.
- **Mobile parity:** the staff "Send portal invitation" action exists only on the web. Patients can use the mobile app after setting the password from the email link.
- The pending login created by an invitation counts as an existing portal account. Self-registration with that patient's phone stays refused, as before.
- **Rollback:** previous release `51df389` (images present); command in §16 (`deploy.sh 51df389`).

### Fix: department validation (release `auth-email-2`, same branch)

Approved by the owner ("3").
- **Change:** a shared check `department_in_hospital()` in `users/staff_admin.py` is used by both staff invitation (`staff_invite.py`) and membership update (`staff_admin.py`). A name, fraction, list, boolean or another hospital's department is now a 400 field error. A numeric id sent as text still works.
- **Tests:** 4 new tests in `users/test_staff_invite.py`. They failed (2 errors) before the fix.
- **Results:**
  - full backend suite **1592 OK** (38 skipped);
  - `ruff` with the CI rule set: clean;
  - local deploy `auth-email-2`: backup first, no migrations, host checks pass;
  - live: `department` `"General"`, `"1.5"` and `["x"]` each return 400 "Choose a department of this hospital from the list.", with no new entry in the server error log.

### GitHub CI for the branch (PR #12, draft)

Commits `498acc5` (feat) and `32a69a2` (fix) were pushed with the owner's approval as draft PR #12 into `master`. It is stacked on #11, so merge order is #10 → #11 → #12. Nothing was merged.

All 10 checks passed on 2026-12-06 (runs 47635775855 CI Pipeline, 47635775917 Mobile CI, 47635775918 Mobile integration):
- Backend Tests, **including PostgreSQL**;
- E2E (Playwright);
- Docker Build Test (production-stack deploy, backup/restore and rollback rehearsal);
- Flutter test and Android build;
- iOS release build;
- Android emulator role walk;
- Security Scan and Trivy;
- backend and frontend lint.
