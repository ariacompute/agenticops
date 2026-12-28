#!/usr/bin/env bash
# build-bundle.sh — build a self-contained offline installation bundle for AgenticOps.
#
# Run on an internet-connected host that has Docker Engine with Compose v2. The
# bundle contains every image the stack needs at runtime, the static docker CLI
# used by agenthub sandboxes, the compose file, the three env files from this
# working tree, optional external dsh plugins / a golden profiles/sdk seed,
# optional agentskill skills, and install.sh / configure.sh.
#
# Usage:
#   ./build-bundle.sh [options]
#
# Options:
#   --arch amd64|arm64          target architecture (default: amd64)
#   --version <label>           bundle version label (default: git describe)
#   --docker-cli-version <v>    static docker CLI version (default: 29.10.1)
#   --out <dir>                 output directory (default: offline/dist)
#   --dsh-plugins-dir <dir>     local dsh plugin bundles (default: auto-discover ../agent/vendor/dsh-plugins)
#   --dsh-plugin-seed <dir>     prebuilt golden seed dir (default: auto-discover ../agent/dist/dsh-plugin-seed)
#   --dsh-plugin-specs <specs>  comma-separated extra dsh plugin specs for seed preparation
#   --dsh-plugin-pnpm <path>    absolute offline pnpm path for seed preparation
#   --agentskill-dir <dir>      agentskill repo root (default: auto-discover ../agentskill)
#   --use-local-images          do not pull; require the images to exist locally
#   --skip-cli                  do not download the static docker CLI
#   --skip-dsh-plugins          do not bundle dsh plugins or prepare a seed
#   --skip-agentskill           do not bundle agentskill skills
#   --keep-staging              keep the staging directory for inspection
#   -h, --help                  this text
#
# The bundle name is agenticops-offline-<version>-linux-<arch>.tar.gz.

set -Eeuo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
AGENTICOPS_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
WORKSPACE_ROOT="$(cd "$AGENTICOPS_DIR/../.." && pwd)"
COMPOSE_FILE="$AGENTICOPS_DIR/docker-compose.yml"
DEFAULT_PLUGINS_DIR="$WORKSPACE_ROOT/agent/vendor/dsh-plugins"
DEFAULT_SEED_DIR="$WORKSPACE_ROOT/agent/dist/dsh-plugin-seed"
DEFAULT_AGENTSKILL_DIR="$WORKSPACE_ROOT/agentskill"

ARCH=amd64
VERSION=""
CLI_VERSION=29.10.1
OUT="$SCRIPT_DIR/dist"
USE_LOCAL=0
SKIP_CLI=0
SKIP_DSH_PLUGINS=0
SKIP_AGENTSKILL=0
KEEP_STAGING=0
DSH_PLUGINS_DIR=""
DSH_PLUGIN_SEED=""
DSH_PLUGIN_SPECS=""
DSH_PLUGIN_PNPM=""
AGENTSKILL_DIR=""

say() { printf '%s\n' "$*"; }
warn() { printf 'build-bundle.sh: warning: %s\n' "$*" >&2; }
die() { printf 'build-bundle.sh: error: %s\n' "$*" >&2; exit 1; }

usage() {
  sed -n '2,30p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'
  exit 0
}

