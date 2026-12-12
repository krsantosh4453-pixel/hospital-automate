#!/usr/bin/env bash
# Create .env.docker for the Docker development stack (docker-compose.dev.yml)
# from .env.docker.example, replacing every __GENERATE__ with a fresh random
# value. It never overwrites an existing .env.docker: PostgreSQL keeps the
# password from its first start, so a new one here alone would lock Django out.
#
#   scripts/docker/init-env.sh
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
EXAMPLE="$ROOT/.env.docker.example"
TARGET="$ROOT/.env.docker"

if [ -e "$TARGET" ]; then
  echo ".env.docker already exists; left unchanged." >&2
  exit 0
fi
if [ ! -f "$EXAMPLE" ]; then
  echo "Missing $EXAMPLE" >&2
  exit 1
fi

# Hex only: safe inside a URL and in sed replacements.
db_password="$(openssl rand -hex 24)"
secret_key="$(openssl rand -hex 32)"

umask 077
tmp="$(mktemp "$ROOT/.env.docker.XXXXXX")"
trap 'rm -f "$tmp"' EXIT

sed \
  -e "s/^POSTGRES_PASSWORD=__GENERATE__\$/POSTGRES_PASSWORD=${db_password}/" \
  -e "s#^DATABASE_URL=postgres://hms_dev:__GENERATE__@#DATABASE_URL=postgres://hms_dev:${db_password}@#" \
  -e "s/^DJANGO_SECRET_KEY=__GENERATE__\$/DJANGO_SECRET_KEY=${secret_key}/" \
  "$EXAMPLE" > "$tmp"

if grep -v '^[[:space:]]*#' "$tmp" | grep -q "__GENERATE__"; then
  echo "A __GENERATE__ placeholder in .env.docker.example was not replaced; fix the script." >&2
  exit 1
fi

mv "$tmp" "$TARGET"
trap - EXIT
echo "Created .env.docker (readable only by you). Next: docker compose up --build"
