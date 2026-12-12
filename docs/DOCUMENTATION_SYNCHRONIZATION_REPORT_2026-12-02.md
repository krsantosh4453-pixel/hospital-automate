# Documentation Synchronization Report — 2026-12-02

**Scope:** every Markdown file in `docs/` (and subfolders), plus the root `README.md` and `hospital-automate-mobile/README.md`, compared with the code.
**Revision audited:** branch `ui/redesign-2026-10-25` at `0f33039` (in sync with `origin/ui/redesign-2026-10-25`; 0 commits ahead).
**Type:** documentation only. No application code, migration, setting, secret, Docker volume or database was changed. Nothing was staged, committed or pushed.

## How the audit was done

- **The code is the source of truth.** Every claim kept or added was checked in the code at `0f33039`, in a test run, or in a cited commit/report. Where that was impossible the text says NOT VERIFIED or "reported in …".
- **Where it ran:** the project folder is iCloud-synced and stalls Python, Node and git (`git status` hung; one `git diff` failed with "mmap failed: Operation canceled"). All checks ran in a `git archive HEAD` copy in the session scratchpad, with the existing dev virtualenv (Django 6.0.9, DRF 3.18.3), a fresh `npm ci`, and Flutter 3.47.9. No `.env` file was read or copied.
- **Synthetic data only.** No database other than the test runners' throwaway ones was touched.
- **Working tree at the start:**
  - Uncommitted code changes (not part of the HEAD copy that was tested): `src/index.css`, `backend/config/settings/development.py`, `backend/security_tests/test_settings_loading.py`, `.dockerignore`, `.gitignore`, `docker-compose.dev.yml`, `README.md`; untracked `compose.yaml`, `.env.docker.example`, `scripts/docker/init-env.sh`, `docs/DOCKER.md` (the Docker development stack of 2026-12-01).
  - Deleted but not committed: 12 files in `docs/`, 7 in `reports/` and 17 report files at the repository root (16 `.md`, 1 `.txt`) — **24 outside `docs/`, 36 in total**. *(Corrected 2026-12-02 in the follow-up verification: an earlier version of this report said 18 and 25.)* This audit did **not** delete them and did **not** restore them (that would overwrite someone's uncommitted change); they were read with `git show HEAD:<path>`.
  - **During the audit (00:48–00:49)** another session modified `src/assets/i18n/hiPages.js`, `src/components/DevLoginPanel.jsx`, `src/components/ui/Field.jsx`, `src/components/ui/index.js`, `src/pages/PatientLogin.jsx`, `Register.jsx`, `StaffInvite.jsx`, `StaffLogin.jsx`. They are not this audit's changes and are not covered by its test runs.

## 1. Markdown files discovered

**49** in `docs/`: 37 on disk (36 tracked + the untracked `DOCKER.md`) and 12 more that exist only at `HEAD` (deleted in the working tree). Also in scope: the root `README.md` and `hospital-automate-mobile/README.md`. Evidence reports read in `reports/`: `REMAINING_WORK_COMPLETION_2026-11-25.md`, `FINAL_END_TO_END_VALIDATION_AND_REMAINING_WORK.md`, `E2E_WEB_APPLICATION_AUDIT.md`, `mobile-web-parity-2026-11-25.md`.

## 2. Files inspected

**51**: all 37 on-disk `docs/` files (living documents read in full or section by section; dated reports read for their status, dates and current-tense claims), the 12 `HEAD`-only files (title, date and supersession notes), and the two READMEs.

## 3. Files updated

**39**: 38 modified and 1 created (this report). Only `docs/DEPLOYMENT_GUIDE.md` (a one-line pointer, still correct) was left unchanged among the on-disk files. Exact list in §18.

## 4. Historical reports preserved

**22 dated reports kept as written**, none deleted or rewritten:
- 10 on disk received only a banner stating the assessment date and pointing to the current status: `PRODUCTION_READINESS_AUDIT.md` (2026-10-25), `IMPLEMENTATION_CHANGELOG.md` (2026-10-25), `SECURITY_AUDIT_CHECKLIST.md` (template, 2026-10-05), `architecture/current-system.md`, `architecture/phase-3-plan.md`, `architecture/phase-3-rbac-decisions-plan.md` (2026-11-09), `PRODUCTION_READINESS_AUDIT_2026-11-18.md`, `SECURITY_HARDENING_2026-11-19.md`, `CLINICAL_WORKFLOW_VALIDATION_2026-11-19.md`, `DPDP_ASSESSMENT_PREP_2026-11-19.md`.
- 12 at `HEAD` only were left untouched (listed in `docs/README.md`).
- Inside living documents the older material was kept and labelled: `DATABASE.md` ("Engines (2026-10-25, historical)"), `PRODUCTION_READINESS_MASTER_PLAN.md` ("Plan as written 2026-11-21 to 2026-11-23"), `SECURITY_AUDIT.md` ("Audit of 2026-10-25"), `DEFECT_REGISTER.md` (earlier tables unchanged; new update appended), `KNOWN_LIMITATIONS.md` (original entries kept; wrong lines struck through with a "Superseded 2026-12-02" note).

## 5. Documents that contained outdated information

`docs/README.md`, root `README.md`, `ARCHITECTURE.md`, `DATABASE.md`, `API_DOCUMENTATION.md`, `ENVIRONMENT.md`, `KNOWN_LIMITATIONS.md`, `REQUIREMENTS_TRACEABILITY.md`, `PRODUCTION_READINESS_MASTER_PLAN.md`, `DEFECT_REGISTER.md`, `SECURITY_AUDIT.md`, `SECURITY_AUDIT_CHECKLIST.md`, `DEPLOYMENT.md`, `DEPLOYMENT_CHECKLIST.md`, `OPERATIONS_RUNBOOK.md`, `DISASTER_RECOVERY.md`, `ROLLBACK_STRATEGY.md`, `STAGING_DEPLOYMENT.md`, `LOAD_TEST.md`, `MANUAL_TEST_GUIDE.md`, `DPDP_COMPLIANCE.md`, `CLINICAL_HAZARD_REGISTER.md`, `CLINICAL_SAFETY_REVIEW_PACK.md`, the three `architecture/` proposals, and `hospital-automate-mobile/README.md`. The dated reports were accurate for their dates; their only problem was that nothing marked them as historical.

## 6. Important outdated claims corrected

| Claim (where) | Reality on 2026-12-02 | Evidence |
|---|---|---|
| Status "CONDITIONALLY_READY … 2026-10-25" (root README) | NOT PRODUCTION READY; blockers listed | KNOWN_LIMITATIONS "Status on 2026-12-02" |
| Docs index linked `API.md`, `MODULE_STATUS.md`, `TESTING.md`, `SECURITY.md`, `USER_GUIDE.md`, `ROLES_AND_PERMISSIONS.md`, `AI_ML_STATUS.md` (docs/README) | None of these files exists; index rewritten | `ls docs` |
| FHIR, ABDM "code present, not mounted" (README, docs index) | Mounted at `/api/fhir/`, `/api/abdm/`, answering only when `FHIR_ENABLED` / `ABDM_ENABLED`; HL7 not mounted | `config/urls.py`, `fhir/views.py:101`, `abdm/views.py:98` |
| No proxy access, ICD-10, structured EMR sections, advance payments, emergency contacts (README, DATABASE) | All exist | `patients.ProxyAccess`, `terminology.ICD10Code`, `ClinicalNote.chief_complaint…`, `billing.AdvanceAccount`, `Patient.emergency_contact_*` |
| Tokens in `localStorage` "open" (README, SECURITY_AUDIT open table) | httpOnly cookies + CSRF since 2026-10-26 | `config/auth_cookies.py`, `src/services/api.js` |
| "254 tests" / "217 tests" / "114 migrations" / "no frontend test harness" | 1,569 backend tests; 156 migrations; 278 Vitest + 78 Playwright | §13 |
| JWT access 15 min / refresh 7 days (API doc) | Production 10 min / 1 day, RS256 | `config/settings/production.py:258-265` |
| Twilio Verify always required in production (README) | Required only when SMS OTP is on | `production.py` RL-06 block |
| Staff "register with Create Account, Admin approves"; manual doctor linking (DEPLOYMENT §5, OPERATIONS_RUNBOOK, API workflow table) | Invitation only since 2026-10-28; invites create/link Doctor and Nurse profiles; `/api/users/{id}/approve/` no longer exists | `users/staff_invite.py`, `users/staff_urls.py` |
| "There is no viewer page" for the audit log (runbook) | `/admin/audit` on web and mobile | `src/App.jsx`, mobile `AdminRoutes.audit` |
| Android lab entry is free text; Android has no price list / unbilled / picker (KNOWN_LIMITATIONS, hazard register) | Mobile has per-parameter entry, critical results, price list, unbilled work, priced-service picker | `lib/features/laboratory/`, `lib/features/billing/ui/` |
| "SMS, WhatsApp and voice delivery are not implemented" | Implemented via Twilio; never run with real credentials → DEFERRED | `notifications/services/providers.py`, `voice.py` |
| "iOS has never been built" (master plan); "no `integration_test/`" (mobile README) | Simulator build and role walk reported in `c1def91`; `integration_test/role_walk_test.dart` exists | commit message; file tree |
| ENVIRONMENT.md variable list (2026-10-06) | Rewritten from code: 134 variables; ~67 were missing; `JWT_SECRET_KEY`, `GOOGLE_CLIENT_SECRET`, `CSRF_TRUSTED_ORIGINS`, `API_BASE_URL`, `POSTGRES_HOST/PORT` are read by no code | `os.environ` scan of `backend/` |
| API route table: 320 routes (2026-11-09) | 480 `/api/` routes (161 were missing), plus 474 mirrored under `/api/v1/` | `scripts/generate_api_docs.py` |
| Traceability totals (2026-11-03): 14 MISSING | 0 MISSING; 9 rows use an undefined "DONE" status | row count |
| DR plan RPO "0 minutes (synchronous)" | A target only; no replication exists | `docker-compose.prod.yml` (single PostgreSQL) |
| Runbook unlock key `staff-login-failures:<username>` | Failures also count per account (`login-failures-account:…`) since S-L2 | `users/security.py` |
| `DPDP_RESPONSE_DAYS` presented as a setting to change | Django setting with default 30; not read from the environment | `consent/rights.py:45` |
| `seed_demo` accounts (manual guide) | Adds `demo.radiology` | `seed_demo.py:72` |

## 7. Backend documentation changes

`ARCHITECTURE.md` §4 rewritten: exact stack versions from the lock file; 25 apps with 133 models listed by app; URL layout with both prefixes; tenancy, sessions, roles (12 incl. Radiology Staff), domain rules, Celery tasks and management commands. `DATABASE.md` gained a current-state section (models, 156 migrations, no drift, engines incl. Docker and E2E, closed gaps, data-touching commands). `DEFECT_REGISTER.md` gained the 2026-12-02 update.

## 8. Web application documentation changes

Routes (5 sign-in/onboarding, 8 patient, 33 staff), cookie session model, client behaviour, bundle size (469 kB / 133 kB gzip), lint (0 errors, 16 warnings) and tests (278 Vitest, 21 Playwright specs / 78 tests) documented in `ARCHITECTURE.md` §2 and `KNOWN_LIMITATIONS.md`. The Compounder page is documented as a **placeholder** (hard-coded user "Rakesh Kumar", local lists; only the compounder list comes from the API).

## 9. Android and iOS documentation changes

- `ARCHITECTURE.md` §3 is new: Flutter stack, 23 features, `/api/v1/` bearer client, routing, tests.
- `KNOWN_LIMITATIONS.md` "Web and mobile differences" is new.
- Mobile README: integration test, SPM instead of CocoaPods, iOS signing note.

| Platform | Verified in this audit | Reported, not re-run | Not done |
|---|---|---|---|
| Android | `flutter analyze` clean; `flutter test` 786 passed / 59 skipped on the working tree (783 on `0f33039`); debug APK built locally (§13a) and in Mobile CI; **not installed or run** in this audit | Emulator role walk, 8 roles, 123 pages (commit `c1def91`) | Release build and signing (no keystore, M-1); Play Store |
| iOS | Simulator build: Runner.app built on the working tree (follow-up verification, §13a); **not launched** | Simulator role walk on iOS 26.5 (commit `c1def91`) | Signed device build, TestFlight / App Store — NOT VERIFIED |

## 10. Database and API documentation changes

- `DATABASE.md`: as in §7.
- `API_DOCUMENTATION.md`:
  - a verification header;
  - token lifetimes per environment;
  - cookie vs bearer clients;
  - the staff-invite workflow (replacing `approve/`);
  - the lab workflow additions (ranges, critical results, reject);
  - a regenerated route table (480 rows).
- OpenAPI schema generation on 2026-12-02: 0 errors, 52 warnings (26 unique), 458 `/api/v1/` paths.

## 11. Docker and infrastructure documentation changes

- `DOCKER.md` is marked as uncommitted work. This audit started no container.
- `ARCHITECTURE.md` §6 lists the three deployment shapes and the CI jobs.
- `DEPLOYMENT.md`:
  - verified header;
  - invite-based onboarding;
  - new §10 for upgrades past 2026-11-05.
- `DEPLOYMENT_CHECKLIST.md`: R-03 ticked (decided 2026-11-05); the FHIR/HL7/ABDM line corrected.
- `STAGING_DEPLOYMENT.md`, `ROLLBACK_STRATEGY.md`, `DISASTER_RECOVERY.md`, `LOAD_TEST.md`:
  - status notes;
  - path fixes (`backend/scripts/backup.py`);
  - pointers to reports that are deleted in the working tree.
- `ENVIRONMENT.md`: regenerated from the code.

## 12. Security and clinical safety documentation changes

- `SECURITY_AUDIT.md`:
  - a status block mapping every stale "open" item to its state;
  - the evidence (tenancy "LEAKS: none", CI Security Scan green);
  - the organisational gaps.
- `SECURITY_AUDIT_CHECKLIST.md`: marked as a template (SEC-003 `JWT_SECRET_KEY` no longer matches the RS256 design).
- `CLINICAL_HAZARD_REGISTER.md`:
  - still a draft, with **no hazard accepted**;
  - H-14 and H-10 controls now on both clients;
  - H-08 still Unacceptable;
  - H-16 blocked by the deferred providers.
- `CLINICAL_SAFETY_REVIEW_PACK.md`:
  - unsigned;
  - lists the rules added after 2026-11-19 that its sections do not yet describe.
- `PRIVACY_AND_PENTEST_PACK.md`: the scope additions (mobile, sessions, radiology images, self-registration).

## 13. Features verified as implemented (with what "verified" means)

### 13a. Current working tree (latest verified results)

Run on 2026-12-02 in the follow-up verification, on a scratch copy of the **working tree**: HEAD `0f33039` plus 64 modified/untracked files (each byte-compared with `cmp`) and the 36 working-tree deletions mirrored. This includes the uncommitted Docker/settings changes and the concurrent session's password show/hide feature (web `PasswordInput`, mobile `hms_text_field.dart`, two new test files).

| Suite | Result |
|---|---|
| Backend `manage.py test` (testing settings, SQLite) | **1,572 passed, 38 skipped** (PostgreSQL-only); tenancy "LEAKS: none"; `makemigrations --check`: no changes |
| Web unit (Vitest) | **283 passed** (56 files) |
| Web production build | **Successful**; main chunk 470 kB (133.6 kB gzip) |
| ESLint | **0 errors, 16 warnings** |
| `flutter analyze` | **No issues** |
| `flutter test` | **786 passed, 59 skipped** (opt-in live tests) |
| Android debug APK (`flutter build apk --debug`) | **Successfully built** (`app-debug.apk`, 188 MB) |
| iOS simulator build (`flutter build ios --simulator --debug`, iOS 26.5 runtime) | **Runner.app successfully built, but not launched** |

**Build vs execution:** the Android and iOS rows are *builds only*. In this audit the app was **not installed or run** on any emulator, simulator or device. The on-device role walks (Android emulator and iOS simulator, 8 roles, 123 pages) are reported in commit `c1def91` and were not re-run.

**Release builds:** release-signed Android (upload keystore, M-1) and iOS (signing, TestFlight/App Store) builds remain **NOT VERIFIED**: none was attempted, and no signing material exists.

Not re-run on the working tree: Playwright E2E and PostgreSQL row-lock tests (green in CI on `0f33039` only).

### 13b. Earlier run on commit `0f33039` (superseded by 13a)

Test runs on a clean copy of `0f33039`, 2026-12-02 (before the concurrent changes):

| Suite | Command | Result |
|---|---|---|
| Backend | `manage.py test --noinput` (testing settings, SQLite) | **1,569 tests OK, 38 skipped** (PostgreSQL-only), 81 s; tenancy "LEAKS: none", "SERVER ERRORS: none" |
| Migrations | `makemigrations --check --dry-run` | No changes detected |
| OpenAPI | `manage.py spectacular` | 0 errors, 52 warnings |
| Web unit | `npx vitest run` | **55 files, 278 tests passed** |
| Web lint | `eslint -c eslint.config.cjs .` | 0 errors, 16 warnings |
| Web build | `vite build` | OK; main chunk 469 kB (133 kB gzip) |
| Mobile | `flutter analyze`; `flutter test` | No issues; **783 passed, 59 skipped** |
| CI (GitHub Actions, `0f33039`, 2026-12-01) | CI Pipeline run 46673359047; Mobile CI run 46673359117 | Backend lint, backend tests (incl. PostgreSQL 16 service), frontend lint and build, **Playwright E2E**, security scan, Docker build test, mobile analyze/format/test/debug APK: all success. Deploy jobs skipped (placeholders) |

**Implemented and covered by those automated tests** (backend + web, and mobile where listed in `KNOWN_LIMITATIONS.md`):
- multi-hospital tenancy and per-hospital roles; staff invitations, device sessions, break-glass;
- patient registration with UHID; portal; consent, record sharing, family access, DPDP rights requests;
- appointments and slot capacity; OPD queue (one called patient per doctor);
- consultation with structured notes, ICD-10, prescriptions and revisions, certificates, referrals, immunizations;
- laboratory with reference ranges, critical values and rejection; radiology with images;
- pharmacy dispensing, returns, H1 register, transcription;
- procurement and inventory;
- IPD, MAR with PRN limits, discharge;
- emergency; blood bank;
- billing with automatic charges, price list, unbilled sweep, advances, refunds;
- hospital services (OT, ambulance, mortuary, CSSD, laundry, leave, feedback, templates);
- reports and KPIs; audit log; English/Hindi.

"Verified" here means automated tests and CI. **No module has been verified with real users, real providers or on a real host.**

## 14. Features still partially implemented

- L-3: no screen to manage lab reference ranges (API only) on web or mobile; no ranges ship.
- Medication safety: starter interaction list (8 rules), no dose-range checking (H-08), salt-text substitution only.
- B-5: pharmacy refunds not reflected in Billing; `laboratory_revenue` is null by design.
- AI discharge-summary assist: drafts assembled from records without a provider; no patient-friendly version.
- J6 HR: leave only (no payroll, attendance or roster); feedback entered by staff only.
- Role customisation: narrow-only per module.
- Web Compounder page: patient, order, vitals and billing tabs are placeholders (MOCK); identity fixed 2026-12-02 (§19).
- C4 visit dashboard: no separate "nurse-seen" state (NOT VERIFIED whether OPD triage covers the need).
- Traceability rows marked PARTIAL (11) and the 9 "DONE" rows awaiting end-to-end verification.

## 15. Features deferred or on hold

By the owner's instruction (2026-11-25) and kept DEFERRED / ON HOLD:
- Twilio Verify OTP (staff and patients);
- Twilio SMS and WhatsApp;
- Twilio voice-call fallback (default `noop`);
- external Whisper / speech-to-text;
- external LLM providers (AI scribe drafting, discharge assist).

Code exists for each and is tested only with mocks. Without credentials, sends are logged as skipped and the AI scribe answers 503 in production. No external-integration test was run or invented.

Also blocked on outside parties:
- ABDM sandbox and certification;
- real-host staging (L1);
- clinical safety sign-off (L4);
- penetration test and DPDP assessment (L5);
- Android upload keystore (M-1);
- iOS signing.

ML/DL forecasting (K9) is deliberately not built.

## 16. Items that could not be verified

- Playwright E2E locally and PostgreSQL row-lock tests locally (both were green in CI on `0f33039`).
- Any run on a device, emulator or simulator: the Android APK and the iOS simulator app were **built** (§13a) but not installed or launched; both role walks are as reported in `c1def91`.
- Release-signed Android and iOS builds: NOT VERIFIED.
- The Docker development stack: uncommitted, and no container was started.
- Email (SMTP) and Google sign-in with real credentials.
- Production settings end to end. Load-test figures are from 2026-11-19.
- The 116 traceability rows individually. Only totals and the statuses noted were re-checked.
- The fixes listed in the defect register. They were not re-reproduced; their regression tests pass in the suites above.
- The other session's `src/` edits made during this audit.
- Development settings logging SQL parameters; DRF browsable API in development.
- Remaining mobile differences reported by the parity work (some IPD/ER "All actions" extras, blood-bank deep links).

## 17. Remaining documentation inconsistencies

1. **Deleted historical reports.** 12 `docs/` files (and 24 report files elsewhere: 7 in `reports/`, 17 at the root) are deleted in the working tree but committed at `HEAD`. Living documents now say so where they cite them. Three Markdown links still point at deleted files:
   - `STAGING_DEPLOYMENT.md` → `STAGING_DEPLOYMENT_REPORT_2026-11-18.md`;
   - `architecture/current-system.md` and `architecture/implementation-roadmap.md` → `repository-audit.md`.

   **Owner decision needed:** commit the deletions (then those references become history-only) or restore the files (`git restore <path>`).
2. **Backtick references to deleted files.** Several dated reports name deleted files in backticks (e.g. `TEST_EXECUTION_REPORT.md`, `FINAL_PRODUCTION_READINESS_REPORT.md`). They were left unchanged because those reports are historical.
3. **Traceability matrix not re-assessed row by row.** Rows do not cover work after 2026-11-05 or the mobile app. A full re-baseline is a separate task.
4. **Missing planned documents.** `SECURITY.md` and `BACKUP_AND_RESTORE.md`, planned in the master plan §5, were never written. Their content is split across `SECURITY_AUDIT.md`, `SECURITY_HARDENING_2026-11-19.md`, `DISASTER_RECOVERY.md` and `STAGING_DEPLOYMENT.md`.
5. **Hindi-language guide.** `MANUAL_TEST_GUIDE.md` is in Hinglish while the rest is English. Its checklist has no lines yet for radiology or the newer features.
6. **Generic templates.** `DISASTER_RECOVERY.md` and `ROLLBACK_STRATEGY.md` still contain generic Kubernetes and monitoring material that does not match the Compose deployment. It is flagged in their status notes but not removed.
7. **Unused example variables.** `.env.example` lists `SECURE_HSTS_PRELOAD` and `SECURE_HSTS_INCLUDE_SUBDOMAINS`, which no code reads. They are documented in `ENVIRONMENT.md`; the example file itself was not changed (documentation-only task).

### Code-side issues found (reported, not changed)

- 11 `.pyc` files under `backend/**/__pycache__/` are tracked in git.
- ~~The web Compounder page shows a hard-coded staff identity.~~ **Fixed 2026-12-02** (§19, Task B); its lists remain local-only.
- `interoperability/fhir/serializers.py` and unserved FHIR mappers remain (an earlier open decision).
- ~~drf-spectacular reports an operationId collision for the two `users/.../invite/` POST routes.~~ **Fixed 2026-12-02** (§19, Task D). 7 other collisions remain (consent forms/records, documents and categories, FHIR metadata and resources, imaging images), listed in `backend/config/test_openapi_operation_ids.py`.

## Consistency check (run 2026-12-02 after the edits)

| Check | Result |
|---|---|
| Internal Markdown links (`docs/**`, root and mobile README; 130 relative links) | All resolve except the 3 links to deleted-in-working-tree files in §17.1. **Re-checked in the follow-up verification: still 3 broken.** The 36 historical files have **not** been restored (restoring them needs the owner's explicit permission), so these links were deliberately left unchanged; they resolve again once the files are restored (this report's own 10 inbound links resolve now that it exists) |
| Contradictory implementation statuses | Phrases "not mounted", "localStorage" (as open), "254/217 tests", "114 migrations", "no ICD-10", "iOS has never been built", "no viewer page": remaining hits are only inside sections marked historical or dated reports with banners |
| Outdated test counts in living docs | Living docs now cite the 2026-12-02 runs; older counts remain only in dated sections |
| Historical reports identifiable | All 10 on-disk dated reports carry a banner; the 12 `HEAD`-only reports are listed as historical in `docs/README.md` |
| README reflects the current project | Root README status, stack, module table, structure, test counts and security notes updated; the uncommitted Docker section in it was kept |
| No application source code modified by this audit | Confirmed: this audit edited only `.md` files (§18). Non-Markdown files with uncommitted changes all predate the audit or belong to the concurrent session above |

## 18. Exact files modified by this audit

Created (1):
- `docs/DOCUMENTATION_SYNCHRONIZATION_REPORT_2026-12-02.md`

Modified (38):
- `README.md` (root; on top of existing uncommitted edits)
- `hospital-automate-mobile/README.md`
- `docs/README.md`
- `docs/ARCHITECTURE.md`
- `docs/DATABASE.md`
- `docs/API_DOCUMENTATION.md`
- `docs/ENVIRONMENT.md`
- `docs/KNOWN_LIMITATIONS.md`
- `docs/REQUIREMENTS_TRACEABILITY.md`
- `docs/PRODUCTION_READINESS_MASTER_PLAN.md`
- `docs/DEFECT_REGISTER.md`
- `docs/SECURITY_AUDIT.md`
- `docs/SECURITY_AUDIT_CHECKLIST.md`
- `docs/DEPLOYMENT.md`
- `docs/DEPLOYMENT_CHECKLIST.md`
- `docs/STAGING_DEPLOYMENT.md`
- `docs/OPERATIONS_RUNBOOK.md`
- `docs/DISASTER_RECOVERY.md`
- `docs/ROLLBACK_STRATEGY.md`
- `docs/LOAD_TEST.md`
- `docs/MANUAL_TEST_GUIDE.md`
- `docs/DOCKER.md` (untracked file)
- `docs/DPDP_COMPLIANCE.md`
- `docs/PRIVACY_AND_PENTEST_PACK.md`
- `docs/CLINICAL_HAZARD_REGISTER.md`
- `docs/CLINICAL_SAFETY_REVIEW_PACK.md`
- `docs/CLINICAL_WORKFLOW_VALIDATION_2026-11-19.md` (banner only)
- `docs/DPDP_ASSESSMENT_PREP_2026-11-19.md` (banner only)
- `docs/SECURITY_HARDENING_2026-11-19.md` (banner only)
- `docs/PRODUCTION_READINESS_AUDIT_2026-11-18.md` (banner only)
- `docs/PRODUCTION_READINESS_AUDIT.md` (banner only)
- `docs/IMPLEMENTATION_CHANGELOG.md` (banner only)
- `docs/architecture/current-system.md` (banner)
- `docs/architecture/target-system.md` (banner)
- `docs/architecture/implementation-roadmap.md` (banner)
- `docs/architecture/risks-and-dependencies.md` (banner)
- `docs/architecture/phase-3-plan.md` (banner)
- `docs/architecture/phase-3-rbac-decisions-plan.md` (banner)

Not modified: `docs/DEPLOYMENT_GUIDE.md`, every file under `reports/`, all application code, settings, migrations, Docker files, `.env*` files and the 12 deleted historical documents.

## 19. Follow-up corrections (2026-12-02, after the verification pass)

Code changes made at the owner's request (not part of the documentation-only task above). Nothing was staged or committed.

| Task | Change | Files | Tests |
|---|---|---|---|
| B — Compounder identity | The page showed a hard-coded staff record ("Rakesh Kumar", role Compounder, fake phone and email) from the initial commit (`2628152`, 2026-09-19), and derived "Admin" from it, so even a real Admin never saw "Add compounder". It now uses the signed-in user's own `/api/auth/staff/me/` data and the role and department of their membership at the selected hospital. A role held at another hospital grants nothing. Missing data stays blank ("—"); no other person's details are ever shown. Shift, qualification, joining date and duty status are not stored for staff logins and are left blank | `src/pages/Compounter.jsx`, new `src/utils/staffIdentity.js` | New `src/__tests__/staffIdentity.test.js` (6) and `compounderIdentity.test.jsx` (4): RED before, GREEN after |
| D — duplicate operationId | `POST /api/v1/users/invite/` and `POST /api/v1/users/{user_id}/invite/` were both `users_invite_create` (the second was renamed `users_invite_create_2`). They are now `users_invite_staff` and `users_resend_staff_invite`. URLs, methods, permissions and request/response schemas are unchanged (schema diff) | `backend/users/staff_invite.py` (`extend_schema(operation_id=…)` only) | New `backend/config/test_openapi_operation_ids.py` (3): fails on any new collision; 7 older collisions are listed as known |

Results on the scratch copy of the working tree with these changes:
- backend 1,575 OK, 38 skipped;
- Vitest 58 files, 293 passed;
- web build OK;
- ESLint 0 errors and 16 warnings (excluding the generated `hospital-automate-mobile/build/` output that the scratch Flutter builds created);
- OpenAPI 0 errors and 51 warnings (was 52);
- Ruff CI gate (E9, F63, F7, F82) clean.

Not changed: the 36 historical files are still deleted in the working tree (restoring them needs the owner's permission), so the 3 links in §17.1 remain broken.

