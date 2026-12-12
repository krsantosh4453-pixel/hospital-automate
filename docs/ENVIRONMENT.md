# Environment Variables

**Last verified:** 2026-12-02 against branch `ui/redesign-2026-10-25` at `0f33039`.

This page was regenerated from the code. The variable list is every name read through `os.environ` in `backend/` (excluding tests) plus every name in `.env.example` and `.env.production.example`: 134 variables. "Read in" lists up to four files; "—" means the variable is used only by Docker Compose, nginx, the Vite build or the test runner. The 2026-10-06 version of this page (in git history) listed `JWT_SECRET_KEY`, `GOOGLE_CLIENT_SECRET`, `CSRF_TRUSTED_ORIGINS`, `API_BASE_URL` and `POSTGRES_HOST/PORT`, which no current code reads, and missed about 67 variables that the code does read.

Templates:
- `.env.example` — development (copy to `.env` in the repository root; `backend/config/settings` loads it).
- `.env.production.example` — production (copy to `.env.production`; used by `docker-compose.prod.yml`).
- `.env.docker.example` — Docker development stack (**uncommitted on 2026-12-02**; created by `scripts/docker/init-env.sh`, see [DOCKER.md](DOCKER.md)).

**Never commit a filled-in `.env`.** The development `.env` on the owner's machine holds real provider credentials; this audit did not read or copy it.

## What production refuses to start without

Verified in `backend/config/settings/production.py` on 2026-12-02:

1. `DJANGO_SECRET_KEY`, `ALLOWED_HOSTS` (not `*`), `DATABASE_URL`, `REDIS_URL`, `CORS_ALLOWED_ORIGINS`.
2. `EMAIL_HOST_USER` and `EMAIL_HOST_PASSWORD`.
3. `JWT_PRIVATE_KEY` and `JWT_PUBLIC_KEY` (matching unencrypted RSA PEM keys; tokens are RS256, access 10 minutes, refresh 1 day).
4. `GOOGLE_CLIENT_ID`.
5. Twilio Verify (`TWILIO_ACCOUNT_SID`, `TWILIO_API_KEY`, `TWILIO_API_SECRET`, `TWILIO_VERIFY_SERVICE_SID`) **only when SMS OTP is in use**: `STAFF_LOGIN_REQUIRE_OTP=True` (the default) or `PATIENT_OTP_DELIVERY=sms` (the default). To run without Twilio, set `STAFF_LOGIN_REQUIRE_OTP=False` and `PATIENT_OTP_DELIVERY=off`.
6. With `HL7_ENABLED=True`: `HL7_IP_WHITELIST` and `HL7_API_KEY`. With `ABDM_ENABLED=True`: the four ABDM variables.

Production forces `AI_SCRIBE_ALLOW_MOCK_PROVIDERS=False` and disables the development sign-in (`DEV_LOGIN_*`).

## Integrations awaiting credentials

Twilio (Verify, SMS, WhatsApp, voice), the speech-to-text provider (Whisper) and the LLM provider are **DEFERRED / ON HOLD** until the owner supplies them. No variable in those groups has been exercised against a real provider.

## Django core and hosting

| Variable | Read in (non-test code, paths under `backend/`) | In example file | Notes |
|---|---|---|---|
| `ADMIN_URL` | `config/settings/production.py` | dev prod |  |
| `ALLOWED_HOSTS` | `config/settings/production.py` | dev prod | Required in production; `*` is refused. |
| `DEBUG_TOOLBAR` | `config/settings/development.py` | — |  |
| `DEV_EXTRA_ALLOWED_HOSTS` | `config/settings/development.py` | — |  |
| `DJANGO_ENV` | `config/settings/__init__.py` | dev |  |
| `DJANGO_EXTENSIONS` | `config/settings/development.py` | — |  |
| `DJANGO_SECRET_KEY` | `config/settings/development.py` `config/settings/e2e.py` `config/settings/production.py` | dev prod | Required in production (startup fails without it). |
| `DJANGO_SETTINGS_MODULE` | `config/asgi.py` `config/celery.py` `config/settings/__init__.py` `config/settings/development.py` | — |  |
| `DOMAIN_NAME` | — (compose, nginx, frontend or tests only) | dev prod |  |
| `FRONTEND_URL` | `config/settings/base.py` `users/staff_invite.py` | — |  |
| `GUNICORN_WORKERS` | — (compose, nginx, frontend or tests only) | prod |  |
| `MONITORING_ENABLED` | `config/settings/production.py` | — |  |
| `SENTRY_DSN` | `config/settings/production.py` | dev prod |  |
| `SENTRY_ENVIRONMENT` | `config/settings/production.py` | dev |  |
| `SENTRY_PROFILES_SAMPLE_RATE` | `config/settings/production.py` | dev |  |
| `SENTRY_TRACES_SAMPLE_RATE` | `config/settings/production.py` | dev |  |
| `TRUSTED_PROXY_COUNT` | `config/client_ip.py` `config/settings/base.py` `config/settings/production.py` `users/security_settings.py` | prod | Production default 1 (nginx); used for client IP in rate limits and audit. |

