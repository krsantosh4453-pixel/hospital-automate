# Production Readiness Checklist

The go/no-go list for the first production deployment. It collects in one place what the detailed documents track; follow the links for procedures.

**Status on 2026-12-06: NOT READY for production.** CI is verified on GitHub (PR #11), but no staging or production infrastructure exists and the clinical, security and privacy sign-offs are outstanding. A successful software deployment alone does not make this hospital system production-ready.

Legend: **[x]** done and evidenced · **[L]** passed only locally or in CI with synthetic data, so a real host must repeat it · **[ ]** not done · **[owner]** needs the owner's decision, credentials or people outside engineering.

## 1. Software and pipeline

- [x] Backend: 1,569 tests on SQLite and PostgreSQL 16; check and migrations clean (CI run 46673359047, `0f33039`)
- [x] Web: lint, 278 unit tests, 77 browser E2E, production build (same run)
- [x] Android: analyze, 783 tests, debug build (Mobile run 46673359117)
- [x] Changed CI workflows pass on GitHub, including the iOS macOS build, the Android release compile and the emulator role walk (PR #11, runs 47608546627/…632/…772; [CI_VERIFICATION_REPORT.md](CI_VERIFICATION_REPORT.md))
- [ ] PR #10, then PR #11, merged into `master`
- [ ] The uncommitted working-tree changes (68 modified, 36 deleted, 20 untracked on 2026-12-06) committed and passed through CI, or set aside
- [x] `master` branch protection with the 6 CI checks; Dependabot alerts on (2026-12-06)
- [L] Production stack deploys with production settings and passes 31/31 host checks and 31/31 public checks (`deploy.sh`, `verify_host.sh`, `verify_public.sh`)
- [L] Release images: 0 fixable CRITICAL; fixable HIGH backend 1 (triaged), frontend 0

## 2. Infrastructure

- [owner] Production host (and a separate staging host) — [STAGING_DEPLOYMENT.md](STAGING_DEPLOYMENT.md) §2–§3
- [owner] Domain and DNS; CA-signed certificate; renewal timer and dry run (§4)
- [x] GitHub environments `staging` and `production`; `production` requires the owner's approval and accepts only `v*` tags
- [ ] Their deploy secrets and variables (need the hosts) ([DEPLOYMENT_GUIDE.md](DEPLOYMENT_GUIDE.md) §2)
- [ ] Registry pull access from the hosts (GHCR login or public packages)
- [ ] Firewall 22 (admins only)/80/443; time sync; Docker at boot
- [ ] `verify_public.sh <domain>` passes from outside **without** LOCAL switches, including closed ports; SSL Labs or testssl grade A

## 3. Configuration and secrets

- [ ] `.env.production` per environment, `chmod 600`, generated as in [STAGING_DEPLOYMENT.md](STAGING_DEPLOYMENT.md) §6; copies of `BACKUP_ENCRYPTION_KEY` and the JWT keys stored off the host
- [L] Settings refuse weak or missing secrets, `*` hosts and mismatched JWT keys; `DEBUG=False`; Secure cookies; HSTS; dev sign-in off; `check --deploy` clean
- [owner] SMTP account (invitations, password reset, patient e-mail OTP); Google OAuth client id for the origin
- [x] Deferred integrations off: Twilio/SMS/WhatsApp/voice, Whisper/STT, external LLM. Production runs with `STAFF_LOGIN_REQUIRE_OTP=False`, `PATIENT_OTP_DELIVERY=off`, `AI_SCRIBE_ENABLED=False` until the owner decides otherwise ([KNOWN_LIMITATIONS.md](KNOWN_LIMITATIONS.md))
- [x] Payments: desk payments only; no live payment provider configured
- [owner] `AUDIT_LOG_RETENTION_DAYS` according to the legal retention decision

## 4. Data, backup and recovery

- [L] Encrypted backup before every deploy (`deploy.sh`), restore-check matches the live database (152 tables, 207 migrations)
- [ ] Backup cron, weekly restore-check and prune installed on the host; first off-host copy confirmed (§11)
- [ ] Full restore drill on the real host, with time recorded ([ROLLBACK_GUIDE.md](ROLLBACK_GUIDE.md) case C)
- [owner] Database migration plan approved for the first real database: read-only reports run (`report_duplicate_uhids`, `report_duplicate_bookings`, `assign_tenant_hospital` without `--apply`) — [DEPLOYMENT.md](DEPLOYMENT.md) §9–§10
- [L] Rollback: automatic image rollback rehearsed in CI; migration reversal rehearsed 2026-11-18
- [ ] Rollback rehearsed once on the real host

## 5. Monitoring and operations

- [L] Scheduled outside-in checks (`monitor.yml`, every 30 min) ready; set `MONITOR_DOMAINS` once hosts exist
- [ ] Paging uptime check on `/health/ready/` ([STAGING_DEPLOYMENT.md](STAGING_DEPLOYMENT.md) §12)
- [ ] Certificate-expiry, disk-usage and backup-freshness alerts
- [owner] Error reporting (Sentry or equivalent) decided, with a check that no patient data is sent
- [ ] Alerts tested (stop the backend, see the alert)
- [ ] Load test against staging; p95 and error rate recorded ([LOAD_TEST.md](LOAD_TEST.md))
- [x] Operational documents: [DEPLOYMENT.md](DEPLOYMENT.md), [DEPLOYMENT_GUIDE.md](DEPLOYMENT_GUIDE.md), [ROLLBACK_GUIDE.md](ROLLBACK_GUIDE.md), [OPERATIONS_RUNBOOK.md](OPERATIONS_RUNBOOK.md), [DISASTER_RECOVERY.md](DISASTER_RECOVERY.md)

## 6. Access control and hospital isolation

- [x] Tenant isolation, RBAC and auth suites pass in CI (`backend/security_tests/`)
- [ ] On staging: two hospitals, no cross-hospital data visible through UI or API; every role walked with synthetic users
- [ ] Synthetic end-to-end clinical workflow on staging (hospital setup → users → patient → appointment → consultation → nursing → radiology → pharmacy → billing), checked against database state
- [ ] First platform administrator and hospital admin created; staff onboarded only by invitation

## 7. Sign-offs outside engineering (required)

- [owner] Clinical safety review and hazard log sign-off ([CLINICAL_SAFETY_REVIEW_PACK.md](CLINICAL_SAFETY_REVIEW_PACK.md), [CLINICAL_HAZARD_REGISTER.md](CLINICAL_HAZARD_REGISTER.md))
- [owner] Independent security assessment / penetration test ([PRIVACY_AND_PENTEST_PACK.md](PRIVACY_AND_PENTEST_PACK.md))
- [owner] DPDP Act privacy assessment and data-processing records ([DPDP_COMPLIANCE.md](DPDP_COMPLIANCE.md), [DPDP_ASSESSMENT_PREP_2026-11-19.md](DPDP_ASSESSMENT_PREP_2026-11-19.md))
- [owner] Operational approval by the hospital: support hours, incident contacts, downtime procedure
- [owner] **Explicit approval of the production deployment itself**

## 8. Mobile apps (separate from the web/backend go-live)

- [ ] Android release built with the hospital's upload key; API origin set to production
- [ ] iOS signed with the hospital's Apple team; TestFlight build tested
- [owner] Store listings, privacy labels, and approval to publish
