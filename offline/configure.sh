#!/usr/bin/env bash
# configure.sh — write AgenticOps site configuration.
#
# Operates on the installed directory produced by install.sh:
#   .env          Compose interpolation values (pull policy, DOCKER_GID, filter port, public URLs)
#   agent.env     agent-cloud + agent-postgres runtime settings
#   agenthub.env  agenthub bootstrap admin and secrets
#   agentmem.env  agentmem + agentmem-postgres runtime settings
#   secrets/agent-cloud-admin-key  read-only bearer token for dsh reclaim
#   secrets/agent-cloud-tls/       internal CA, TLS cert and nginx config for
#                                  the agent-cloud admin-plane reverse proxy
#
# Values already present are kept as defaults; only empty keys, commented keys and
# known placeholders are filled. Secrets that must be generated are printed once.
#
# Usage:
#   ./configure.sh [--dir <install dir>] [--non-interactive] [--regenerate-secrets]
#                  [--show] [--set KEY=VALUE]...
#
# Keys accepted by --set (case-sensitive):
#   .env:    AGENTICOPS_PULL_POLICY DOCKER_GID A2A_PUBLIC_URL A2A_EXTRA_HOSTS
#            AGENTHUB_PUBLIC_BASE_URL AGENTHUB_COOKIE_SECURE AGENTMEM_ALLOWED_ORIGINS
#   agent:   GATEWAY_BASE_URL GATEWAY_API_KEY GATEWAY_MODEL AGENT_CLOUD_API_KEY
#            AGENT_CREDENTIAL_MASTER_KEY AGENT_POSTGRES_PASSWORD DATABASE_URL
#            ARIA_WEB_SEARCH_URL DSH_SANDBOX_IMAGE
#            DSH_RECLAIM_HEARTBEAT_SEC DSH_RECLAIM_STALE_SEC DSH_RECLAIM_GRACE_SEC
#            DSH_PLUGINS DSH_PLUGIN_SEED DSH_PLUGIN_PNPM_COMMAND
#   hub:     AGENTHUB_BOOTSTRAP_ADMIN_EMAIL AGENTHUB_BOOTSTRAP_ADMIN_PASSWORD
#            AGENTHUB_ENCRYPTION_KEY AGENTHUB_PUSH_SECRET
#            AGENTHUB_DSH_RECLAIM_INTERVAL_SEC AGENTHUB_DSH_RECLAIM_TARGETS
#            AGENTHUB_DSH_RECLAIM_TOKEN_FILE AGENTHUB_DSH_RECLAIM_TIMEOUT_SEC
#            AGENTMEM_MCP_TOKEN AGENTHUB_SKILL_NAMESPACE AGENTHUB_SKILL_AGENT
#            AGENTHUB_SKILL_ROOT
#   mem:     AGENTMEM_POSTGRES_PASSWORD AGENTMEM_PG_DSN AGENTMEM_AUTH_TOKENS

set -Eeuo pipefail
umask 077

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DIR="$SCRIPT_DIR"
INTERACTIVE=1
REGENERATE=0
SHOW=0
SETS=()
GENERATED=()

say() { printf '%s\n' "$*"; }
warn() { printf 'configure.sh: warning: %s\n' "$*" >&2; }
die() { printf 'configure.sh: error: %s\n' "$*" >&2; exit 1; }

usage() {
  sed -n '2,35p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'
  exit 0
}

while [ $# -gt 0 ]; do
  case "$1" in
    --dir) [ $# -ge 2 ] || die "--dir needs a value"; DIR=$2; shift 2 ;;
    --dir=*) DIR=${1#--dir=}; shift ;;
    --non-interactive) INTERACTIVE=0; shift ;;
    --regenerate-secrets) REGENERATE=1; shift ;;
    --show) SHOW=1; shift ;;
    --set) [ $# -ge 2 ] || die "--set needs KEY=VALUE"; SETS+=("$2"); shift 2 ;;
    --set=*) SETS+=("${1#--set=}"); shift ;;
    -h|--help) usage ;;
    *) die "unknown option: $1 (try --help)" ;;
  esac
done