## Database

| Variable | Read in (non-test code, paths under `backend/`) | In example file | Notes |
|---|---|---|---|
| `DATABASE_URL` | `config/settings/production.py` | dev | Required in production. In development, used when set (Docker stack); SQLite otherwise. |
| `DB_STATEMENT_TIMEOUT_MS` | `config/settings/production.py` | — | Production PostgreSQL statement timeout, default 30000. |
| `E2E_DB_PATH` | `config/settings/e2e.py` | — |  |
| `E2E_OTP_LOG` | `config/settings/e2e.py` | — |  |
| `POSTGRES_DB` | — (compose, nginx, frontend or tests only) | dev prod |  |
| `POSTGRES_PASSWORD` | — (compose, nginx, frontend or tests only) | dev prod |  |
| `POSTGRES_USER` | — (compose, nginx, frontend or tests only) | dev prod |  |
| `REQUIRE_ROW_LOCK_TESTS` | — (compose, nginx, frontend or tests only) | — | Tests: `1` fails instead of skipping PostgreSQL row-lock tests. |
| `TEST_DATABASE_URL` | — (compose, nginx, frontend or tests only) | — |  |

## Redis and Celery

| Variable | Read in (non-test code, paths under `backend/`) | In example file | Notes |
|---|---|---|---|
| `CELERY_BROKER_URL` | `config/settings/development.py` `config/settings/production.py` | dev |  |
| `CELERY_RESULT_BACKEND` | `config/settings/development.py` `config/settings/production.py` | dev |  |
| `CELERY_TASK_ALWAYS_EAGER` | `config/settings/development.py` | — |  |
| `CELERY_WORKER_CONCURRENCY` | `config/settings/production.py` | dev prod |  |
| `REDIS_PASSWORD` | — (compose, nginx, frontend or tests only) | dev prod |  |
| `REDIS_URL` | `config/settings/development.py` `config/settings/production.py` | dev | Required in production. Redis is a hard dependency there: with Redis down every API request returned 500 in the 2026-11-19 load test (LOAD_TEST.md). |

## Security headers, CORS, API docs

| Variable | Read in (non-test code, paths under `backend/`) | In example file | Notes |
|---|---|---|---|
| `API_DOCS_PUBLIC` | `config/settings/base.py` `config/settings/production.py` | prod | Production default `False`: schema/Swagger/ReDoc for platform admins only. |
| `CORS_ALLOWED_ORIGINS` | `config/settings/production.py` | dev prod | Required in production. |
| `CSP_REPORT_ONLY` | `config/settings/production.py` | — |  |
| `CSP_REPORT_URI` | `config/settings/production.py` | — |  |
| `SECURE_HSTS_INCLUDE_SUBDOMAINS` | — (compose, nginx, frontend or tests only) | dev | Listed in `.env.example` but not read by any code. |
| `SECURE_HSTS_PRELOAD` | — (compose, nginx, frontend or tests only) | dev | Listed in `.env.example` but not read by any code (HSTS is set in production settings). |
| `SECURE_HSTS_SECONDS` | `config/settings/production.py` `users/security_settings.py` | dev prod |  |
| `SECURE_SSL_REDIRECT` | `config/settings/production.py` `users/security_settings.py` | dev prod |  |

## Tokens and sign-in

