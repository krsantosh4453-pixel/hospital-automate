# CI Verification Report — 2026-12-06

> Dated report: describes the state on 2026-12-06 and is not rewritten later.
> Scope: the GitHub Actions CI of commit `0f33039` (branch `ui/redesign-2026-10-25`, PR #10), and the CI changes made on 2026-12-06 on branch `ci/release-pipeline-2026-12-06` (draft PR #11, head `365b6d5`).
> Related: [CD_AUDIT_REPORT.md](CD_AUDIT_REPORT.md), [PRODUCTION_READINESS_CHECKLIST.md](PRODUCTION_READINESS_CHECKLIST.md), [DEPLOYMENT_GUIDE.md](DEPLOYMENT_GUIDE.md).

## Final status

**CI STATUS: VERIFIED** — for commit `365b6d5` (PR #11), on GitHub, 2026-12-06.

| Workflow | Run | Result |
|---|---|---|
| CI Pipeline | `47608546627` | all 6 jobs passed: backend 1,569 tests on SQLite (38 PostgreSQL-only skips) and 1,569 on PostgreSQL 16; Playwright 78 passed, 1 flaky (the known theatre test, passed on retry); Trivy filesystem gate and image scans passed; production stack deployed, 120 host/public checks PASS and 0 FAIL, backup restore check passed, broken release rolled back automatically |
| Mobile CI | `47608546632` | Android: analyze clean, 783 tests passed (59 live tests skipped by design), debug APK and **release bundle** (`app-release.aab`, 70.9 MB) built. **iOS on macOS** (Xcode 26.6, Flutter 3.47.9): `Runner.app` built, release, unsigned |
| Mobile integration | `47608546772` | 8-role walk on an Android emulator against a synthetic seed backend: passed=1 skipped=0 failed=0 |

The first run of the changes (`47606830286`/`…284`/`…335`, commit `4fc09ae`) failed twice, and both causes are fixed:
- iOS: `flutter pub get` hit a network socket error reaching pub.dev on the macOS runner. Transient; it passed on the next run.
- E2E: `opd-to-bill` booked "today" with a Mon–Sat demo doctor, so it failed **every Sunday** (IST). This bug predates this work and also affects PR #10. Fixed in `365b6d5` (the test gives its own doctor a daily rota; no assertion removed).

Not covered by this status: the other sessions' uncommitted working-tree changes (§1) until they are committed and run through CI.

## 1. Initial repository state (2026-12-06, before any change)

| Item | State |
|---|---|
| Branch | `ui/redesign-2026-10-25` at `0f33039`, in sync with `origin` |
| Default branch | `master`, **no branch protection**, no rulesets |
| Repository visibility | **public** |
| Working tree | 68 modified, 36 deleted and 20 untracked files from other sessions (application code in `backend/users/*`, `src/pages/*`, mobile l10n; 30+ docs). **Not covered by any CI run.** |
| Git lock | `.git/index.lock`: 0 bytes, modified 2026-12-02 00:29:45. No git process is running and no other session uses the repository, so it is stale. Left in place; it blocks commits. |
| Broken refs | `refs/heads/ui/redesign-2026-10-25 2` and `refs/remotes/origin/ui/redesign-2026-10-25 2` (iCloud duplicates). Git ignores them, but `gitleaks git` scanned 0 commits until it was given `--log-opts=HEAD`. |
| GitHub secrets / variables | none |
| GitHub environments | only `copilot`. There is no `staging` or `production` environment. |
| Dependabot alerts | disabled |
| Code scanning / secret scanning | 0 open alerts / 0 open alerts |

## 2. CI architecture (as found)

| Workflow | Trigger | Jobs |
|---|---|---|
| `ci.yml` "CI Pipeline" | push and PR to `master`, `main`, `develop` | `backend-lint`, `frontend-lint`, `backend-tests`, `e2e`, `security-scan` run in parallel → `docker-build` (needs all five) → `deploy-staging`, `deploy-production` (placeholders, see §6) |
| `mobile.yml` "Mobile CI" | push and PR to the same branches, only when `hospital-automate-mobile/**` or the workflow changes | `mobile`: Flutter analyze, test, Android debug build |

Feature-branch pushes run CI only through a pull request.

## 3. Verification matrix

Evidence for "GitHub" rows: CI run `46673359047` and Mobile run `46673359117` (PR #10, head `0f33039`, 2026-12-01). The logs were read; the badge was not relied on.

| Component | Check | Command | Expected | Actual | Result |
|---|---|---|---|---|---|
| Workflows | YAML and expression lint | `actionlint .github/workflows/*.yml` (rhysd/actionlint 1.7.7, embeds shellcheck) | no findings | none (after 3 fixes, §7) | PASS (local) |
| Backend | Ruff correctness rules | `ruff check backend/ --select E9,F63,F7,F82` | 0 | "All checks passed!" | PASS (GitHub) |
| Backend | Django system check | `python manage.py check` | no issues | no issues | PASS (GitHub) |
| Backend | Missing migrations | `python manage.py makemigrations --check --dry-run` | none | none | PASS (GitHub) |
| Backend | Tests on SQLite | `python manage.py test --noinput` | all pass | 1,569 tests, OK (38 skipped: PostgreSQL-only row-lock tests) | PASS (GitHub) |
| Backend | Tests on PostgreSQL 16 | same, with `TEST_DATABASE_URL` and `REQUIRE_ROW_LOCK_TESTS=1` | all pass, no skips | 1,569 tests, OK, 0 skipped | PASS (GitHub) |
| Backend | Auth, RBAC, hospital isolation, workflows | covered by the suite (`security_tests/test_tenant_isolation.py`, `test_auth*.py`, `test_e2e_workflows.py`, `test_financial_integrity.py`, …) | pass | pass | PASS (GitHub) |
| Web | ESLint | `npm run lint` | 0 errors | pass | PASS (GitHub) |
| Web | Unit and integration tests | `npm test` (Vitest) | all pass | 55 files, 278 tests passed | PASS (GitHub) |
| Web | Production build | `npm run build` | builds | built, `dist/` uploaded | PASS (GitHub) |
| Web | Browser E2E | `npx playwright test` (own backend with `config.settings.e2e` + Vite) | all pass | 77 passed | PASS (GitHub) |
| Web | TypeScript | — | — | the frontend is JavaScript (JSX); there is no TypeScript to check | NOT APPLICABLE |
| Flutter | l10n up to date, format, analyze | `flutter gen-l10n && git diff --exit-code`, `dart format --set-exit-if-changed`, `flutter analyze` | clean | "No issues found!" | PASS (GitHub) |
| Flutter | Unit and widget tests | `flutter test` | all pass | 783 passed, 59 skipped (live-server tests that need `HMS_LIVE_*` credentials) | PASS (GitHub) |
| Android | Debug build | `flutter build apk --debug` | builds | `app-debug.apk` built | PASS (GitHub) |
| Android | Release compile (R8) | `flutter build appbundle --release` (new) | builds | `app-release.aab` 70.9 MB (run 47608546632) | PASS (GitHub) |
| Android | Signing safety | read `android/app/build.gradle.kts` | release never falls back to the debug key silently | stops without `key.properties` unless `hmsAllowDebugReleaseSigning=true` is passed explicitly | PASS (inspection) |
| iOS | Release build on macOS | `flutter build ios --release --no-codesign` on `macos-latest` (new) | builds | `Runner.app` 31.2 MB, Xcode 26.6 (run 47608546632) | PASS (GitHub) |
| Flutter | Integration test on an emulator | `mobile-integration.yml`: `flutter test integration_test/role_walk_test.dart` on API 34 x86_64 against `seed_demo` (new) | every role walked | passed=1 skipped=0 failed=0 (run 47608546772) | PASS (GitHub) |
| Docker | Compose files valid | `docker compose -f docker-compose.prod.yml config -q` (+ blank-password refusal, dev file) | valid; blank `REDIS_PASSWORD` refused | as expected | PASS (GitHub) |
| Docker | Backend and frontend images build | `docker/build-push-action` targets `runtime` | build | built | PASS (GitHub, local) |
| Docker | Production stack starts and is healthy | `scripts/deploy/deploy.sh test` → `verify_host.sh` (new) | all checks pass | 31/31 PASS, 7 services healthy, 82 s | PASS (local) |
| Docker | Public-facing checks | `scripts/deploy/verify_public.sh ci.example.test` LOCAL mode (new) | all pass | 31/31 PASS | PASS (local) |
| Docker | Backup, restore check | `deploy.sh` (backup first) + `backup.sh restore-check` (new) | restored = live | 152 tables / 207 migrations on both sides, 3 s | PASS (local) |
| Docker | Automatic rollback | deploy a release whose web process cannot start (new) | exit 3, previous images running, checks pass | exit 3; `hms-backend:test` running; all host checks pass | PASS (local) |
| Security | Trivy filesystem scan → code scanning | `trivy fs .` (SARIF upload) | uploaded | uploaded; 0 open alerts. It does not fail the build. | PASS (advisory) |
| Security | Bandit | `bandit -r backend/ -ll` | no medium/high | none | PASS (GitHub) |
| Security | Python dependencies | `pip-audit -r backend/requirements-lock.txt` | none | "No known vulnerabilities found" | PASS (GitHub) |
| Security | JS dependencies | `npm audit --audit-level=high` | none high | 0 vulnerabilities | PASS (GitHub) |
| Security | Image scan (new gate: fixable CRITICAL) | Trivy 0.69 `image --ignore-unfixed` | 0 CRITICAL | backend 0, frontend 0 | PASS (local) |
| Security | Image scan, fixable HIGH (informational) | same, `--severity HIGH` | — | before the Dockerfile fix: backend 8, frontend 13. After: backend 1 (triaged, §8), frontend 0 | PASS (local) |
| Security | Secrets in the tree | `gitleaks dir .` (8.30.1) | no real secrets | 27 hits, all synthetic test passwords, a test idempotency key and one doc false positive | PASS (local) |
| Security | Secrets in history | `gitleaks git --log-opts=HEAD` | no real secrets | 249 commits, 30 hits: the same test fixtures plus 2 API-path false positives | PASS (local) |
| Security | Env and key files untracked | `git ls-files`, `git check-ignore` | untracked and ignored | `.env`, `backend/.env`, `.env.production`, `key.properties`, `demo-logins.local` are all ignored and untracked | PASS (local) |
| GitHub Actions | Failure propagation | recent red runs inspected | real failures turn the run red | npm audit (2026-12-01), forecasting test at the IST date boundary (2026-11-29, fixed in `55de4de`), Flutter format/l10n/test failures: each failed its run | PASS (GitHub) |
| GitHub Actions | Token permissions | repository default + workflow | read-only | repository default `read`. `ci.yml` now declares `contents: read`; only `security-scan` adds `security-events: write` | PASS |

## 4. Passed, failed and blocked

- **Passed on GitHub at `0f33039`:** all 6 CI jobs and the Mobile job.
- **Failed:** none at `0f33039`. Earlier failures were real defects, fixed in later commits (§3, failure propagation).
- **Blocked:** none.
- **Not covered:** the uncommitted working-tree changes from other sessions (§1).

## 5. Issues found in the existing CI

| # | Finding | Severity | Status |
|---|---|---|---|
| CI-1 | `deploy-staging` and `deploy-production` only ran `echo`; a successful run implied a deployment that never happened. `deploy-production` could never trigger: it needs a `v*` tag, but `on.push` lists only branches. | High (false green) | Fixed: removed. CD moved to `release.yml`/`deploy.yml` ([CD_AUDIT_REPORT.md](CD_AUDIT_REPORT.md)). |
| CI-2 | No job started the production stack. `docker-build` only built the images and ran `manage.py check` under *testing* settings. | High | Fixed: production stack deploy, host and public checks, backup/restore and rollback rehearsal in `docker-build`. |
| CI-3 | No iOS build anywhere; Android built only in debug (R8/minify never exercised). | High | Fixed and passing on GitHub (`ios` job on macOS, Android release compile, emulator role walk). |
| CI-4 | Built images were never scanned. | Medium | Added Trivy image scans (fail on fixable CRITICAL). |
| CI-5 | Fixable HIGH OS vulnerabilities in both runtime images (OpenSSL, zstd, busybox, libxml2). | Medium | Fixed: distro security updates in both runtime stages; verified by rescan. |
| CI-6 | No job timeouts (a hung job could run 6 hours); no concurrency (superseded PR runs kept running). | Low | Fixed. |
| CI-7 | No explicit `permissions` in `ci.yml`. The repository default is read-only, so this was not exploitable. | Low | Fixed (explicit least privilege). |
| CI-8 | Trivy filesystem scan is advisory (no exit code); findings appear only in code scanning. | Info | Fixed: a gate step fails on fixable HIGH/CRITICAL and secrets (passing). |
| CI-9 | No branch protection on `master`; Dependabot alerts disabled. | Medium | Fixed 2026-12-06: `master` requires the 6 CI checks (no force push, no deletion); Dependabot alerts on. |
| CI-10 | Full Ruff style rules are off (~1,500 pre-existing findings, documented in `ci.yml`). | Info | Unchanged. |
| CI-11 | E2E `opd-to-bill` failed every Sunday (books today with a Mon–Sat doctor). | High (red CI one day a week) | Fixed in `365b6d5`. |

## 6. Fixes implemented (branch `ci/release-pipeline-2026-12-06`, PR #11)

| File | Change |
|---|---|
| `.github/workflows/ci.yml` | `workflow_call` trigger; `permissions: contents: read`; concurrency (cancels superseded PR runs only); timeouts on every job; `docker-build` gains Trivy image scans, a production-stack deploy with synthetic secrets, public checks, a redeploy with backup and restore check, and an automatic-rollback rehearsal; the two placeholder deploy jobs are removed |
| `.github/workflows/mobile.yml` | concurrency, timeout, Android release compile check (debug-signed through the explicit switch, bundle deleted), new `ios` job (macOS, unsigned release build) |
| `scripts/ci/synthetic-prod-env.sh` (new) | writes a synthetic `.env.production` from `.env.production.example`: random secrets, placeholder providers, Twilio/OTP/AI off; refuses to overwrite an existing file |
| `scripts/deploy/deploy.sh` (new) | host deployment script used by CI and CD (see [DEPLOYMENT_GUIDE.md](DEPLOYMENT_GUIDE.md)) |
| `docker-compose.prod.yml` | optional `HMS_IMAGE_PREFIX` on the two app images (empty by default, so behaviour is unchanged) |
| `backend/Dockerfile`, `Dockerfile.frontend` | runtime stages apply distro security updates |
| `ci.yml` security-scan | Trivy filesystem gate: fixable HIGH/CRITICAL and secrets fail the build |
| `.github/workflows/mobile-integration.yml` (new) | emulator role walk against a synthetic `seed_demo` backend; fails if the walk is skipped |
| `.github/workflows/monitor.yml` (new) | scheduled `verify_public.sh` of the hosts in `MONITOR_DOMAINS` |
| `e2e/opd-to-bill.spec.js` | Sunday failure fixed (CI-11) |
| Repository settings | `master` protected by the 6 CI checks; Dependabot alerts on; environments `staging` and `production` (required reviewer, `v*` tags only) |

## 7. Re-verification after the fixes

| Run | Result |
|---|---|
| actionlint on all 4 workflows | first run: `runner` context not allowed in job `env`, SC2209, SC2012. Fixed; second run clean |
| shellcheck `-S warning` on `scripts/deploy/*.sh`, `scripts/ci/*.sh` | clean |
| The two new `docker-build` steps, extracted from `ci.yml` with `yq` and run with `bash --noprofile --norc -eo pipefail` (as GitHub does) | run 1 (before the Dockerfile fix): pass. Run 2 (rebuilt, upgraded images): pass, 31 + 62 checks, 0 failures |
| Early refusals of `deploy.sh` | invalid tag → exit 1; missing env file → exit 1; missing image → exit 1 **before** any backup (an ordering flaw found and fixed during testing) |

The local runs used host ports 58080/58443/55440/58000, because this Mac already runs PostgreSQL on 5432 and other services. GitHub runners use the defaults. The local machine has no `timeout` command and runs Docker through Colima.

## 8. Remaining CI limitations

1. ~~The GitHub run of the changed workflows~~: done, all green (see Final status).
2. `macos-latest` currently gives Xcode 26.6, which works with Flutter 3.47.9. The job prints the toolchain, so a future image change is visible in the log; pin a `macos-*` label if it ever breaks.
3. Backend image: one fixable HIGH is reported for `setuptools 70.3.0` (CVE-2025-47273, path traversal in `PackageIndex` downloads). Trivy gives no file path for it and no `70.3.0` file exists in the image. The application's venv has `setuptools 84.2.1`. This is a build-time tool issue, not reachable at run time. Triaged, not gated.
4. Trivy's Java DB download failed locally (network EOF); the local backend rescan skipped the two Debian `gettext` jar directories. CI scans with the default scope.
5. Mobile integration runs weekly and on changes to the test (not on every push: about 15 minutes). The `test/live/*` suites, which need hand-made seed fixtures, stay manual.
6. CI does not cover the uncommitted working-tree changes until they are committed and pushed.
7. The E2E theatre test is still flaky (passes on retry).