[ -d "$DIR" ] || die "install directory not found: $DIR"
DIR="$(cd "$DIR" && pwd)"
AE="$DIR/agent.env"
HE="$DIR/agenthub.env"
ME="$DIR/agentmem.env"
EF="$DIR/.env"
RECLAIM_TOKEN_FILE="$DIR/secrets/agent-cloud-admin-key"
TLS_DIR="$DIR/secrets/agent-cloud-tls"

for f in "$AE" "$HE" "$ME"; do
  [ -f "$f" ] || die "missing $f (run install.sh first)"
done
[ -f "$EF" ] || : > "$EF"

# ---------------------------------------------------------------- helpers ---

env_get() {
  local file=$1 key=$2 line val
  line=$(grep -m1 -E "^[[:space:]]*${key}=" "$file" 2>/dev/null || true)
  if [ -z "$line" ]; then
    line=$(grep -m1 -E "^[[:space:]]*#[[:space:]]*${key}=" "$file" 2>/dev/null || true)
    [ -n "$line" ] || { printf ''; return 0; }
  fi
  val=${line#*=}
  case "$val" in
    \"*\") val=${val#\"}; val=${val%\"} ;;
    \'*\') val=${val#\'}; val=${val%\'} ;;
  esac
  printf '%s' "$val"
}

env_set() {
  local file=$1 key=$2 value=$3
  KEY="$key" VALUE="$value" awk '
    BEGIN { k = ENVIRON["KEY"]; v = ENVIRON["VALUE"]; done = 0 }
    {
      if (!done && $0 ~ "^[[:space:]]*" k "=") { print k "=" v; done = 1; next }
      if (!done && $0 ~ "^[[:space:]]*#[[:space:]]*" k "=") { print k "=" v; done = 1; next }
      print
    }
    END { if (!done) print k "=" v }
  ' "$file" > "$file.tmp.$$"
  mv "$file.tmp.$$" "$file"
}

is_placeholder() {
  local v=$1
  [ -z "$v" ] && return 0
  case "$v" in
    your-api-key|your-credential-master-key|change-me-please|postgres|agenthub) return 0 ;;
    *"<"*">"*) return 0 ;;
  esac
  return 1
}

gen_alnum() {
  local n=$1
  set +o pipefail
  LC_ALL=C tr -dc 'A-Za-z0-9' < /dev/urandom | head -c "$n"
  set -o pipefail
}

gen_hex() {
  local n=$1
  od -An -N "$n" -tx1 /dev/urandom | tr -d ' \n'
}

ask_plain() {
  local file=$1 key=$2 label=$3 def=${4-} cur v
  cur=$(env_get "$file" "$key")
  [ -n "$cur" ] && def=$cur
  if [ "$SHOW" -eq 1 ]; then
    say "  $key=$(mask "$cur")"
    return 0
  fi
  if [ "$INTERACTIVE" -eq 1 ]; then
    read -r -p "  $label [$def]: " v || true
    v=${v:-$def}
    env_set "$file" "$key" "$v"
  elif [ -z "$cur" ] && [ -n "$def" ]; then
    env_set "$file" "$key" "$def"
  fi
}

ask_bool() {
  local file=$1 key=$2 label=$3 def=${4:-false} cur v
  cur=$(env_get "$file" "$key")
  [ -n "$cur" ] && def=$cur
  if [ "$SHOW" -eq 1 ]; then
    say "  $key=$def"
    return 0
  fi
  if [ "$INTERACTIVE" -eq 1 ]; then
    read -r -p "  $label (true/false) [$def]: " v || true
    v=${v:-$def}
  else
    v=$def
  fi
  case "$v" in
    true|false) env_set "$file" "$key" "$v" ;;
    *) die "$key must be true or false (got '$v')" ;;
  esac
}