while [ $# -gt 0 ]; do
  case "$1" in
    --arch) [ $# -ge 2 ] || die "--arch needs a value"; ARCH=$2; shift 2 ;;
    --arch=*) ARCH=${1#--arch=}; shift ;;
    --version) [ $# -ge 2 ] || die "--version needs a value"; VERSION=$2; shift 2 ;;
    --version=*) VERSION=${1#--version=}; shift ;;
    --docker-cli-version) [ $# -ge 2 ] || die "--docker-cli-version needs a value"; CLI_VERSION=$2; shift 2 ;;
    --docker-cli-version=*) CLI_VERSION=${1#--docker-cli-version=}; shift ;;
    --out) [ $# -ge 2 ] || die "--out needs a value"; OUT=$2; shift 2 ;;
    --out=*) OUT=${1#--out=}; shift ;;
    --dsh-plugins-dir) [ $# -ge 2 ] || die "--dsh-plugins-dir needs a value"; DSH_PLUGINS_DIR=$2; shift 2 ;;
    --dsh-plugins-dir=*) DSH_PLUGINS_DIR=${1#--dsh-plugins-dir=}; shift ;;
    --dsh-plugin-seed) [ $# -ge 2 ] || die "--dsh-plugin-seed needs a value"; DSH_PLUGIN_SEED=$2; shift 2 ;;
    --dsh-plugin-seed=*) DSH_PLUGIN_SEED=${1#--dsh-plugin-seed=}; shift ;;
    --dsh-plugin-specs) [ $# -ge 2 ] || die "--dsh-plugin-specs needs a value"; DSH_PLUGIN_SPECS=$2; shift 2 ;;
    --dsh-plugin-specs=*) DSH_PLUGIN_SPECS=${1#--dsh-plugin-specs=}; shift ;;
    --dsh-plugin-pnpm) [ $# -ge 2 ] || die "--dsh-plugin-pnpm needs a value"; DSH_PLUGIN_PNPM=$2; shift 2 ;;
    --dsh-plugin-pnpm=*) DSH_PLUGIN_PNPM=${1#--dsh-plugin-pnpm=}; shift ;;
    --agentskill-dir) [ $# -ge 2 ] || die "--agentskill-dir needs a value"; AGENTSKILL_DIR=$2; shift 2 ;;
    --agentskill-dir=*) AGENTSKILL_DIR=${1#--agentskill-dir=}; shift ;;
    --use-local-images) USE_LOCAL=1; shift ;;
    --skip-cli) SKIP_CLI=1; shift ;;
    --skip-dsh-plugins) SKIP_DSH_PLUGINS=1; shift ;;
    --skip-agentskill) SKIP_AGENTSKILL=1; shift ;;
    --keep-staging) KEEP_STAGING=1; shift ;;
    -h|--help) usage ;;
    *) die "unknown option: $1 (try --help)" ;;
  esac
done

case "$ARCH" in
  amd64) DOWNLOAD_ARCH=x86_64 ;;
  arm64) DOWNLOAD_ARCH=aarch64 ;;
  *) die "--arch must be amd64 or arm64 (got '$ARCH')" ;;
esac

# ---------------------------------------------------------------- preflight ---

for cmd in docker tar gzip sha256sum awk; do
  command -v "$cmd" >/dev/null 2>&1 || die "required command not found: $cmd"
done
if [ "$SKIP_CLI" -eq 0 ]; then
  command -v curl >/dev/null 2>&1 || command -v wget >/dev/null 2>&1 \
    || die "curl or wget is required to download the static docker CLI"
fi
docker info >/dev/null 2>&1 || die "cannot talk to the Docker daemon"
docker compose version >/dev/null 2>&1 || die "docker compose v2 is required"
[ -f "$COMPOSE_FILE" ] || die "compose file not found: $COMPOSE_FILE"
for f in agent.env agenthub.env agentmem.env; do
  [ -f "$AGENTICOPS_DIR/$f" ] || die "env file not found: $AGENTICOPS_DIR/$f"
done
for f in web/dist/index.html web/nginx.conf.template server-topology/catalog.json; do
  [ -f "$AGENTICOPS_DIR/$f" ] || die "web demo asset not found: $AGENTICOPS_DIR/$f (run 'cd web && npm run build')"
done

if [ -z "$VERSION" ]; then
  VERSION=$(git -C "$AGENTICOPS_DIR" describe --tags --always --dirty 2>/dev/null || date +%Y%m%d)
fi
VERSION=$(printf '%s' "$VERSION" | tr '/ ' '__')
[ -n "$VERSION" ] || VERSION=$(date +%Y%m%d)

BUNDLE_NAME="agenticops-offline-${VERSION}-linux-${ARCH}"
mkdir -p "$OUT"
OUT="$(cd "$OUT" && pwd)"
WORK=$(mktemp -d "$OUT/.staging.XXXXXX")
STAGE="$WORK/$BUNDLE_NAME"
mkdir -p "$STAGE"/config "$STAGE"/images "$STAGE"/tools \
         "$STAGE"/dsh-plugins "$STAGE"/dsh-plugin-seed

