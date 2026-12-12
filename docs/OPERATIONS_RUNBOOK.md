# Operations Runbook

**Last verified:** 2026-12-02 against `0f33039` (procedures checked against the code; none was run on a live system — there is no production or real staging host yet).

Day-to-day procedures. Deployment, backup and upgrade steps are in `DEPLOYMENT.md`; deeper recovery procedures are in `DISASTER_RECOVERY.md` and `ROLLBACK_STRATEGY.md`.

## Daily checks

| Check | How | Healthy |
|---|---|---|
| Liveness / readiness | `curl -fsS https://<host>/health/ready/` | `"status": "ready"`, database and cache healthy |
| Containers | `docker compose -f docker-compose.prod.yml ps` | All up; backend healthy |
| Backup ran | Newest file in the backup directory is dated today | Present; `backup.py verify` passes |
| Errors | `docker compose ... logs --since 24h backend \| grep -E "ERROR\|Traceback"` | None unexplained |
| Notification failures | `GET /api/notifications/deliveries/?status=failed` (Admin) | None, or explained (e.g. provider outage) |
| Lockouts / sign-in failures | Audit actions `auth.staff_login.failed` | No bursts from one IP |

## Common tasks

### Add a new staff member

Staff join only by invitation (the "Create Account → Approve" flow was removed on 2026-10-28). The hospital Admin, or a Hospital Manager for every role except Admin and Hospital Manager, opens **Admin → Users → Invite**, enters the person's details and role, and sends the invitation (`POST /api/users/invite/`; resend with `POST /api/users/{user_id}/invite/`). The person sets a password from the emailed link. Accepting a Doctor or Nurse invite creates or links their Doctor/Nurse record. Invitation email needs a working SMTP account (NOT VERIFIED with real credentials).

### Remove someone's access

**Admin → Users → Remove Access** deactivates the membership for this hospital immediately and their next API call for that hospital is refused. Removing a person's *last* hospital membership also signs out all their device sessions. A signed-in user can end their own sessions (`GET /api/auth/sessions/`, `POST /api/auth/sessions/{id}/revoke/`, `POST /api/auth/logout-all/`); a signed-out device's access token is refused on its next request. Production access tokens live 10 minutes.

### Unlock an account

Failures lock an account for 15 minutes. Since 2026-11-19 (S-L2) failures count against the typed identifier (`staff-login-failures:<identifier, lower-case>`) **and** against each matching account (`login-failures-account:<user id>:<join time>`, see `users/security.py`), so clearing only the first key does not unlock the account. The simplest safe options are to wait 15 minutes or let the user reset their password. (Clearing keys by hand was not re-tested on 2026-12-02.)

### Patient wants to stop sharing records

The patient uses **Consent → Stop Sharing** in the patient portal (web `/patient/consent`, mobile Consent page). Staff at the source hospital can also call `POST /api/consent/shares/{id}/revoke/`. The recipient loses access immediately; the access log remains.

### Patient opts out of SMS or voice

Patients choose their contact channels themselves in the portal. Staff can record it with `POST /api/notifications/consents/revoke/ {patient, purpose: "notifications_sms"}`. The newest answer wins. (SMS, WhatsApp and voice sending are DEFERRED until credentials exist; attempts are logged as skipped.)

### Correcting clinical data

Edit through the normal screens; every change keeps old → new values in the audit log. A finalized discharge summary cannot be edited; add a discharge note instead. MAR outcomes cannot be edited.

### Reading the audit trail

**Admin → Audit log** (`/admin/audit`, web and mobile) or `GET /api/audit/audit-logs/?hospital=<id>` (Admin role).

## Incidents

| Symptom | Likely cause | Action |
|---|---|---|
| AI scribe says "AI service is not configured" | No provider key, or provider down | Document manually; configure `AI_SCRIBE_*` / provider keys. Nothing is written to the record on failure. |
| Staff can't sign in: "requires a one-time code" / OTP 503 | Twilio Verify not configured or down | Fix the Twilio credentials. As a temporary emergency measure an operator may set `STAFF_LOGIN_REQUIRE_OTP=False` and restart backend; record the decision. |
| Users see "You are not a member of that hospital" | Stale hospital selection | Sign out and back in; the switcher resets to a valid hospital |
| `/health/ready/` database unhealthy | PostgreSQL down or credentials wrong | `docker compose logs postgres`; check `DATABASE_URL` |
| Celery tasks not running | Worker or beat stopped | `docker compose up -d celery-worker celery-beat`; the only scheduled tasks are OTP and audit cleanup |
| Suspected data exposure | — | Preserve logs; pull audit rows for the user or IP; rotate secrets (`DJANGO_SECRET_KEY` invalidates sessions; replace the JWT keys); follow your breach-notification duties under the DPDP Act |

## Developer environment notes

- **The repo is on an iCloud-synced Desktop**, which evicts files and makes Python and Node stall or run very slowly. Move the project to a non-synced folder, such as `~/code/`. Until then, run Python with an out-of-tree cache:

  ```bash
  PYTHONPYCACHEPREFIX=/tmp/hms-pycache python manage.py ...
  ```

  If `backend_env` keeps stalling, create a fresh virtualenv outside iCloud and install `requirements-lock.txt`.
- **Local start:** `npm run dev:all` (`scripts/dev.sh`) keeps the virtualenv and bytecode cache outside iCloud. Docker alternative: [DOCKER.md](DOCKER.md) (uncommitted on 2026-12-02).
- **Tests:** `cd backend && python manage.py test --settings=config.settings.testing` (run serially; ~1,569 tests, about 80 s on 2026-12-02). Both SQLite and PostgreSQL work: point a settings override at a scratch PostgreSQL database.
- **Regenerate API docs:** `python scripts/generate_api_docs.py`.
- **Frontend:** `npm run dev` (proxy target via `VITE_PROXY_TARGET`), `npm run lint`, `npm run build`.