# Prompt when the current value is a placeholder; never invent a secret that
# only the operator can obtain (gateway API keys).
ensure_required() {
  local file=$1 key=$2 label=$3 cur v
  cur=$(env_get "$file" "$key")
  if ! is_placeholder "$cur"; then
    say "  $label: keeping existing value"
    return 0
  fi
  if [ "$SHOW" -eq 1 ]; then
    say "  $key=(unset)"
    return 0
  fi
  if [ "$INTERACTIVE" -eq 1 ]; then
    while :; do
      read -r -s -p "  $label (required, input hidden): " v || true
      echo
      [ -n "$v" ] || { warn "a value is required"; continue; }
      env_set "$file" "$key" "$v"
      say "  $label: set"
      return 0
    done
  fi
  warn "$key is still a placeholder; pass --set $key=... before starting"
}

# Generate a secret unless a non-placeholder value already exists (or
# --regenerate-secrets was given).
ensure_generated() {
  local file=$1 key=$2 label=$3 kind=$4 cur v
  cur=$(env_get "$file" "$key")
  if [ "$REGENERATE" -eq 0 ] && ! is_placeholder "$cur"; then
    say "  $label: keeping existing value"
    return 0
  fi
  if [ "$SHOW" -eq 1 ]; then
    say "  $key=$(mask "$cur")"
    return 0
  fi
  v=""
  if [ "$INTERACTIVE" -eq 1 ]; then
    read -r -s -p "  $label (Enter to generate): " v || true
    echo
  fi
  if [ -z "$v" ]; then
    case "$kind" in
      alnum20) v=$(gen_alnum 20) ;;
      alnum24) v=$(gen_alnum 24) ;;
      hex16) v=$(gen_hex 16) ;;
      hex32) v=$(gen_hex 32) ;;
      *) die "unknown generator: $kind" ;;
    esac
  fi
  env_set "$file" "$key" "$v"
  GENERATED+=("$label=$v")
  say "  $label: generated"
}

mask() {
  local v=$1
  if [ -z "$v" ]; then printf '(empty)'; else printf '******** (%d chars)' "${#v}"; fi
}

show_plain() {
  say "  $2=$(env_get "$1" "$2")"
}

set_key() {
  local pair=$1 key val file
  key=${pair%%=*}
  val=${pair#*=}
  [ "$key" != "$pair" ] || die "--set expects KEY=VALUE (got '$pair')"
  case "$key" in
    AGENTICOPS_PULL_POLICY|DOCKER_GID|A2A_PUBLIC_URL|A2A_EXTRA_HOSTS|AGENTHUB_PUBLIC_BASE_URL|AGENTHUB_COOKIE_SECURE|AGENTMEM_ALLOWED_ORIGINS)
      file=$EF ;;
    GATEWAY_BASE_URL|GATEWAY_API_KEY|GATEWAY_MODEL|AGENT_CLOUD_API_KEY|AGENT_CREDENTIAL_MASTER_KEY|DATABASE_URL|ARIA_WEB_SEARCH_URL|DSH_SANDBOX_IMAGE|DSH_RECLAIM_HEARTBEAT_SEC|DSH_RECLAIM_STALE_SEC|DSH_RECLAIM_GRACE_SEC|DSH_PLUGINS|DSH_PLUGIN_SEED|DSH_PLUGIN_PNPM_COMMAND)
      file=$AE ;;
    AGENT_POSTGRES_PASSWORD) file=$AE; key=POSTGRES_PASSWORD ;;
    AGENTHUB_BOOTSTRAP_ADMIN_EMAIL|AGENTHUB_BOOTSTRAP_ADMIN_PASSWORD|AGENTHUB_ENCRYPTION_KEY|AGENTHUB_PUSH_SECRET|AGENTHUB_DSH_RECLAIM_INTERVAL_SEC|AGENTHUB_DSH_RECLAIM_TARGETS|AGENTHUB_DSH_RECLAIM_TOKEN_FILE|AGENTHUB_DSH_RECLAIM_TIMEOUT_SEC|AGENTMEM_MCP_TOKEN|AGENTHUB_SKILL_NAMESPACE|AGENTHUB_SKILL_AGENT|AGENTHUB_SKILL_ROOT)
      file=$HE ;;
    AGENTMEM_POSTGRES_PASSWORD) file=$ME; key=POSTGRES_PASSWORD ;;
    AGENTMEM_PG_DSN|AGENTMEM_AUTH_TOKENS) file=$ME ;;
    POSTGRES_PASSWORD) die "POSTGRES_PASSWORD is ambiguous; use AGENT_POSTGRES_PASSWORD or AGENTMEM_POSTGRES_PASSWORD" ;;
    *) die "unknown --set key: $key (try --help)" ;;
  esac
  env_set "$file" "$key" "$val"
  case "$key" in
    DATABASE_URL) DATABASE_URL_SET=1 ;;
    AGENTMEM_PG_DSN) AGENTMEM_PG_DSN_SET=1 ;;
    AGENTICOPS_PULL_POLICY) AGENTICOPS_PULL_POLICY_SET=1 ;;
  esac
}