| Variable | Read in (non-test code, paths under `backend/`) | In example file | Notes |
|---|---|---|---|
| `ADMIN_INVITE_CODE` | `config/settings/base.py` `config/settings/development.py` `config/settings/e2e.py` `config/settings/production.py` | — |  |
| `DEV_LOGIN_EMAIL` | `config/settings/base.py` `users/dev_login.py` | dev |  |
| `DEV_LOGIN_ENABLED` | `config/settings/base.py` `users/dev_login.py` `users/security_settings.py` | dev | Development shared sign-in; forced off in production. |
| `DEV_LOGIN_MOBILE` | `config/settings/base.py` `users/dev_login.py` | dev |  |
| `DEV_LOGIN_PASSWORD` | `config/settings/base.py` `users/dev_login.py` | dev |  |
| `GOOGLE_API_KEY` | `ai_scribe/services/llm.py` | — |  |
| `GOOGLE_APPLICATION_CREDENTIALS` | `ai_scribe/services/stt.py` | — |  |
| `GOOGLE_CLIENT_ID` | `config/provider_checks.py` `config/settings/base.py` `config/settings/development.py` `config/settings/e2e.py` | dev prod | Required in production (startup check). Google sign-in NOT VERIFIED with a real client. |
| `JWK_URL` | `config/settings/base.py` `config/settings/production.py` | — |  |
| `JWT_AUDIENCE` | `config/settings/production.py` | prod |  |
| `JWT_ISSUER` | `config/settings/production.py` | prod |  |
| `JWT_KEY_ID` | `config/settings/production.py` | — |  |
| `JWT_PRIVATE_KEY` | `config/settings/production.py` | prod | Required in production: unencrypted RSA PEM; tokens are RS256. |
| `JWT_PUBLIC_KEY` | `config/settings/production.py` | prod | Required in production; must match the private key. |
| `OTP_PROVIDER` | `config/settings/development.py` `config/settings/production.py` `users/views.py` | prod | Production: `twilio` or `disabled` (default `twilio` only when Verify credentials are complete). |
| `PATIENT_OTP_DELIVERY` | `config/settings/base.py` `config/settings/development.py` `config/settings/production.py` `users/patient_auth.py` | prod | `sms` or `off` in production; development also accepts `console`/`cache`. |
| `STAFF_LOGIN_REQUIRE_OTP` | `config/settings/base.py` `config/settings/production.py` `users/security_settings.py` `users/security.py` | dev prod | Production default `True`. With `True` (or `PATIENT_OTP_DELIVERY=sms`) production refuses to start without the four Twilio Verify variables. |

## Email

| Variable | Read in (non-test code, paths under `backend/`) | In example file | Notes |
|---|---|---|---|
| `DEFAULT_FROM_EMAIL` | `config/settings/development.py` `config/settings/production.py` `users/patient_auth.py` | dev prod |  |
| `EMAIL_BACKEND` | `config/provider_checks.py` `config/settings/development.py` `notifications/services/providers.py` `users/patient_auth.py` | — |  |
| `EMAIL_HOST` | `config/settings/development.py` `config/settings/production.py` `notifications/services/providers.py` | dev prod |  |
| `EMAIL_HOST_PASSWORD` | `config/settings/development.py` `config/settings/production.py` | dev prod | Required in production. |
| `EMAIL_HOST_USER` | `config/settings/development.py` `config/settings/production.py` | dev prod | Required in production (with `EMAIL_HOST_PASSWORD`). |
| `EMAIL_PORT` | `config/settings/development.py` `config/settings/production.py` | dev prod |  |
| `EMAIL_TIMEOUT` | `config/settings/base.py` | dev |  |
| `EMAIL_USE_SSL` | `config/provider_checks.py` `config/settings/development.py` | — |  |
| `EMAIL_USE_TLS` | `config/provider_checks.py` `config/settings/development.py` `config/settings/production.py` | dev prod |  |

## Twilio, SMS, WhatsApp, voice, push (DEFERRED)

