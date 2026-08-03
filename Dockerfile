FROM node:22-slim

ENV NODE_ENV=production
# Where the SQLite file lives. On Fly this path is a mounted volume (fly.toml).
ENV DATABASE_PATH=/data/app.db

WORKDIR /app

# gosu lets the entrypoint fix volume ownership as root, then drop to appuser.
RUN apt-get update \
    && apt-get install -y --no-install-recommends gosu \
    && rm -rf /var/lib/apt/lists/*

COPY package.json package-lock.json* ./
RUN npm install --omit=dev

COPY . .

RUN useradd --create-home --shell /bin/bash appuser \
    && chown -R appuser:appuser /app

COPY docker-entrypoint.sh /usr/local/bin/docker-entrypoint.sh
RUN chmod +x /usr/local/bin/docker-entrypoint.sh

EXPOSE 8000

# Entrypoint ensures the DB dir exists and is writable by appuser, then
# drops privileges before running the server.
ENTRYPOINT ["docker-entrypoint.sh"]
CMD ["node", "server.js"]