sync_dsn() {
  local file=$1 key=$2 query=${3-} user pw db
  user=$(env_get "$file" POSTGRES_USER)
  pw=$(env_get "$file" POSTGRES_PASSWORD)
  db=$(env_get "$file" POSTGRES_DB)
  [ -n "$user" ] || user=postgres
  [ -n "$db" ] || db=postgres
  env_set "$file" "$key" "postgres://${user}:${pw}@postgres:5432/${db}${query}"
}

# The reclaim scheduler authenticates with the same admin key the agent-cloud
# API uses. Keep it in a dedicated file that Compose bind-mounts read-only and
# mode 0644 so the unprivileged agenthub UID can read it; the 0700 directory
# keeps other host users out.
write_reclaim_token() {
  local key tmp
  key=$(env_get "$AE" AGENT_CLOUD_API_KEY)
  [ -n "$key" ] || die "AGENT_CLOUD_API_KEY is empty; cannot write $RECLAIM_TOKEN_FILE"
  case "$key" in
    *$'\n'*|*$'\r'*) die "AGENT_CLOUD_API_KEY must contain no newlines" ;;
  esac
  install -d -m 0700 "$DIR/secrets"
  tmp="$RECLAIM_TOKEN_FILE.tmp.$$"
  (umask 022; printf '%s\n' "$key" > "$tmp")
  chmod 0644 "$tmp"
  mv "$tmp" "$RECLAIM_TOKEN_FILE"
  say "  agenthub reclaim token: written to $RECLAIM_TOKEN_FILE"
}

# Latest agenthub requires TLS for non-loopback reclaim/runtime-version targets,
# while agent-cloud only listens on plain HTTP. Generate an internal CA and a
# server certificate for the local TLS terminator once; agenthub trusts the CA
# through SSL_CERT_FILE (public roots plus this CA).
write_agent_cloud_tls() {
  local ca="$TLS_DIR/ca.crt" key="$TLS_DIR/ca.key" crt="$TLS_DIR/server.crt" srvkey="$TLS_DIR/server.key"
  local bundle="$TLS_DIR/ca-bundle.crt" conf="$TLS_DIR/nginx.conf" tmp
  [ "$SHOW" -eq 1 ] && return 0
  if [ "$REGENERATE" -eq 0 ] && [ -f "$ca" ] && [ -f "$key" ] && [ -f "$crt" ] && [ -f "$srvkey" ] && [ -f "$bundle" ] && [ -f "$conf" ]; then
    return 0
  fi
  command -v openssl >/dev/null || die "openssl is required to generate the agent-cloud TLS certificates"
  install -d -m 0700 "$TLS_DIR"
  openssl req -x509 -newkey rsa:2048 -nodes -sha256 -days 3650 \
    -keyout "$key" -out "$ca" -subj "/CN=AgenticOps internal CA" \
    -addext "basicConstraints=critical,CA:TRUE" \
    -addext "keyUsage=critical,keyCertSign,cRLSign" 2>/dev/null
  openssl req -newkey rsa:2048 -nodes -sha256 \
    -keyout "$srvkey" -out "$TLS_DIR/server.csr" -subj "/CN=agent-cloud-tls" 2>/dev/null
  openssl x509 -req -in "$TLS_DIR/server.csr" -CA "$ca" -CAkey "$key" -CAcreateserial \
    -out "$crt" -days 3650 -sha256 \
    -extfile <(printf 'subjectAltName=DNS:agent-cloud-tls,DNS:agent-cloud,DNS:localhost,IP:127.0.0.1\nbasicConstraints=CA:FALSE\nkeyUsage=digitalSignature,keyEncipherment\nextendedKeyUsage=serverAuth\n') 2>/dev/null
  rm -f "$TLS_DIR/server.csr" "$TLS_DIR/ca.srl"
  tmp="$bundle.tmp.$$"
  if [ -f /etc/ssl/certs/ca-certificates.crt ]; then
    cp /etc/ssl/certs/ca-certificates.crt "$tmp"
  else
    docker run --rm --entrypoint cat ariacompute/agenthub:latest /etc/ssl/certs/ca-certificates.crt > "$tmp"
  fi
  cat "$ca" >> "$tmp"
  chmod 0644 "$tmp"
  mv "$tmp" "$bundle"
  cat > "$conf" <<'EOF'
events {}
http {
    server {
        listen 8443 ssl;
        ssl_certificate /etc/nginx/server.crt;
        ssl_certificate_key /etc/nginx/server.key;
        location / {
            proxy_pass http://agent-cloud:3000;
            proxy_set_header Host $host;
            proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
            proxy_set_header X-Forwarded-Proto https;
            proxy_read_timeout 60s;
        }
    }
}
EOF
  chmod 0644 "$ca" "$bundle" "$conf"
  chmod 0600 "$key" "$srvkey"
  say "  agent-cloud TLS: generated internal CA + cert in $TLS_DIR"
}