| Variable | Read in (non-test code, paths under `backend/`) | In example file | Notes |
|---|---|---|---|
| `FIREBASE_CREDENTIALS_PATH` | `config/settings/production.py` | dev |  |
| `PUSH_NOTIFICATION_PROVIDER` | `config/settings/production.py` | dev |  |
| `SMS_PROVIDER` | `config/settings/development.py` `config/settings/production.py` | dev |  |
| `TWILIO_ACCOUNT_SID` | `config/provider_checks.py` `config/settings/development.py` `config/settings/production.py` `notifications/services/providers.py` | dev prod | Twilio Verify needs ACCOUNT_SID, API_KEY, API_SECRET, VERIFY_SERVICE_SID. **Never exercised with real credentials** (ON HOLD). |
| `TWILIO_API_KEY` | `config/settings/development.py` `config/settings/production.py` `notifications/services/providers.py` `users/twilio_verify.py` | dev prod |  |
| `TWILIO_API_SECRET` | `config/settings/development.py` `config/settings/production.py` `notifications/services/providers.py` `users/twilio_verify.py` | dev prod |  |
| `TWILIO_AUTH_TOKEN` | `config/settings/development.py` `config/settings/production.py` `notifications/services/providers.py` `notifications/services/voice.py` | dev prod |  |
| `TWILIO_MESSAGING_SERVICE_SID` | `config/provider_checks.py` `config/settings/base.py` `notifications/services/providers.py` | prod |  |
| `TWILIO_PHONE_NUMBER` | `config/provider_checks.py` `config/settings/development.py` `config/settings/production.py` `notifications/services/providers.py` | dev prod |  |
| `TWILIO_STATUS_CALLBACK_URL` | `config/settings/base.py` `notifications/services/providers.py` `notifications/views.py` | prod |  |
| `TWILIO_VERIFY_SERVICE_SID` | `config/settings/development.py` `config/settings/production.py` `users/twilio_verify.py` | dev prod |  |
| `TWILIO_VOICE_FROM_NUMBER` | `notifications/services/voice.py` | dev |  |
| `TWILIO_VOICE_LANGUAGE` | `notifications/services/voice.py` | dev |  |
| `TWILIO_WHATSAPP_CONTENT_SID` | `config/settings/base.py` `notifications/services/providers.py` | prod |  |
| `TWILIO_WHATSAPP_FROM` | `config/provider_checks.py` `config/settings/base.py` `notifications/services/providers.py` | prod |  |
| `VOICE_CALL_DEFAULT_COUNTRY_CODE` | `notifications/services/voice.py` | dev |  |
| `VOICE_CALL_PROVIDER` | `notifications/services/voice.py` | dev | `noop` (default, dials nothing) or `twilio`. |
| `VOICE_PROVIDER_ACCOUNT_SID` | `notifications/services/providers.py` | — |  |
| `VOICE_PROVIDER_AUTH_TOKEN` | `notifications/services/providers.py` | — |  |
| `WHATSAPP_ACCESS_TOKEN` | `config/settings/development.py` `config/settings/production.py` | dev |  |
| `WHATSAPP_PHONE_NUMBER_ID` | `config/settings/development.py` `config/settings/production.py` | dev |  |
| `WHATSAPP_PROVIDER` | `config/settings/development.py` `config/settings/production.py` | dev |  |

## AI scribe: STT and LLM (DEFERRED)

| Variable | Read in (non-test code, paths under `backend/`) | In example file | Notes |
|---|---|---|---|
| `AI_SCRIBE_ALLOW_MOCK_PROVIDERS` | `ai_scribe/services/llm.py` `ai_scribe/services/stt.py` `ai_scribe/views.py` `config/settings/development.py` | dev | Development only; forced `False` in production. |
| `AI_SCRIBE_API_KEY` | `ai_scribe/services/llm.py` `config/settings/base.py` `config/settings/development.py` `config/settings/production.py` | dev prod |  |
| `AI_SCRIBE_ENABLED` | `config/settings/production.py` | dev prod |  |
| `AI_SCRIBE_LLM_BASE_URL` | `ai_scribe/services/llm.py` `config/settings/base.py` | dev prod |  |
| `AI_SCRIBE_LLM_TIMEOUT_SECONDS` | `ai_scribe/services/llm.py` `ai_scribe/services/pipeline.py` `config/settings/base.py` | dev prod |  |
| `AI_SCRIBE_MAX_TOKENS` | `config/settings/production.py` | dev |  |
| `AI_SCRIBE_MODEL` | `ai_scribe/services/llm.py` `config/settings/base.py` `config/settings/production.py` | dev prod |  |
| `AI_SCRIBE_PROVIDER` | `ai_scribe/services/llm.py` `config/settings/base.py` `config/settings/development.py` `config/settings/production.py` | dev prod |  |
| `AI_SCRIBE_STT_API_KEY` | `ai_scribe/services/stt.py` `config/settings/base.py` | dev prod |  |
| `AI_SCRIBE_STT_BASE_URL` | `ai_scribe/services/stt.py` `config/settings/base.py` | dev prod |  |
| `AI_SCRIBE_STT_MODEL` | `ai_scribe/services/stt.py` `config/settings/base.py` | dev prod |  |
| `AI_SCRIBE_STT_PROVIDER` | `ai_scribe/services/stt.py` `config/settings/base.py` | dev prod |  |
| `AI_SCRIBE_TEMPERATURE` | `config/settings/production.py` | dev |  |
| `ANTHROPIC_API_KEY` | `ai_scribe/services/llm.py` | — |  |
| `GEMINI_API_KEY` | `ai_scribe/services/llm.py` | — |  |
| `OPENAI_API_KEY` | `config/settings/base.py` | — |  |

