#!/usr/bin/env bash
# Deploy one release of the docker-compose.prod.yml stack on this host.
# Run from the repository root, checked out at the commit being deployed.
#
#   scripts/deploy/deploy.sh RELEASE
#
# RELEASE is the image tag (git SHA or vX.Y.Z); it becomes HMS_RELEASE.
#
# Environment:
#   HMS_IMAGE_SOURCE     pull (default) | build | local (images already on the host)
#   HMS_IMAGE_PREFIX     registry prefix for pull, e.g. ghcr.io/<owner>/ (with the slash)
#   ENV_FILE, COMPOSE_FILE, BACKUP_DIR   as in backup.sh
#   DEPLOY_WAIT_TIMEOUT  seconds to wait for healthy services (default 600)
#   STATE_FILE           where the deployed release is recorded (default .hms_release)
#
# Order: preflight -> images -> encrypted backup (whenever a database is
# running; no backup, no deploy) -> migration preview -> up --wait ->
# scripts/deploy/verify_host.sh.
#
# When the new release fails after `up`:
#   - it planned NO migrations and the previous release is known: switch back
#     to the previous images automatically and verify again (exit 3);
#   - otherwise leave everything as it is and stop (exit 4). Reversing a schema
#     change is a human decision: docs/ROLLBACK_GUIDE.md.
# Exit codes: 0 deployed, 1 stopped before anything changed, 3 failed and
# rolled back, 4 failed and needs a human.
set -euo pipefail

ENV_FILE=${ENV_FILE:-.env.production}
COMPOSE_FILE=${COMPOSE_FILE:-docker-compose.prod.yml}
STATE_FILE=${STATE_FILE:-.hms_release}
HMS_IMAGE_SOURCE=${HMS_IMAGE_SOURCE:-pull}
DEPLOY_WAIT_TIMEOUT=${DEPLOY_WAIT_TIMEOUT:-600}
export HMS_IMAGE_PREFIX=${HMS_IMAGE_PREFIX:-}
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

log() { printf '%s deploy: %s\n' "$(date -u +%Y-%m-%dT%H:%M:%SZ)" "$*"; }
die() { log "ERROR: $1"; exit "${2:-1}"; }
# Compose with an explicit release; the shell value wins over the env file.
dc_at() { local release=$1; shift; HMS_RELEASE="$release" docker compose --env-file "$ENV_FILE" -f "$COMPOSE_FILE" "$@"; }

RELEASE=${1:-}
[[ "$RELEASE" =~ ^[A-Za-z0-9][A-Za-z0-9._-]{0,127}$ ]] || die "usage: $0 RELEASE (an image tag such as a git SHA or v1.2.3)"
case "$HMS_IMAGE_SOURCE" in pull|build|local) ;; *) die "HMS_IMAGE_SOURCE must be pull, build or local" ;; esac

# ---- 1. Preflight: nothing changes if any of this fails ---------------------
[ -f "$ENV_FILE" ] || die "$ENV_FILE not found (see docs/DEPLOYMENT.md §2)"
dc_at "$RELEASE" config -q || die "compose configuration is invalid"

running_tag() {
  local id image
  id=$(dc_at "$RELEASE" ps -q backend 2>/dev/null || true)
  [ -n "$id" ] || return 0
  image=$(docker inspect -f '{{.Config.Image}}' "$id" 2>/dev/null || true)
  printf '%s' "${image##*:}"
}
PREVIOUS=$(running_tag)
if [ -z "$PREVIOUS" ] && [ -f "$STATE_FILE" ]; then
  PREVIOUS=$(sed -n 's/^RELEASE=//p' "$STATE_FILE")
fi
log "deploying $RELEASE (previous: ${PREVIOUS:-none}, images: $HMS_IMAGE_SOURCE)"

# ---- 2. Images (the running stack is untouched) ----------------------------
case "$HMS_IMAGE_SOURCE" in
  pull)  dc_at "$RELEASE" pull backend frontend || die "could not pull ${HMS_IMAGE_PREFIX}hms-{backend,frontend}:$RELEASE" ;;
  build) dc_at "$RELEASE" build backend frontend || die "image build failed" ;;
  local) for img in hms-backend hms-frontend; do
           docker image inspect "${HMS_IMAGE_PREFIX}$img:$RELEASE" >/dev/null 2>&1 \
             || die "image ${HMS_IMAGE_PREFIX}$img:$RELEASE is not on this host"
         done ;;
esac

# ---- 3. Backup, whenever there is a database to lose --------------------------
if [ -n "$(dc_at "$RELEASE" ps -q --status running postgres 2>/dev/null)" ]; then
  [ -n "$PREVIOUS" ] || die "a database is running but the current release is unknown; back up by hand first"
  log "backing up with the running release's image ($PREVIOUS)"
  HMS_RELEASE="$PREVIOUS" "$HERE/backup.sh" create || die "backup failed; nothing was deployed"
else
  log "no running database: first deployment, nothing to back up"
fi

# ---- 4. Migration preview (does not migrate) ----------------------------------
dc_at "$RELEASE" up -d --wait --wait-timeout "$DEPLOY_WAIT_TIMEOUT" postgres redis \
  || die "postgres/redis did not become healthy"
plan=$(dc_at "$RELEASE" run --rm --no-deps -T -e RUN_MIGRATIONS=false backend python manage.py migrate --plan) \
  || die "migration preview failed; nothing was deployed"
if grep -q "No planned migration operations" <<<"$plan"; then
  MIGRATES=no
  log "migration preview: none planned"
else
  MIGRATES=yes
  log "migration preview: this release WILL migrate the database:"
  printf '%s\n' "$plan"
fi

# ---- 5. Switch and verify -------------------------------------------------------
verify() { ENV_FILE="$ENV_FILE" COMPOSE_FILE="$COMPOSE_FILE" "$HERE/verify_host.sh"; }

rollback_or_stop() {
  log "release $RELEASE FAILED: $1"
  if [ "$MIGRATES" = yes ]; then
    die "this release migrated the database, so no automatic rollback. Backup taken above; follow docs/ROLLBACK_GUIDE.md" 4
  fi
  if [ -z "$PREVIOUS" ] || [ "$PREVIOUS" = "$RELEASE" ]; then
    die "no different previous release to return to; follow docs/ROLLBACK_GUIDE.md" 4
  fi
  log "no migrations were planned: switching back to $PREVIOUS"
  if dc_at "$PREVIOUS" up -d --no-build --wait --wait-timeout "$DEPLOY_WAIT_TIMEOUT" && verify; then
    die "rolled back to $PREVIOUS; it passes verify_host.sh" 3
  fi
  die "rollback to $PREVIOUS did not pass verify_host.sh; follow docs/ROLLBACK_GUIDE.md" 4
}

dc_at "$RELEASE" up -d --no-build --wait --wait-timeout "$DEPLOY_WAIT_TIMEOUT" \
  || rollback_or_stop "services did not become healthy"
verify || rollback_or_stop "verify_host.sh failed"

umask 077
printf 'RELEASE=%s\nPREVIOUS=%s\nDEPLOYED_AT=%s\n' "$RELEASE" "$PREVIOUS" "$(date -u +%Y-%m-%dT%H:%M:%SZ)" > "$STATE_FILE"
log "deployed $RELEASE (previous: ${PREVIOUS:-none})"