ensure_env_default() {
  local file=$1 key=$2 value=$3
  if ! grep -q -E "^[[:space:]]*${key}=" "$file" || [ -z "$(env_get "$file" "$key")" ]; then
    env_set "$file" "$key" "$value"
  fi
}

# One agentmem bearer token entry: digest only, subject console, all scopes.
auth_token_json() {
  printf '{"token_sha256":"%s","subject":"console","scopes":["knowledge:read","knowledge:write","migrate:run","audit:read","compute:run","graph:write"]}' "$1"
}

# Append a digest entry to the existing AGENTMEM_AUTH_TOKENS JSON array.
append_agentmem_auth_token() {
  local digest=$1 tokens inner entry
  tokens=$(env_get "$ME" AGENTMEM_AUTH_TOKENS)
  tokens=${tokens%"${tokens##*[![:space:]]}"}
  case "$tokens" in
    *"]") ;;
    *) die "AGENTMEM_AUTH_TOKENS must be a JSON array" ;;
  esac
  tokens=${tokens%]}
  inner=${tokens#\[}
  entry=$(auth_token_json "$digest")
  if [ -z "$(printf '%s' "$inner" | tr -d '[:space:]')" ]; then
    tokens="[${entry}]"
  else
    tokens="${tokens},${entry}]"
  fi
  env_set "$ME" AGENTMEM_AUTH_TOKENS "'${tokens}'"
}

# ---------------------------------------------------------------- runtime ---

DOCKER_GID=$(stat -c '%g' /var/run/docker.sock 2>/dev/null || echo 998)

DATABASE_URL_SET=0
AGENTMEM_PG_DSN_SET=0
AGENTICOPS_PULL_POLICY_SET=0

for pair in "${SETS[@]}"; do
  set_key "$pair"
done

