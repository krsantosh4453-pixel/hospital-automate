#!/usr/bin/env bash
# Write a SYNTHETIC production env file for CI and local rehearsals of
# docker-compose.prod.yml. Every secret is freshly random and every provider
# value is a placeholder: the stack boots with production settings, but it can
# send no e-mail, SMS, WhatsApp, voice call or AI request (deferred integrations
# stay off). Never use the result for a real staging or production host.
#
#   scripts/ci/synthetic-prod-env.sh [TARGET]          # default: .env.production
#   SYNTH_DOMAIN=ci.example.test HTTP_PORT=58080 scripts/ci/synthetic-prod-env.sh
#
# Starts from .env.production.example, so a REQUIRED key added there is also
# exercised here. Refuses to overwrite an existing file.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
EXAMPLE="$ROOT/.env.production.example"
TARGET="${1:-$ROOT/.env.production}"
DOMAIN="${SYNTH_DOMAIN:-ci.example.test}"

[ -f "$EXAMPLE" ] || { echo "Missing $EXAMPLE" >&2; exit 1; }
if [ -e "$TARGET" ]; then
  echo "$TARGET already exists; refusing to overwrite it." >&2
  exit 1
fi

umask 077
workdir="$(mktemp -d)"
trap 'rm -rf "$workdir"' EXIT

openssl genrsa -out "$workdir/jwt.pem" 2048 2>/dev/null
openssl rsa -in "$workdir/jwt.pem" -pubout -out "$workdir/jwt.pub" 2>/dev/null
one_line() { awk 'BEGIN{ORS="\\n"}1' "$1"; }

# KEY=value pairs that replace the example's lines (or are appended).
overrides="$workdir/overrides"
cat > "$overrides" <<EOF
DJANGO_SECRET_KEY=$(openssl rand -hex 40)
ALLOWED_HOSTS=$DOMAIN
CORS_ALLOWED_ORIGINS=https://$DOMAIN
ADMIN_URL=synthetic-admin-$(openssl rand -hex 4)/
DOMAIN_NAME=$DOMAIN
POSTGRES_PASSWORD=$(openssl rand -hex 24)
REDIS_PASSWORD=$(openssl rand -hex 24)
JWT_PRIVATE_KEY=$(one_line "$workdir/jwt.pem")
JWT_PUBLIC_KEY=$(one_line "$workdir/jwt.pub")
EMAIL_HOST=smtp.invalid
EMAIL_HOST_USER=synthetic
EMAIL_HOST_PASSWORD=$(openssl rand -hex 16)
DEFAULT_FROM_EMAIL=Synthetic <noreply@$DOMAIN>
GOOGLE_CLIENT_ID=synthetic-placeholder.apps.googleusercontent.com
STAFF_LOGIN_REQUIRE_OTP=False
PATIENT_OTP_DELIVERY=off
OTP_PROVIDER=disabled
TWILIO_STATUS_CALLBACK_URL=
AI_SCRIBE_ENABLED=False
BACKUP_ENCRYPTION_KEY=$(python3 -c "import base64,os;print(base64.urlsafe_b64encode(os.urandom(32)).decode())")
GUNICORN_WORKERS=2
CELERY_WORKER_CONCURRENCY=2
EOF
# Optional host-port overrides, for hosts where 80/443/5432/8000 are taken.
for var in HTTP_PORT HTTPS_PORT POSTGRES_HOST_PORT BACKEND_HOST_PORT; do
  if [ -n "${!var:-}" ]; then echo "$var=${!var}" >> "$overrides"; fi
done

tmp="$workdir/env"
awk -F= '
  NR == FNR { if (index($0, "=")) { k = $1; v[k] = substr($0, length(k) + 2); order[++n] = k }; next }
  /^[A-Z_][A-Z0-9_]*=/ && ($1 in v) { print $1 "=" v[$1]; seen[$1] = 1; next }
  { print }
  END { for (i = 1; i <= n; i++) if (!(order[i] in seen)) print order[i] "=" v[order[i]] }
' "$overrides" "$EXAMPLE" > "$tmp"

mv "$tmp" "$TARGET"
chmod 600 "$TARGET"
echo "Wrote synthetic $TARGET for $DOMAIN (CI/rehearsal only)."
