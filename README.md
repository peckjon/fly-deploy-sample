# fly-deploy-sample (SQLite branch)

A minimal web app that demonstrates a clean [Fly.io](https://fly.io) deployment
pattern — `runlocal.sh` / `deploy.sh` / `fly.toml` / `Dockerfile` — backed by a
dead-simple **SQLite** guestbook.

- **Local SQLite database** — a single file, no external database service. On
  Fly.io it lives on a mounted volume so data survives redeploys.
- **No frontend framework** — just static HTML/CSS/JS talking to a tiny
  [Express](https://expressjs.com) API.
- **No secrets required** to run.

> Looking for the stateless, no-database version? See the
> [`main` branch](https://github.com/peckjon/fly-deploy-sample/tree/main).

## Layout

```
server.js            # Express app: static page + /api/messages (SQLite)
static/              # index.html + style.css + app.js (guestbook UI)
package.json         # express (SQLite via built-in node:sqlite)
Dockerfile           # node:22-slim, drops privileges via entrypoint
docker-entrypoint.sh # fixes volume ownership, then runs as non-root
fly.toml             # http_service + /data volume mount
runlocal.sh          # npm install + node --watch
deploy.sh            # preflight + optional secret sync + fly deploy
teardown.sh          # destroy the app + its volume (with confirmation)
.env.example         # copy to .env (PORT, DATABASE_PATH)
```

## The database

The app stores guestbook messages in a single SQLite file:

- Path comes from `DATABASE_PATH` (default `./data/app.db` locally).
- The schema is created on startup — no migration step.
- Writes use parameterized prepared statements (no SQL injection).

Endpoints:

- `GET /api/messages` — list the 50 most recent messages.
- `POST /api/messages` — add a message (`{ "body": "hello" }`, max 280 chars).

> **⚠️ This deployment depends on a Fly.io volume.** In production the SQLite
> file lives on a persistent volume mounted at `/data` (see `[mounts]` in
> `fly.toml`). Without it, data is lost on every redeploy. Create it once with
> `flyctl volumes create data --size 1` — `deploy.sh` checks and offers to do
> this for you.

### Alternative: Neon Postgres

Don't want to manage a volume? Swap in hosted [Neon](https://neon.tech)
(serverless Postgres) via a `DATABASE_URL` instead of a file path.

| | SQLite on a Fly volume | Neon Postgres |
| --- | --- | --- |
| **Setup / ops** | One command, nothing to run | Managed, no volume to babysit |
| **Cost** | Included with the machine | Free tier, then usage-based |
| **Scaling** | Single machine only | Many machines/regions share one DB |
| **Backups** | Roll your own | Automatic + point-in-time restore |

**Rule of thumb:** SQLite-on-a-volume suits single-machine apps and demos; reach
for Neon once you need multiple machines, managed backups, or horizontal scale.

## Run locally

```bash
./runlocal.sh
# → http://localhost:8000
```

The script installs dependencies and starts the server with `node --watch`
for auto-reload. Override the port with `PORT=8080 ./runlocal.sh`. The SQLite
file is created at `./data/app.db` on first run.

## Run with Docker

```bash
docker build -t fly-deploy-sample .
# Persist the DB on the host by mounting a volume at /data:
docker run -p 8000:8000 -v "$PWD/data:/data" fly-deploy-sample
```

## Deploy to Fly.io

Prerequisites: install [flyctl](https://fly.io/docs/hands-on/install-flyctl/)
and run `flyctl auth login`.

1. **Pick a unique app name.** The `app` value in `fly.toml` must be globally
   unique on Fly. Edit it, or run `flyctl launch --no-deploy --copy-config` to
   have Fly assign one.
2. **Create the volume** the mount in `fly.toml` expects (one time):
   ```bash
   flyctl volumes create data --size 1
   ```
3. **Deploy:**
   ```bash
   ./deploy.sh
   ```
   The script checks that flyctl is installed and logged in, creates the app if
   it doesn't exist yet, verifies the `data` volume exists (offering to create
   it if not), then runs `flyctl deploy`.

## Tear down

Destroying the app **does not always remove its volume** — an orphaned volume
keeps costing you and holds your data. `teardown.sh` removes everything safely:

```bash
./teardown.sh          # warns, lists volumes, then asks you to type the app name
./teardown.sh --yes    # skip the confirmation (CI)
```

It destroys the app (machines + volumes) and then sweeps up any volume that
outlived it. **This is irreversible — the SQLite database is gone with the
volume.** Snapshot first if you want a backup:

```bash
flyctl volumes snapshots create <volume-id>
```

## Configuration

The app runs with **no required configuration** — both settings below have
sensible defaults:

| Variable        | Default          | Purpose                                  |
| --------------- | ---------------- | ---------------------------------------- |
| `PORT`          | `8000`           | Port the server listens on.              |
| `DATABASE_PATH` | `./data/app.db`  | Location of the SQLite file.             |

Copy `.env.example` to `.env` to override them locally. Neither is a secret, so
you normally don't need `.env` at all.

The one thing deployment **does** require is the `data` volume that
`fly.toml`'s `[mounts]` points at — `deploy.sh` checks for it and offers to
create it, or make it yourself with `flyctl volumes create data --size 1`.

### Secrets

This sample uses none. When your app grows and needs real secrets, add them to
`.env` (gitignored), list the keys you want promoted in `deploy.sh`'s
`PUSH_KEYS` array, then:

```bash
./deploy.sh --sync-secrets
```

Only whitelisted keys are pushed to `flyctl secrets` — this prevents leaking
unrelated environment variables. **Never commit your real `.env`.**

## How the pieces fit

- `fly.toml` runs an `http_service` on port 8000 with `auto_stop_machines` /
  `min_machines_running = 0`, so the machine sleeps when idle and wakes on the
  next request. The `/data` volume keeps the SQLite file across restarts and
  redeploys.
- The `Dockerfile` builds on `node:22-slim`; `docker-entrypoint.sh` fixes
  ownership of the mounted volume, then runs `node server.js` as a non-root
  user.
- `deploy.sh` and `runlocal.sh` are thin wrappers so local dev and prod deploy
  are one command each.

> **Note:** SQLite is single-writer. This sample runs a single machine with one
> volume — don't scale it to multiple machines, since each would get its own
> separate volume and database.

## License

[MIT](./LICENSE)
