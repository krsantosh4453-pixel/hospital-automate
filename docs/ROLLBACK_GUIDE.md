# Rollback Guide

What to do when a release fails on a host deployed with `docker-compose.prod.yml` and `scripts/deploy/deploy.sh`. This is the short operational guide. Background, triggers and Kubernetes notes are in [ROLLBACK_STRATEGY.md](ROLLBACK_STRATEGY.md); the rehearsed details are in [STAGING_DEPLOYMENT.md](STAGING_DEPLOYMENT.md) §9 and §13.

**Last verified:** 2026-12-06. Case A ran locally (Colima, synthetic data) and runs in CI on every `ci.yml` run. Cases B and C follow procedures last rehearsed locally on 2026-11-18. None of them has been done on a real host.

Run every command from the repository checkout on the host (e.g. `/opt/hms`), with:

```bash
dc() { docker compose --env-file .env.production -f docker-compose.prod.yml "$@"; }
export HMS_IMAGE_PREFIX=ghcr.io/<owner>/   # leave empty for images built on the host
cat .hms_release                            # RELEASE=<last good>  PREVIOUS=<one before>
```

**Never** run `dc down -v`: it deletes the database and media volumes.

## First: which case?

| `deploy.sh` exit, or symptom | Case |
|---|---|
| 3: "rolled back to <previous>; it passes verify_host.sh" | **A**, already done. Investigate only. |
| 4, and the log says "this release migrated the database" | **B** |
| Data is wrong or lost, or a migration cannot be reversed | **C** |
| A release looked fine but misbehaves hours later | find out whether it migrated (`migrate --plan` from the deploy log, or `dc exec backend python manage.py showmigrations`), then **A** or **B** |

## Case A: the release added no migrations, so switch images

```bash
HMS_RELEASE=<previous> dc up -d --no-build --wait
scripts/deploy/verify_host.sh
```

`deploy.sh` does this automatically when verification fails. Rehearsed result: healthy again in about 20 s.

## Case B: the release migrated the database

The database now has the new schema, and the old images may not run against it. Decide with the release notes, not under time pressure: **forward-fixing** (a new release) is often safer than reversing a migration.

To reverse:
1. Make sure the backup `deploy.sh` took is there: `ls -t /var/backups/hms/hms_backup_*.enc | head -1`.
2. With the **new** image still running, list what the release applied (the deploy log has the preview), then reverse it app by app, to the last migration of the previous release:

   ```bash
   dc exec backend python manage.py showmigrations <app>
   dc exec backend python manage.py migrate <app> <last migration of the previous release>
   ```

3. Switch images and verify:

   ```bash
   HMS_RELEASE=<previous> dc up -d --no-build --wait
   scripts/deploy/verify_host.sh
   ```

Caveats: reversing drops the columns and tables the migration added, with their data. Records hidden as "entered in error" become visible again if that migration is reversed (`DEPLOYMENT.md` §9). Reversing `terminology` deletes ICD-10 rows; the next start reloads the starter set.

## Case C: restore the pre-deploy backup into a NEW database

The live database is never overwritten; the damaged one stays for investigation.

```bash
dc stop backend celery-worker celery-beat
scripts/deploy/backup.sh restore /var/backups/hms/hms_backup_<UTC>.sql.gz.enc hms_prod_restored_<date>
# edit .env.production: POSTGRES_DB=hms_prod_restored_<date>
HMS_RELEASE=<previous> dc up -d --no-build --wait
scripts/deploy/verify_host.sh
```

Media: decrypt the matching `hms_media_<UTC>.tar.gz.enc` and unpack it into the media volume, only after checking what it would overwrite. Anything written after the backup is lost from the restored database; record what was lost for the clinical and DPDP incident process.

Rehearsed (2026-11-18, local): 52 s from data loss to running on the restored database.

## After any rollback

1. Leave `.hms_release` as it is: `deploy.sh` writes it only after a successful deploy.
2. Record the incident: time, release, case, data impact ([OPERATIONS_RUNBOOK.md](OPERATIONS_RUNBOOK.md)).
3. Run `scripts/deploy/verify_public.sh <domain>` from outside the host.
4. Fix forward with a new tag; do not re-run the failed tag unchanged.
