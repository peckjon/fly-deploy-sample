#!/usr/bin/env bash
# Run the sample app locally.
#
# Idempotent: installs deps if missing, and starts the server with --watch
# for auto-reload. Creates a local SQLite file (./data/app.db) on first run.
#
# Usage:
#   ./runlocal.sh            # default: http://localhost:8000
#   PORT=8080 ./runlocal.sh

set -euo pipefail

cd "$(dirname "$0")"

export PORT="${PORT:-8000}"
export HOST="${HOST:-127.0.0.1}"

# --- pick Node -------------------------------------------------------------
if ! command -v node >/dev/null 2>&1; then
  echo "ERROR: Node.js not found. Install Node 20+ and re-run."
  exit 1
fi
echo "==> using node ($(node --version))"

# --- deps ------------------------------------------------------------------
if [[ ! -d node_modules ]]; then
  echo "==> installing dependencies"
  npm install
fi

# --- optional .env ---------------------------------------------------------
# This app needs no secrets to run, but if you add any, drop them in .env.
if [[ -f .env ]]; then
  echo "==> loading .env"
  set -a
  # shellcheck disable=SC1091
  source .env
  set +a
fi

# --- run -------------------------------------------------------------------
echo "==> starting server at http://${HOST}:${PORT}"
exec node --watch server.js
