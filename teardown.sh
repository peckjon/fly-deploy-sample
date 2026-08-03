#!/usr/bin/env bash
# Completely remove the sample app from Fly.io — machines AND the data volume.
#
# WARNING: this is destructive and irreversible. Destroying the volume erases
# the SQLite database for good. Snapshot first if you want a backup.
#
# Usage:
#   ./teardown.sh            # warn, confirm, then destroy app + volumes
#   ./teardown.sh --yes      # skip the interactive confirmation

set -euo pipefail
cd "$(dirname "$0")"

ASSUME_YES=0
for arg in "$@"; do
  case "$arg" in
    --yes|-y) ASSUME_YES=1 ;;
    -h|--help) sed -n '2,9p' "$0"; exit 0 ;;
    *) echo "unknown arg: $arg"; exit 2 ;;
  esac
done

# --- preflight -------------------------------------------------------------
if ! command -v flyctl >/dev/null 2>&1; then
  echo "ERROR: flyctl not found. Install: https://fly.io/docs/hands-on/install-flyctl/"
  exit 1
fi

if ! flyctl auth whoami >/dev/null 2>&1; then
  echo "ERROR: not logged in to Fly. Run 'flyctl auth login' first."
  exit 1
fi

if [[ ! -f fly.toml ]]; then
  echo "ERROR: fly.toml not present; nothing to tear down."
  exit 1
fi

APP_NAME="$(awk -F'"' '/^app *=/{print $2; exit}' fly.toml)"
if [[ -z "$APP_NAME" ]]; then
  echo "ERROR: could not read app name from fly.toml"
  exit 1
fi

if ! flyctl apps list 2>/dev/null | awk '{print $1}' | grep -qx "$APP_NAME"; then
  echo "==> app '$APP_NAME' does not exist on Fly; nothing to do."
  exit 0
fi

# --- warn ------------------------------------------------------------------
echo "############################################################"
echo "#  DESTRUCTIVE ACTION — this cannot be undone.             #"
echo "############################################################"
echo
echo "About to permanently destroy Fly app: $APP_NAME"
echo "This removes ALL of its machines and the following volumes"
echo "(and every byte of data on them):"
echo
flyctl volumes list --app "$APP_NAME" 2>/dev/null || echo "  (could not list volumes)"
echo
echo "The SQLite guestbook database will be GONE. Snapshot first if you"
echo "want a backup: flyctl volumes snapshots create <volume-id>"
echo

# --- confirm ---------------------------------------------------------------
if [[ $ASSUME_YES -ne 1 ]]; then
  read -r -p "Type the app name ('$APP_NAME') to confirm: " typed
  if [[ "$typed" != "$APP_NAME" ]]; then
    echo "Names do not match. Aborted."
    exit 1
  fi
fi

# --- destroy ---------------------------------------------------------------
echo "==> destroying app '$APP_NAME' (machines + volumes)"
flyctl apps destroy "$APP_NAME" --yes

# Belt and suspenders: destroy any volumes that somehow outlived the app.
echo "==> checking for orphaned volumes"
leftover="$(flyctl volumes list --app "$APP_NAME" 2>/dev/null | awk 'NR>1{print $1}' || true)"
if [[ -n "$leftover" ]]; then
  while read -r vol; do
    [[ -z "$vol" ]] && continue
    echo "    - destroying volume $vol"
    flyctl volumes destroy "$vol" --yes || true
  done <<< "$leftover"
else
  echo "    none found."
fi

echo
echo "==> done. '$APP_NAME' and its volumes have been removed."