if [ "$SHOW" -eq 1 ]; then
  say "Compose interpolation ($EF):"
  show_plain "$EF" AGENTICOPS_PULL_POLICY
  show_plain "$EF" DOCKER_GID
  show_plain "$EF" A2A_PUBLIC_URL
  show_plain "$EF" AGENTHUB_PUBLIC_BASE_URL
  show_plain "$EF" AGENTHUB_COOKIE_SECURE
  show_plain "$EF" AGENTMEM_ALLOWED_ORIGINS
  say "agent.env ($AE):"
  for k in GATEWAY_BASE_URL GATEWAY_MODEL AGENT_CLOUD_API_KEY AGENT_CREDENTIAL_MASTER_KEY POSTGRES_PASSWORD; do
    say "  $k=$(mask "$(env_get "$AE" "$k")")"
  done
  say "agenthub.env ($HE):"
  for k in AGENTHUB_BOOTSTRAP_ADMIN_EMAIL AGENTHUB_BOOTSTRAP_ADMIN_PASSWORD AGENTHUB_ENCRYPTION_KEY AGENTHUB_PUSH_SECRET AGENTMEM_MCP_TOKEN; do
    say "  $k=$(mask "$(env_get "$HE" "$k")")"
  done
  for k in AGENTHUB_DSH_RECLAIM_INTERVAL_SEC AGENTHUB_DSH_RECLAIM_TARGETS AGENTHUB_DSH_RECLAIM_TOKEN_FILE AGENTHUB_DSH_RECLAIM_TIMEOUT_SEC; do
    show_plain "$HE" "$k"
  done
  if [ -s "$RECLAIM_TOKEN_FILE" ]; then
    say "  reclaim token file: present ($RECLAIM_TOKEN_FILE)"
  else
    say "  reclaim token file: missing ($RECLAIM_TOKEN_FILE)"
  fi
  say "agentmem.env ($ME):"
  for k in POSTGRES_PASSWORD AGENTMEM_PG_DSN AGENTMEM_AUTH_TOKENS; do
    say "  $k=$(mask "$(env_get "$ME" "$k")")"
  done
  exit 0
fi

# Compose interpolation values. The pull policy is always never for this bundle.
if [ "$AGENTICOPS_PULL_POLICY_SET" -eq 0 ]; then
  env_set "$EF" AGENTICOPS_PULL_POLICY never
fi
env_set "$EF" DOCKER_GID "$DOCKER_GID"
env_set "$AE" DOCKER_GID "$DOCKER_GID"

DEFAULT_HOST=$(hostname -I 2>/dev/null | awk '{print $1}' || true)
[ -n "$DEFAULT_HOST" ] || DEFAULT_HOST=localhost

say ""
say "== Compose interpolation values (${EF}) =="
ask_plain "$EF" A2A_PUBLIC_URL "A2A public URL (callers reach agent-cloud)" "http://${DEFAULT_HOST}:3000"
ask_plain "$EF" AGENTHUB_PUBLIC_BASE_URL "Console public base URL (blank = request host)" ""
ask_bool "$EF" AGENTHUB_COOKIE_SECURE "Secure session cookie (true only behind HTTPS)" false
ask_plain "$EF" AGENTMEM_ALLOWED_ORIGINS "agentmem allowed origins (comma separated, blank = none)" ""

say ""
say "== agent.env =="
ask_plain "$AE" GATEWAY_BASE_URL "Model gateway base URL (use the intranet gateway)" "https://gateway.ariacompute.com"
ensure_required "$AE" GATEWAY_API_KEY "Gateway API key"
ask_plain "$AE" GATEWAY_MODEL "Gateway model" "ariacompute/ariamodel"
ensure_generated "$AE" AGENT_CLOUD_API_KEY "Agent Cloud API key" hex32
ensure_generated "$AE" AGENT_CREDENTIAL_MASTER_KEY "Credential master key" hex32
ensure_generated "$AE" POSTGRES_PASSWORD "agent Postgres password" alnum24
ask_plain "$AE" ARIA_WEB_SEARCH_URL "Web search URL (blank disables search)" ""
[ -n "$(env_get "$AE" DSH_SANDBOX_IMAGE)" ] || env_set "$AE" DSH_SANDBOX_IMAGE ariacompute/agent-dsh-sandbox:latest
ensure_env_default "$AE" DSH_RECLAIM_HEARTBEAT_SEC 15
ensure_env_default "$AE" DSH_RECLAIM_STALE_SEC 90
ensure_env_default "$AE" DSH_RECLAIM_GRACE_SEC 60

if [ "$DATABASE_URL_SET" -eq 0 ]; then
  sync_dsn "$AE" DATABASE_URL ""
fi

