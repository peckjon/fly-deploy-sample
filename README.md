# fly-deploy-sample

A minimal, stateless web app that demonstrates a clean [Fly.io](https://fly.io)
deployment pattern: `runlocal.sh` / `deploy.sh` / `fly.toml` / `Dockerfile`.

- **No database** — fully stateless, scales to zero. Need persistence? A
  variant with a local containerized SQLite database lives on the
  [`sqlite` branch](https://github.com/peckjon/fly-deploy-sample/tree/sqlite).
- **No frontend framework** — just static HTML/CSS served by a tiny
  [Express](https://expressjs.com) app.
- **No secrets required** to run.

## Layout

```
server.js         # Express app: serves /
static/           # index.html + style.css (plain static content)
package.json      # express
Dockerfile        # node:20-slim
fly.toml          # scale-to-zero http_service
runlocal.sh       # npm install + node --watch
deploy.sh         # preflight + optional secret sync + fly deploy
teardown.sh       # destroy the app (with confirmation)
.env.example      # copy to .env (nothing required for the sample)
```

## Run locally

```bash
./runlocal.sh
# → http://localhost:8000
```

The script installs dependencies and starts the server with `node --watch`
for auto-reload. Override the port with `PORT=8080 ./runlocal.sh`.

## Run with Docker

```bash
docker build -t fly-deploy-sample .
docker run -p 8000:8000 fly-deploy-sample
```

## Deploy to Fly.io

Prerequisites: install [flyctl](https://fly.io/docs/hands-on/install-flyctl/)
and run `flyctl auth login`.

1. **Pick a unique app name.** The `app` value in `fly.toml` must be globally
   unique on Fly. Edit it, or run `flyctl launch --no-deploy --copy-config` to
   have Fly assign one.
2. **Deploy:**
   ```bash
   ./deploy.sh
   ```
   The script checks that flyctl is installed and logged in, creates the app if
   it doesn't exist yet, then runs `flyctl deploy`.

### Secrets

The sample needs none. When your app grows, add real config to `.env`
(gitignored), list the keys you want promoted in `deploy.sh`'s `PUSH_KEYS`
array, then:

```bash
./deploy.sh --sync-secrets
```

Only whitelisted keys are pushed to `flyctl secrets` — this prevents leaking
unrelated environment variables. **Never commit your real `.env`.**

## Tear down

The app is stateless, so removing it just destroys the app and its machines:

```bash
./teardown.sh          # warns, then asks you to type the app name to confirm
./teardown.sh --yes    # skip the confirmation (CI)
```

## How the pieces fit

- `fly.toml` runs an `http_service` on port 8000 with `auto_stop_machines` /
  `min_machines_running = 0`, so the machine sleeps when idle and wakes on the
  next request.
- The `Dockerfile` runs `node server.js` as a non-root user.
- `deploy.sh` and `runlocal.sh` are thin wrappers so local dev and prod deploy
  are one command each.

## License

[MIT](./LICENSE)