cleanup() {
  if [ "$KEEP_STAGING" -eq 1 ]; then
    say "Staging kept at: $STAGE"
  else
    chmod -R u+w "$WORK" 2>/dev/null || true
    rm -rf "$WORK"
  fi
}
trap cleanup EXIT

# ---------------------------------------------------------------- images ------

IMAGES=()
while IFS= read -r ref; do
  [ -n "$ref" ] && IMAGES+=("$ref")
done < <(
  docker compose --project-directory "$AGENTICOPS_DIR" -f "$COMPOSE_FILE" config --images \
    | awk 'NF' | sort -u
)
IMAGES+=("ariacompute/agent-dsh-sandbox:latest" "debian:bookworm-slim")

UNIQUE=()
while IFS= read -r ref; do
  [ -n "$ref" ] && UNIQUE+=("$ref")
done < <(printf '%s\n' "${IMAGES[@]}" | awk 'NF && !seen[$0]++')
IMAGES=("${UNIQUE[@]}")
[ "${#IMAGES[@]}" -gt 0 ] || die "resolved no images from $COMPOSE_FILE"

say "Images to bundle (${#IMAGES[@]}):"
for ref in "${IMAGES[@]}"; do say "  - $ref"; done

if [ "$USE_LOCAL" -eq 1 ]; then
  for ref in "${IMAGES[@]}"; do
    docker image inspect "$ref" >/dev/null 2>&1 || die "--use-local-images: missing local image $ref"
  done
else
  for ref in "${IMAGES[@]}"; do
    say "Pulling $ref (linux/$ARCH)"
    docker pull --platform "linux/$ARCH" "$ref" >/dev/null
  done
fi

for ref in "${IMAGES[@]}"; do
  platform=$(docker image inspect --format '{{.Os}}/{{.Architecture}}' "$ref")
  [ "$platform" = "linux/$ARCH" ] || die "$ref is $platform, expected linux/$ARCH"
done

say "Saving images to images.tar"
docker save -o "$STAGE/images/images.tar" "${IMAGES[@]}"

{
  printf 'ref\timage_id\tsize_bytes\n'
  for ref in "${IMAGES[@]}"; do
    id=$(docker image inspect --format '{{.Id}}' "$ref")
    size=$(docker image inspect --format '{{.Size}}' "$ref")
    printf '%s\t%s\t%s\n' "$ref" "$id" "$size"
  done
} > "$STAGE/images/manifest.tsv"

# ---------------------------------------------------------------- config ------

GIT_AVAILABLE=0
if git -C "$AGENTICOPS_DIR" rev-parse --git-dir >/dev/null 2>&1; then
  GIT_AVAILABLE=1
fi

ENV_HASHES=()
for f in agent.env agenthub.env agentmem.env; do
  install -m 0600 "$AGENTICOPS_DIR/$f" "$STAGE/config/$f"
  ENV_HASHES+=("$f=$(sha256sum "$STAGE/config/$f" | cut -d' ' -f1)")
  if [ "$GIT_AVAILABLE" -eq 1 ] && git -C "$AGENTICOPS_DIR" rev-parse HEAD >/dev/null 2>&1; then
    if ! git -C "$AGENTICOPS_DIR" diff --quiet HEAD -- "$f" 2>/dev/null; then
      warn "$f differs from git HEAD; packaging the working-tree version"
    fi
  fi
done

# ---------------------------------------------------------------- tooling -----

if [ "$SKIP_CLI" -eq 0 ]; then
  CLI_URL="https://download.docker.com/linux/static/stable/${DOWNLOAD_ARCH}/docker-${CLI_VERSION}.tgz"
  CLI_TGZ="$WORK/docker-cli.tgz"
  say "Downloading static docker CLI ${CLI_VERSION} (${DOWNLOAD_ARCH})"
  if command -v curl >/dev/null 2>&1; then
    curl -fsSL --retry 3 --retry-delay 2 --retry-connrefused "$CLI_URL" -o "$CLI_TGZ" \
      || die "failed to download $CLI_URL"
  else
    wget -q --tries=3 --waitretry=2 "$CLI_URL" -O "$CLI_TGZ" || die "failed to download $CLI_URL"
  fi
  tar -xzf "$CLI_TGZ" -C "$WORK" docker/docker || die "unexpected docker CLI archive layout"
  install -m 0755 "$WORK/docker/docker" "$STAGE/tools/docker"
  "$STAGE/tools/docker" --version >/dev/null || die "bundled docker CLI does not run on this host"
