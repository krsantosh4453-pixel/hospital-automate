# CD Audit Report — 2026-12-06

> Dated report: the state on 2026-12-06. The CD files are on branch `ci/release-pipeline-2026-12-06` (draft PR #11). CI on that branch is green on GitHub, including the production-stack, backup and rollback rehearsal; `release.yml` itself has not run (it runs on a `v*` tag, and needs a staging host).
> Related: [CI_VERIFICATION_REPORT.md](CI_VERIFICATION_REPORT.md), [DEPLOYMENT_GUIDE.md](DEPLOYMENT_GUIDE.md), [ROLLBACK_GUIDE.md](ROLLBACK_GUIDE.md), [PRODUCTION_READINESS_CHECKLIST.md](PRODUCTION_READINESS_CHECKLIST.md). The host procedure stays in [STAGING_DEPLOYMENT.md](STAGING_DEPLOYMENT.md).

## Summary

- **Deployment target: none exists.** There is no staging or production server, domain or certificate, and the repository has no deploy secrets. The GitHub environments `staging` and `production` were created on 2026-12-06 (production: required reviewer, `v*` tags only). No deployment of any kind was made.
- **What existed:** a sound, locally rehearsed (2026-11-18) single-host Docker Compose procedure (`docker-compose.prod.yml`, `scripts/deploy/{backup,verify_host,verify_public}.sh`, `STAGING_DEPLOYMENT.md`). The operator builds images on the server. The GitHub deploy jobs were placeholders that printed a message and passed.
- **What was added:** a release pipeline that re-runs CI on the tag, publishes images to GHCR, and deploys over SSH with a backup first, a migration preview, health checks and automatic image rollback, with a human approval gate before production. The deploy script it uses is exercised by CI on every run.
- **Staging deployment: BLOCKED.** It needs the inputs in §5.

## 1. Existing CD implementation (as found)

| Component | Found | Assessment |
|---|---|---|
| GitHub deploy jobs | `ci.yml` `deploy-staging` (on `develop`) and `deploy-production` (on `v*` tags): `echo` only | Not implemented, and misleading: a green job implied a deployment. `deploy-production` was unreachable (no tag trigger). Removed. |
| Image registry | none; images built on the host (`dc build`, `HMS_RELEASE=<sha>` tag) | Works, but the image deployed is not the image CI tested |
| Server deployment | manual: `git pull`, `dc build`, `dc up -d` (`DEPLOYMENT.md` §8) | Documented and rehearsed locally |
| Migrations | the backend container runs `migrate` on start (`RUN_MIGRATIONS=true`, `entrypoint.sh`); worker and beat never migrate | Safe ordering. Backup before deploy was a **manual** step. |
| Backups | `backup.sh create/verify/restore-check/restore`, Fernet-encrypted, never overwrites the live database | Good; cron lines documented, not installed anywhere |
| Health checks | `/health/live/`, `/health/ready/` (database and cache); compose health checks on every service; `verify_host.sh`, `verify_public.sh` | Good |
| Rollback | image-tag switch; reverse migrations by hand; restore into a new database | Documented and rehearsed locally; manual |
| Static and media | collectstatic into a volume, nginx serves `/static/`; `/media/` never served (404), downloads through the API | Good |
| Reverse proxy and TLS | nginx container, TLS 1.2+, HSTS, CSP, rate limits, unknown hosts dropped | Good; certificates via certbot (manual) |
| Production settings | refuse to start without a strong `DJANGO_SECRET_KEY`, real `ALLOWED_HOSTS`, JWT pair, e-mail, Google client id, Twilio (unless OTP is off); `DEBUG=False`; Secure cookies; HSTS | Verified again on 2026-12-06: `check --deploy` clean, 31/31 host checks |
| Monitoring and error reporting | health endpoints and JSON logs only; Sentry optional, unconfigured | Partly addressed (`monitor.yml`) |
| Deployment notifications | none | Addressed (run summary + GitHub notifications) |
| Mobile release | debug APK artifact only; release signing guarded; no iOS build | No release pipeline (deliberate: store publishing stays manual) |

## 2. CD architecture after this change

```
push tag vX.Y.Z  (or Actions -> Release -> Run workflow: staging only)
  release.yml
   ├─ ci           ci.yml again on this commit (all CI gates, incl. production-stack and rollback rehearsal)
   ├─ images       build once -> ghcr.io/<owner>/hms-backend:<sha> (+ :vX.Y.Z), hms-frontend:<sha> (+ :vX.Y.Z)
   ├─ staging      deploy.yml, environment "staging"
   │                 ssh host: git checkout <sha>; scripts/deploy/deploy.sh <sha>
   │                    preflight -> pull images -> encrypted backup -> migrate --plan -> up --wait -> verify_host.sh
   │                    failure: no migrations planned -> switch back to previous images (exit 3); else stop (exit 4)
   │                 then verify_public.sh <staging domain> from the runner
   └─ production   tags only, after staging passed, after a required reviewer approves the "production" environment
                   same steps as staging
```

Design choices:
- **The tested image is the deployed image.** Images are built once from the release commit and pulled by both hosts.
- **Backup first, always.** `deploy.sh` refuses to continue if a database is running and the backup fails.
- **No automatic schema rollback.** When the release migrates the database and then fails, the script stops (exit 4) and leaves the decision to a person ([ROLLBACK_GUIDE.md](ROLLBACK_GUIDE.md)). Reversing migrations can drop data.
- **An unconfigured environment fails the job.** It never reports a deployment that did not happen.
- **Deferred integrations stay off.** Nothing in CD configures Twilio, Whisper/STT, LLM providers or live payments. CI's synthetic environment sets `STAFF_LOGIN_REQUIRE_OTP=False`, `PATIENT_OTP_DELIVERY=off`, `OTP_PROVIDER=disabled` and `AI_SCRIBE_ENABLED=False`, and the host checks confirm that no mock AI provider is registered.

## 3. Components: completed, missing, fixed

| Component | Status |
|---|---|
| Build and tag images | Done in `release.yml` (SHA and version tag; OCI source/revision labels). Not yet run. |
| Publish images | Done for GHCR with the built-in `GITHUB_TOKEN` (`packages: write` in that job only). Not yet run. GHCR packages may start private: hosts then need `docker login ghcr.io` with a `read:packages` token, or the package can be made public. |
| Deploy script | `scripts/deploy/deploy.sh`, verified locally in every path except "migrating release fails" (exit 4), which was reviewed but not executed |
| Staging deployment | Done (`deploy.yml`); **blocked** on infrastructure |
| Staging health checks | `verify_host.sh` (on the host) and `verify_public.sh` (from the runner) |
| Smoke and integration tests against staging | Partly: health, TLS, headers, auth refusal, login endpoint. The clinical end-to-end workflow against staging is **not automated** (§6). |
| Production approval gate | Done: `production` environment requires the owner's approval and accepts only `v*` tags (configured 2026-12-06). Repository admins can bypass it (GitHub default). |
| Post-deployment verification | the same two scripts |
| Rollback on failure | automatic for non-migrating releases (rehearsed in CI); manual guide otherwise |
| Deployment notifications | Each deploy job writes a summary (environment, release, outcome, next step) to the run page; GitHub e-mails on failure. Chat/e-mail integrations need credentials (not configured). |
| Monitoring, alerting, error reporting | Basic: `monitor.yml` runs the public checks every 30 minutes for `MONITOR_DOMAINS` (empty until a host exists) and fails visibly. Paging uptime monitoring and error reporting are still the hospital's choice. |
| Mobile store release | not automated by design; needs signing material ([DEPLOYMENT_GUIDE.md](DEPLOYMENT_GUIDE.md) §6) |
| Image vulnerability fixes | done (Dockerfile distro updates) |

## 4. Docker production readiness (verified 2026-12-06, local Colima, synthetic secrets)

| Item | Result |
|---|---|
| Multi-stage builds | backend: builder plus slim runtime with a venv; frontend: node builder plus nginx runtime |
| Non-root | backend runs as `django`; nginx runs as its own worker user (the master runs as root, as is standard) |
| Health checks | every service; `deploy.sh` waits with `up --wait` |
| Restart policy | `unless-stopped` on every service |
| Resources | memory limits and reservations on every service |
| Log rotation | json-file 20 MB × 5 (checked by `verify_host.sh`) |
| Secret injection | `.env.production` at run time; nothing baked into images (`.dockerignore` excludes `.env*`) |
| Persistent storage | named volumes for PostgreSQL, Redis, media, static files and logs |
| Exposure | only nginx publishes ports; PostgreSQL and the backend bind to 127.0.0.1; Redis publishes nothing (checked) |
| Image vulnerabilities | 0 fixable CRITICAL; fixable HIGH: backend 1 (triaged), frontend 0 |

## 5. What staging needs (owner decisions and credentials)

| Input | Why |
|---|---|
| A Linux host (4+ GB RAM, 2+ vCPU, 40+ GB disk) and an SSH deploy account that can run Docker | where staging runs |
| A staging host name and DNS control | `DOMAIN_NAME`, `ALLOWED_HOSTS`, the TLS certificate |
| The GitHub environment `staging` with secrets `DEPLOY_SSH_HOST`, `DEPLOY_SSH_USER`, `DEPLOY_SSH_KEY`, `DEPLOY_SSH_KNOWN_HOSTS` and variables `DEPLOY_PATH`, `DEPLOY_DOMAIN` | used by `deploy.yml` |
| The host prepared per `STAGING_DEPLOYMENT.md` §3–§6 (`.env.production`, certificate) | `deploy.sh` does not create secrets |
| SMTP and a Google OAuth client id for the staging origin | production settings require them |
| A decision on registry visibility (private package plus host login, or public) | image pulls |
| An off-host backup target | copies of the encrypted backups |

Twilio is **not** needed: staging can run with SMS OTP off.

## 6. Staging deployment status

**BLOCKED, no target.** Not performed:
- deployment, health and log checks on a real host;
- the synthetic clinical workflow (hospital setup → users → patient → appointment → consultation → nursing → radiology → pharmacy → billing) with database-state checks. The backend test suite covers these flows (for example `security_tests/test_e2e_workflows.py`), and Playwright covers 77 browser flows, but neither has been run against a deployed host.

## 7. Production deployment

Not performed and not authorised. `release.yml` deploys to production only for a `v*` tag, after staging passes, and only after an approval that the owner must configure. Production also needs the non-engineering sign-offs in [PRODUCTION_READINESS_CHECKLIST.md](PRODUCTION_READINESS_CHECKLIST.md).
