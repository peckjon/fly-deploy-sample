#!/bin/sh
# Ensure the SQLite data directory exists and is owned by appuser, then run
# the given command with dropped privileges. On Fly.io the /data volume is
# mounted as root, so we fix ownership here before starting the server.
set -e

DB_DIR="$(dirname "${DATABASE_PATH:-/data/app.db}")"
mkdir -p "$DB_DIR"
chown -R appuser:appuser "$DB_DIR" 2>/dev/null || true

exec gosu appuser "$@"