else
  warn "--skip-cli: the bundle has no tools/docker; install.sh will skip sandbox CLI seeding"
fi

# --------------------------------------------------------- dsh plugins --------

DSH_PLUGIN_COUNT=0
DSH_PLUGIN_SEED_STATE=none
if [ "$SKIP_DSH_PLUGINS" -eq 0 ]; then
  PLUGINS_SRC=${DSH_PLUGINS_DIR:-$DEFAULT_PLUGINS_DIR}
  if [ -d "$PLUGINS_SRC" ]; then
    PLUGINS_SRC="$(cd "$PLUGINS_SRC" && pwd)"
    for entry in "$PLUGINS_SRC"/* "$PLUGINS_SRC"/.[!.]*; do
      [ -e "$entry" ] || continue
      [ "$(basename "$entry")" = ".gitkeep" ] && continue
      cp -a "$entry" "$STAGE/dsh-plugins/"
      DSH_PLUGIN_COUNT=$((DSH_PLUGIN_COUNT + 1))
    done
  elif [ -n "${DSH_PLUGINS_DIR:-}" ]; then
    die "--dsh-plugins-dir does not exist: $PLUGINS_SRC"
  fi

  SEED_SRC=${DSH_PLUGIN_SEED:-$DEFAULT_SEED_DIR}
  if [ -f "$SEED_SRC/profiles/sdk/package.json" ] && [ -f "$SEED_SRC/profiles/sdk/cordis.patch.yml" ]; then
    mkdir -p "$STAGE/dsh-plugin-seed/profiles"
    cp -a "$SEED_SRC/profiles/sdk" "$STAGE/dsh-plugin-seed/profiles/"
    DSH_PLUGIN_SEED_STATE=prebuilt
    [ -z "$DSH_PLUGIN_SPECS" ] || warn "--dsh-plugin-specs ignored when a golden seed is supplied"
  else
    SPECS=()
    for bundle in "$STAGE/dsh-plugins"/*; do
      [ -e "$bundle" ] || continue
      SPECS+=("file:/opt/dsh-plugins/$(basename "$bundle")")
    done
    if [ -n "$DSH_PLUGIN_SPECS" ]; then
      IFS=',' read -ra EXTRA_SPECS <<< "$DSH_PLUGIN_SPECS"
      for spec in "${EXTRA_SPECS[@]}"; do
        spec=$(printf '%s' "$spec" | tr -d '[:space:]')
        [ -n "$spec" ] && SPECS+=("$spec")
      done
    fi
    ALL_SPECS=$(IFS=,; printf '%s' "${SPECS[*]}")
    NETWORK_ARGS=(--network none)
    for spec in "${SPECS[@]}"; do
      case "$spec" in
        file:/*) ;;
        *) NETWORK_ARGS=() ;;
      esac
    done
    CLOUD_IMAGE=ariacompute/agent-cloud:latest
    docker image inspect "$CLOUD_IMAGE" >/dev/null 2>&1 \
      || die "dsh seed preparation requires local image $CLOUD_IMAGE (pull it first)"
    # Prepare in a scratch dir owned by the current user, then publish only
    # profiles/sdk (never .pnpm-store, staging dirs or plugin-manager logs).
    SEED_PREP="$WORK/seed-prep"
    mkdir -p "$SEED_PREP"
    RUN_ARGS=(--rm --user "$(id -u):$(id -g)"
              -v "$STAGE/dsh-plugins:/opt/dsh-plugins:ro"
              -v "$SEED_PREP:/seed")
    # Mount the workspace helper when available so older agent-cloud images can
    # still prepare a seed without baking offline_bundle.py into the image.
    OFFLINE_BUNDLE_PY="$WORKSPACE_ROOT/agent/scripts/offline_bundle.py"
    if [ -f "$OFFLINE_BUNDLE_PY" ]; then
      RUN_ARGS+=(-v "$OFFLINE_BUNDLE_PY:/usr/local/bin/offline_bundle.py:ro")
    fi
    [ "${#NETWORK_ARGS[@]}" -eq 0 ] || RUN_ARGS+=("${NETWORK_ARGS[@]}")
    if [ -n "$DSH_PLUGIN_PNPM" ]; then
      [ -f "$DSH_PLUGIN_PNPM" ] || die "--dsh-plugin-pnpm not found: $DSH_PLUGIN_PNPM"
      PNPM_ABS="$(cd "$(dirname "$DSH_PLUGIN_PNPM")" && pwd)/$(basename "$DSH_PLUGIN_PNPM")"
      RUN_ARGS+=(-v "$PNPM_ABS:/opt/pnpm/pnpm:ro")
    fi
    [ -z "${DSH_PRIMARY_RUNTIME:-}" ] || RUN_ARGS+=(-e "DSH_PRIMARY_RUNTIME=$DSH_PRIMARY_RUNTIME")
    [ -z "${DSH_CA_CERT:-}" ] || RUN_ARGS+=(-e "DSH_CA_CERT=$DSH_CA_CERT")

    if [ -n "$ALL_SPECS" ]; then
      say "Preparing golden dsh plugin seed: $ALL_SPECS"
      CMD_ARGS=(/usr/local/bin/offline_bundle.py dsh-plugin-seed
                --bin /opt/dsh/bin/dsh --seed-dir /seed --plugins "$ALL_SPECS")
      [ -z "$DSH_PLUGIN_PNPM" ] || CMD_ARGS+=(--pnpm /opt/pnpm/pnpm)
      docker run "${RUN_ARGS[@]}" --entrypoint python3 "$CLOUD_IMAGE" "${CMD_ARGS[@]}" \
        || die "failed to prepare the golden dsh plugin seed (fail-closed)"
    else
      say "Preparing baseline golden dsh profile seed"
      docker run "${RUN_ARGS[@]}" --entrypoint /opt/dsh/bin/dsh \
        -e DSH_HOME=/seed/.baseline "$CLOUD_IMAGE" \
        --profile sdk --dump-default-config >/dev/null \
        || die "failed to prepare the baseline dsh profile seed (fail-closed)"
      [ -d "$SEED_PREP/.baseline/profiles/sdk" ] \
        || die "baseline dsh seed did not produce profiles/sdk"
      mkdir -p "$SEED_PREP/profiles"
      mv "$SEED_PREP/.baseline/profiles/sdk" "$SEED_PREP/profiles/sdk"
    fi
    [ -f "$SEED_PREP/profiles/sdk/package.json" ] &&
    [ -f "$SEED_PREP/profiles/sdk/cordis.patch.yml" ] \
      || die "dsh seed preparation did not produce a complete profiles/sdk"
    mkdir -p "$STAGE/dsh-plugin-seed/profiles"
    cp -R "$SEED_PREP/profiles/sdk" "$STAGE/dsh-plugin-seed/profiles/"
    DSH_PLUGIN_SEED_STATE=prepared
  fi
  [ -f "$STAGE/dsh-plugin-seed/profiles/sdk/package.json" ] &&
  [ -f "$STAGE/dsh-plugin-seed/profiles/sdk/cordis.patch.yml" ] \
    || die "dsh plugin seed is incomplete (missing profiles/sdk/package.json or cordis.patch.yml)"
fi

# ------------------------------------------------------------- agentskill ------

AGENTSKILL_COUNT=0
if [ "$SKIP_AGENTSKILL" -eq 0 ]; then
  AS_SRC=${AGENTSKILL_DIR:-$DEFAULT_AGENTSKILL_DIR}
  if [ -d "$AS_SRC/skills" ] && [ -f "$AS_SRC/registry/skills.json" ]; then
    mkdir -p "$STAGE/agentskill/registry" "$STAGE/agentskill/scripts"
    cp -R "$AS_SRC/skills" "$STAGE/agentskill/skills"
    install -m 0644 "$AS_SRC/registry/skills.json" "$STAGE/agentskill/registry/skills.json"
    if [ -f "$AS_SRC/registry/agenthub-source.json" ]; then
      install -m 0644 "$AS_SRC/registry/agenthub-source.json" "$STAGE/agentskill/registry/agenthub-source.json"
    fi
    if [ -f "$AS_SRC/scripts/agenthub-skill-source.sh" ]; then
      install -m 0755 "$AS_SRC/scripts/agenthub-skill-source.sh" "$STAGE/agentskill/scripts/agenthub-skill-source.sh"
    fi
    install -m 0755 "$SCRIPT_DIR/agentskill-register.sh" "$STAGE/agentskill-register.sh"
    AGENTSKILL_COUNT=$(find "$STAGE/agentskill/skills" -mindepth 1 -maxdepth 1 -type d | wc -l | tr -d ' ')
    say "Bundled $AGENTSKILL_COUNT agentskill skills from $AS_SRC"
  elif [ -n "${AGENTSKILL_DIR:-}" ]; then
    die "--agentskill-dir does not contain skills/ and registry/skills.json: $AS_SRC"
  else
    warn "agentskill repo not found at $AS_SRC; skipping agentskill skills"
  fi
fi

# ---------------------------------------------------------------- metadata ----

GIT_COMMIT=unknown
GIT_DIRTY=unknown
if [ "$GIT_AVAILABLE" -eq 1 ]; then
  GIT_COMMIT=$(git -C "$AGENTICOPS_DIR" rev-parse --short=12 HEAD 2>/dev/null || echo unknown)
  if [ -n "$(git -C "$AGENTICOPS_DIR" status --porcelain -- . 2>/dev/null)" ]; then
    GIT_DIRTY=yes
  else
    GIT_DIRTY=no
  fi
fi

{
  echo "name=$BUNDLE_NAME"
  echo "version=$VERSION"
  echo "arch=$ARCH"
  echo "built_at=$(date -u +%Y-%m-%dT%H:%M:%SZ)"
  echo "git_commit=$GIT_COMMIT"
  echo "git_dirty=$GIT_DIRTY"
  echo "docker_cli_version=$CLI_VERSION"
  echo "image_count=${#IMAGES[@]}"
  echo "dsh_plugin_count=$DSH_PLUGIN_COUNT"
  echo "dsh_plugin_seed=$DSH_PLUGIN_SEED_STATE"
  echo "agentskill_count=$AGENTSKILL_COUNT"
  for h in "${ENV_HASHES[@]}"; do echo "env_sha256_$h"; done
} > "$STAGE/bundle-info.txt"

# ---------------------------------------------------------------- package -----

install -m 0644 "$COMPOSE_FILE" "$STAGE/docker-compose.yml"
mkdir -p "$STAGE/web"
cp -R "$AGENTICOPS_DIR/web/dist" "$STAGE/web/dist"
install -m 0644 "$AGENTICOPS_DIR/web/nginx.conf.template" "$STAGE/web/nginx.conf.template"
cp -R "$AGENTICOPS_DIR/server-topology" "$STAGE/server-topology"
install -m 0755 "$SCRIPT_DIR/install.sh" "$STAGE/install.sh"
install -m 0755 "$SCRIPT_DIR/configure.sh" "$STAGE/configure.sh"
install -m 0644 "$AGENTICOPS_DIR/README.md" "$STAGE/README.md"
if [ -f "$AGENTICOPS_DIR/README_cn.md" ]; then
  install -m 0644 "$AGENTICOPS_DIR/README_cn.md" "$STAGE/README_cn.md"
fi

(
  cd "$STAGE"
  find . -type f ! -name SHA256SUMS -print0 | sort -z | xargs -0 sha256sum > SHA256SUMS
)

ARCHIVE="$OUT/$BUNDLE_NAME.tar.gz"
say "Creating $ARCHIVE"
tar -C "$WORK" -czf "$ARCHIVE" "$BUNDLE_NAME"
(
  cd "$OUT"
  sha256sum "$BUNDLE_NAME.tar.gz" > "$BUNDLE_NAME.tar.gz.sha256"
)

say ""
say "Bundle:   $ARCHIVE"
say "Size:     $(du -h "$ARCHIVE" | cut -f1)"
say "Checksum: $(cut -d' ' -f1 "$ARCHIVE.sha256")  ($ARCHIVE.sha256)"
say "Transfer both files to the intranet host, then run ./install.sh as root."
