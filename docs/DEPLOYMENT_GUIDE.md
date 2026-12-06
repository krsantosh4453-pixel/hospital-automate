# Deployment Guide (release pipeline)

How a release travels from a commit to a host through GitHub Actions. The host procedure itself (preparing the server, TLS, environment file, first administrator, backups, monitoring) is in [DEPLOYMENT.md](DEPLOYMENT.md) and [STAGING_DEPLOYMENT.md](STAGING_DEPLOYMENT.md); this guide does not repeat it.

**Last verified:** 2026-12-06 (branch `ci/release-pipeline-2026-12-06`, PR #11). CI on GitHub runs `deploy.sh` on every run (first deploy, redeploy with backup, automatic rollback); the failing-migration path (exit 4) was reviewed, not executed. `release.yml`/`deploy.yml` have not run: no staging or production host exists. Status: [CD_AUDIT_REPORT.md](CD_AUDIT_REPORT.md).

Related: [ROLLBACK_GUIDE.md](ROLLBACK_GUIDE.md), [PRODUCTION_READINESS_CHECKLIST.md](PRODUCTION_READINESS_CHECKLIST.md), [OPERATIONS_RUNBOOK.md](OPERATIONS_RUNBOOK.md), [DISASTER_RECOVERY.md](DISASTER_RECOVERY.md).

## 1. Pipeline

| Workflow | Runs when | Does |
|---|---|---|
| `ci.yml` | push or PR to `master`/`main`/`develop`; called by `release.yml` | lint, tests (SQLite and PostgreSQL), Playwright, security scans, image build and scan, production-stack deploy with synthetic secrets, backup/restore and rollback rehearsal |
| `mobile.yml` | push or PR touching `hospital-automate-mobile/**` | analyze, tests, Android debug APK, Android release compile, iOS unsigned release build (macOS) |
| `mobile-integration.yml` | weekly, by hand, PRs changing the integration test | 8-role walk on an Android emulator against a synthetic backend |
| `monitor.yml` | every 30 minutes (from `master`) | `verify_public.sh` for each host in the repository variable `MONITOR_DOMAINS` |
| `release.yml` | push of a `v*` tag, or Actions → Release → Run workflow | CI on that commit → publish images to GHCR → staging → production (tags only, after approval) |
| `deploy.yml` | only when `release.yml` calls it | SSH to the environment's host, run `scripts/deploy/deploy.sh`, then the public checks |

Nothing deploys on an ordinary push or pull request.

## 2. One-time setup (repository owner)

1. **Environments** (Settings → Environments): `staging` and `production` exist (created 2026-12-06). `production` requires the owner's approval and accepts only `v*` tags. Add more reviewers there when the team grows.
2. **Per environment, the same names with different values:**

   | Kind | Name | Value |
   |---|---|---|
   | secret | `DEPLOY_SSH_HOST` | host name or IP of that environment's server |
   | secret | `DEPLOY_SSH_USER` | a deploy-only account in the `docker` group |
   | secret | `DEPLOY_SSH_KEY` | private key of that account (generate one key per environment: `ssh-keygen -t ed25519 -f hms-staging-deploy -N ''`; put the `.pub` in the host's `authorized_keys`) |
   | secret | `DEPLOY_SSH_KNOWN_HOSTS` | `ssh-keyscan -t ed25519 <host>` output, checked against the server's own fingerprint |
   | variable | `DEPLOY_PATH` | the repository checkout on the host, e.g. `/opt/hms` |
   | variable | `DEPLOY_DOMAIN` | the public host name, e.g. `staging.<hospital-domain>` |

   No value belongs in the repository. `deploy.yml` fails with "Environment … is not configured" when any of them is missing.
3. **Registry access.** Images go to `ghcr.io/<owner>/hms-backend` and `hms-frontend`. If the packages are private, log in once on each host: `docker login ghcr.io -u <github-user>` with a token that has only `read:packages`.
4. **Each host** is prepared per [STAGING_DEPLOYMENT.md](STAGING_DEPLOYMENT.md) §3–§6: Docker, firewall, a clone at `DEPLOY_PATH` (not in a synced folder), `.env.production` (`chmod 600`), TLS certificate in `ssl/`, and `BACKUP_DIR` (default `/var/backups/hms`) writable by the deploy account.
5. Done 2026-12-06: `master` requires the 6 CI Pipeline checks (Mobile CI is path-filtered, so it is not required); Dependabot alerts are on. Set `MONITOR_DOMAINS` once hosts exist.

## 3. Releasing

```bash
git tag -a v1.0.0 -m "Release 1.0.0"      # on a commit whose CI is green
git push origin v1.0.0
```

Then watch Actions → Release. Staging deploys automatically; production waits for a reviewer. To deploy a branch to **staging only**, use Actions → Release → Run workflow and pick the branch.

Before approving production, read the staging job log: the migration preview lists every migration the release will apply. Releases with migrations need the read-only checks in [DEPLOYMENT.md](DEPLOYMENT.md) §9–§10 first.

## 4. What `scripts/deploy/deploy.sh` does on the host

```bash
cd /opt/hms && git checkout --detach <sha>
HMS_IMAGE_SOURCE=pull HMS_IMAGE_PREFIX=ghcr.io/<owner>/ scripts/deploy/deploy.sh <sha>
```

1. **Preflight**: release name format, env file present, `docker compose config` valid. Nothing changes if this fails.
2. **Images**: `pull` (default), `build` (on the host, the old manual way), or `local` (already present; used by CI). The running stack is untouched.
3. **Backup**: if PostgreSQL is running, `backup.sh create` (database and media, encrypted). A failed backup stops the deploy.
4. **Migration preview**: `migrate --plan` in a one-off container; it does not migrate.
5. **Switch**: `docker compose up -d --no-build --wait` (the backend migrates first; worker and beat wait for it).
6. **Verify**: `scripts/deploy/verify_host.sh`.
7. Records `RELEASE`, `PREVIOUS` and `DEPLOYED_AT` in `.hms_release`.

| Exit | Meaning | What to do |
|---|---|---|
| 0 | deployed and verified | — |
| 1 | stopped before anything changed | read the error |
| 3 | failed, **automatically rolled back** to the previous images (the release planned no migrations) | investigate the failed release; production is on the previous one |
| 4 | failed and needs a person (the release migrated, or there was nothing to roll back to) | [ROLLBACK_GUIDE.md](ROLLBACK_GUIDE.md) |

Environment knobs: `ENV_FILE`, `COMPOSE_FILE`, `BACKUP_DIR`, `DEPLOY_WAIT_TIMEOUT` (default 600 s), `STATE_FILE`.

## 5. Rehearsing locally (no real secrets)

```bash
git archive HEAD | tar -x -C /some/scratch && cd /some/scratch
scripts/ci/synthetic-prod-env.sh                     # random secrets; Twilio, e-mail and AI off
mkdir -p ssl certbot && openssl req -x509 -newkey rsa:2048 -nodes -days 30 \
  -subj "/CN=ci.example.test" -addext "subjectAltName=DNS:ci.example.test" \
  -keyout ssl/privkey.pem -out ssl/fullchain.pem
docker build -f backend/Dockerfile --target runtime -t hms-backend:test .
docker build -f Dockerfile.frontend --target runtime -t hms-frontend:test .
HMS_IMAGE_SOURCE=local BACKUP_DIR=$PWD/backups scripts/deploy/deploy.sh test
```

On a machine whose ports 80/443/5432/8000 are taken, set `HTTP_PORT`, `HTTPS_PORT`, `POSTGRES_HOST_PORT` and `BACKEND_HOST_PORT` before `synthetic-prod-env.sh`. With Colima, the scratch folder must be under `$HOME`. Never run this against a folder holding a real `.env.production`; the script refuses to overwrite one anyway.

## 6. Mobile releases (manual by design)

CI proves the apps compile: an Android release bundle (debug-signed, discarded) and an unsigned iOS release build. Publishing needs material that must never be in the repository:

- **Android**: the upload keystore and `android/key.properties` (git-ignored); then `flutter build appbundle --release --dart-define=API_ORIGIN=https://<domain>` and upload to Play Console. Application id `com.hospitalautomate.hms_mobile`; version from `pubspec.yaml` (`1.0.0+1`; raise the build number every upload).
- **iOS**: an Apple Developer team, bundle id `com.hospitalautomate.hmsMobile`, signing certificate and provisioning profile, `ios/Flutter/GoogleSignIn.xcconfig` from its `.example`; archive in Xcode or `flutter build ipa`, then TestFlight.

Store publishing needs the owner's explicit approval.
