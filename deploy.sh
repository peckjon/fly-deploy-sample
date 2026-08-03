#!/usr/bin/env bash
# Deploy the sample app to Fly.io.
#
# What it does:
#   1. Preflight (flyctl present, logged in, app exists or offer to create).
#   2. (Optional) Sync .env values up to Fly secrets.
#   3. fly deploy.
#
# Usage:
#   ./deploy.sh                       # just deploy
#   ./deploy.sh --sync-secrets        # push whitelisted .env keys -> Fly

set -euo pipefail
cd "$(dirname "$0")"

SYNC_SECRETS=0
for arg in "$@"; do
  case "$arg" in
    --sync-secrets) SYNC_SECRETS=1 ;;
    -h|--help) sed -n '2,12p' "$0"; exit 0 ;;
    *) echo "unknown arg: $arg"; exit 2 ;;
  esac
done

# Keys we are willing to push from .env to Fly secrets. Anything else in .env
# is ignored so we never leak unrelated env vars. This sample has none by
# default — add your own keys here as the app grows.
PUSH_KEYS=(
)

# --- preflight -------------------------------------------------------------
if ! command -v flyctl >/dev/null 2>&1; then
  echo "ERROR: flyctl not found. Install: https://fly.io/docs/hands-on/install-flyctl/"
  exit 1
fi

if ! flyctl auth whoami >/dev/null 2>&1; then
  echo "==> not logged in to Fly; running 'flyctl auth login'"
  flyctl auth login
fi

if [[ ! -f fly.toml ]]; then
  echo "ERROR: fly.toml not present. Run 'flyctl launch --no-deploy --copy-config' first."
  exit 1
fi

APP_NAME="$(awk -F'"' '/^app *=/{print $2; exit}' fly.toml)"
if [[ -z "$APP_NAME" ]]; then
  echo "ERROR: could not read app name from fly.toml"
  exit 1
fi
echo "==> target app: $APP_NAME"

if ! flyctl apps list 2>/dev/null | awk '{print $1}' | grep -qx "$APP_NAME"; then
  echo "App '$APP_NAME' does not exist on Fly."
  read -r -p "Create it now? [y/N] " ans
  case "$ans" in
    y|Y) flyctl apps create "$APP_NAME" ;;
    *)   echo "Aborted."; exit 1 ;;
  esac
fi

# The SQLite DB lives on a mounted volume (see [mounts] in fly.toml). The
# deploy will fail to start if that volume doesn't exist yet, so check first.
VOLUME_NAME="$(awk -F'"' '/^ *source *=/{print $2; exit}' fly.toml)"
if [[ -n "$VOLUME_NAME" ]]; then
  if ! flyctl volumes list --app "$APP_NAME" 2>/dev/null \
        | awk 'NR>1{print $3}' | grep -qx "$VOLUME_NAME"; then
    REGION="$(awk -F'"' '/^primary_region *=/{print $2; exit}' fly.toml)"
    echo "Volume '$VOLUME_NAME' (required by fly.toml's [mounts]) does not exist."
    read -r -p "Create it now (1GB${REGION:+ in $REGION})? [y/N] " ans
    case "$ans" in
      y|Y) flyctl volumes create "$VOLUME_NAME" --app "$APP_NAME" --size 1 \
             ${REGION:+--region "$REGION"} ;;
      *)   echo "Aborted."; exit 1 ;;
    esac
  fi
fi

# --- optional secret sync --------------------------------------------------
if [[ $SYNC_SECRETS -eq 1 ]]; then
  if [[ ! -f .env ]]; then
    echo "ERROR: .env not found; nothing to sync."
    exit 1
  fi
  args=()
  for k in "${PUSH_KEYS[@]}"; do
    v="$(grep -E "^${k}=" .env | head -n1 | cut -d'=' -f2- || true)"
    if [[ -n "$v" ]]; then
      v="${v%\"}"; v="${v#\"}"; v="${v%\'}"; v="${v#\'}"
      args+=("${k}=${v}")
      echo "    - $k"
    fi
  done
  if [[ ${#args[@]} -gt 0 ]]; then
    read -r -p "Push the above keys to Fly secrets? [y/N] " ans
    case "$ans" in
      y|Y) flyctl secrets set --app "$APP_NAME" "${args[@]}" ;;
      *)   echo "Skipped secret sync." ;;
    esac
  else
    echo "==> no whitelisted keys found in .env; nothing to sync."
  fi
fi

# --- deploy ----------------------------------------------------------------
echo "==> deploying"
flyctl deploy --app "$APP_NAME"

echo
echo "==> done. open: https://${APP_NAME}.fly.dev/"