## Interoperability (FHIR, HL7, ABDM)

| Variable | Read in (non-test code, paths under `backend/`) | In example file | Notes |
|---|---|---|---|
| `ABDM_ABHA_BASE_URL` | `abdm/client.py` `config/settings/base.py` `config/settings/production.py` | dev prod |  |
| `ABDM_BASE_URL` | `abdm/client.py` `abdm/views.py` `config/settings/development.py` `config/settings/production.py` | dev prod |  |
| `ABDM_CLIENT_ID` | `abdm/client.py` `config/settings/development.py` `config/settings/production.py` | dev prod |  |
| `ABDM_CLIENT_SECRET` | `abdm/client.py` `config/settings/development.py` `config/settings/production.py` | dev prod |  |
| `ABDM_CM_ID` | `abdm/client.py` `config/settings/base.py` `config/settings/production.py` | dev |  |
| `ABDM_ENABLED` | `abdm/client.py` `abdm/views.py` `config/settings/production.py` | dev prod | When `True`, `ABDM_BASE_URL`, `ABDM_ABHA_BASE_URL`, `ABDM_CLIENT_ID`, `ABDM_CLIENT_SECRET` are required. |
| `FHIR_BASE_URL` | `config/settings/development.py` `config/settings/production.py` | dev |  |
| `FHIR_ENABLED` | `config/settings/production.py` `fhir/views.py` | dev prod |  |
| `FHIR_VERSION` | `config/settings/production.py` | dev |  |
| `HL7_API_KEY` | `config/settings/production.py` `users/permissions.py` | prod | Required when `HL7_ENABLED=True`. |
| `HL7_ENABLED` | `config/settings/production.py` | dev prod |  |
| `HL7_IP_WHITELIST` | `config/settings/production.py` `users/permissions.py` | prod | Required when `HL7_ENABLED=True` (no HL7 route is mounted). |
| `HL7_LISTEN_PORT` | `config/settings/development.py` `config/settings/production.py` | dev |  |
| `HL7_MSH_SENDING_APPLICATION` | `config/settings/production.py` | dev |  |
| `HL7_MSH_SENDING_FACILITY` | `config/settings/production.py` | dev |  |

## Clinical and audit policy

| Variable | Read in (non-test code, paths under `backend/`) | In example file | Notes |
|---|---|---|---|
| `AUDIT_LOG_RETENTION_DAYS` | `audit/tasks.py` `config/settings/base.py` | dev prod |  |
| `BREAK_GLASS_DURATION_MINUTES` | `config/settings/base.py` | dev |  |
| `MAR_OVERDUE_GRACE_MINUTES` | `config/settings/base.py` `nurses/scheduling.py` | — |  |

## Backups and storage

| Variable | Read in (non-test code, paths under `backend/`) | In example file | Notes |
|---|---|---|---|
| `AWS_ACCESS_KEY_ID` | `config/settings/production.py` | dev |  |
| `AWS_S3_CUSTOM_DOMAIN` | `config/settings/production.py` | dev |  |
| `AWS_S3_REGION_NAME` | `config/settings/production.py` | dev |  |
| `AWS_SECRET_ACCESS_KEY` | `config/settings/production.py` | dev |  |
| `AWS_STORAGE_BUCKET_NAME` | `config/settings/production.py` | dev |  |
| `BACKUP_ENABLED` | `config/settings/production.py` | dev prod |  |
| `BACKUP_ENCRYPTION_KEY` | `config/settings/production.py` `scripts/backup.py` `scripts/migrate_safe.py` | dev prod |  |
| `BACKUP_RETENTION_DAYS` | `config/settings/production.py` | dev |  |
| `BACKUP_STORAGE_PATH` | `config/settings/production.py` | dev |  |

## Web build (Vite)

| Variable | Read in (non-test code, paths under `backend/`) | In example file | Notes |
|---|---|---|---|
| `VITE_API_BASE_URL` | — (compose, nginx, frontend or tests only) | dev |  |
| `VITE_AUTH_REQUIRED` | — (compose, nginx, frontend or tests only) | dev |  |
| `VITE_DEV_AUTH_BYPASS` | — (compose, nginx, frontend or tests only) | dev | Development server only; production builds ignore it. |

Related: [DEPLOYMENT.md](DEPLOYMENT.md), [STAGING_DEPLOYMENT.md](STAGING_DEPLOYMENT.md) (production variable checklist), [DOCKER.md](DOCKER.md), [SECURITY_AUDIT.md](SECURITY_AUDIT.md).