say ""
say "== agenthub.env =="
ask_plain "$HE" AGENTHUB_BOOTSTRAP_ADMIN_EMAIL "Bootstrap admin email" "admin@example.com"
ensure_generated "$HE" AGENTHUB_BOOTSTRAP_ADMIN_PASSWORD "Bootstrap admin password" alnum20
ensure_generated "$HE" AGENTHUB_ENCRYPTION_KEY "agenthub encryption key (>=32 bytes)" hex32
ensure_generated "$HE" AGENTHUB_PUSH_SECRET "agenthub push secret (>=16 bytes)" hex16
ensure_env_default "$HE" AGENTHUB_DSH_RECLAIM_INTERVAL_SEC 60
ensure_env_default "$HE" AGENTHUB_DSH_RECLAIM_TARGETS https://agent-cloud-tls:8443
ensure_env_default "$HE" AGENTHUB_DSH_RECLAIM_TOKEN_FILE /run/secrets/agent-cloud-admin-key
ensure_env_default "$HE" AGENTHUB_DSH_RECLAIM_TIMEOUT_SEC 30

say ""
say "== agentmem.env =="
ensure_generated "$ME" POSTGRES_PASSWORD "agentmem Postgres password" alnum24

if [ "$AGENTMEM_PG_DSN_SET" -eq 0 ]; then
  sync_dsn "$ME" AGENTMEM_PG_DSN "?sslmode=prefer"
fi

AUTH_TOKENS=$(env_get "$ME" AGENTMEM_AUTH_TOKENS)
MCP_TOKEN=$(env_get "$HE" AGENTMEM_MCP_TOKEN)
if [ "$REGENERATE" -eq 1 ] || is_placeholder "$AUTH_TOKENS"; then
  CONSOLE_TOKEN=$(gen_hex 16)
  CONSOLE_DIGEST=$(printf '%s' "$CONSOLE_TOKEN" | sha256sum | cut -d' ' -f1)
  if [ "$REGENERATE" -eq 1 ] || [ -z "$MCP_TOKEN" ] || is_placeholder "$MCP_TOKEN"; then
    MCP_TOKEN=$(gen_hex 16)
    env_set "$HE" AGENTMEM_MCP_TOKEN "$MCP_TOKEN"
    GENERATED+=("agentmem MCP token=${MCP_TOKEN}")
  fi
  MCP_DIGEST=$(printf '%s' "$MCP_TOKEN" | sha256sum | cut -d' ' -f1)
  TOKENS="[$(auth_token_json "$CONSOLE_DIGEST"),$(auth_token_json "$MCP_DIGEST")]"
  env_set "$ME" AGENTMEM_AUTH_TOKENS "'${TOKENS}'"
  GENERATED+=("agentmem API token=${CONSOLE_TOKEN}")
  say "  agentmem API tokens: generated (console + MCP sha256 digests stored)"
else
  if [ -z "$MCP_TOKEN" ] || is_placeholder "$MCP_TOKEN"; then
    MCP_TOKEN=$(gen_hex 16)
    env_set "$HE" AGENTMEM_MCP_TOKEN "$MCP_TOKEN"
    GENERATED+=("agentmem MCP token=${MCP_TOKEN}")
    MCP_DIGEST=$(printf '%s' "$MCP_TOKEN" | sha256sum | cut -d' ' -f1)
    append_agentmem_auth_token "$MCP_DIGEST"
    say "  agentmem MCP token: generated (second sha256 digest stored)"
  else
    MCP_DIGEST=$(printf '%s' "$MCP_TOKEN" | sha256sum | cut -d' ' -f1)
    case "$AUTH_TOKENS" in
      *"$MCP_DIGEST"*) ;;
      *)
        append_agentmem_auth_token "$MCP_DIGEST"
        say "  agentmem MCP token: added its sha256 digest to AGENTMEM_AUTH_TOKENS"
        ;;
    esac
  fi
fi

chmod 0600 "$AE" "$HE" "$ME" "$EF"
write_reclaim_token
write_agent_cloud_tls

if [ "${#GENERATED[@]}" -gt 0 ]; then
  say ""
  say "Generated credentials (shown once; store them now):"
  for item in "${GENERATED[@]}"; do
    say "  $item"
  done
  say "Re-run with --show to review non-secret values, or --regenerate-secrets to rotate."
fi
