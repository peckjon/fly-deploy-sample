// Minimal Fly.io sample app — SQLite edition.
//
// A single-file Express service that serves one static page backed by a
// dead-simple SQLite guestbook. Messages are persisted to a local database
// file (see DATABASE_PATH), so they survive restarts. On Fly.io the file
// lives on a mounted volume (see fly.toml) so it survives redeploys too.

const fs = require("fs");
const path = require("path");
const express = require("express");
const { DatabaseSync } = require("node:sqlite"); // built-in, no dependency

const app = express();
app.use(express.json());

const STATIC_DIR = path.join(__dirname, "static");

// --- database --------------------------------------------------------------
// Default to ./data/app.db locally; override with DATABASE_PATH in prod.
const DB_PATH = process.env.DATABASE_PATH || path.join(__dirname, "data", "app.db");

// Make sure the parent directory exists before opening the file.
fs.mkdirSync(path.dirname(DB_PATH), { recursive: true });

const db = new DatabaseSync(DB_PATH);
db.exec("PRAGMA journal_mode = WAL"); // better concurrency for a web app

db.exec(`
  CREATE TABLE IF NOT EXISTS messages (
    id         INTEGER PRIMARY KEY AUTOINCREMENT,
    body       TEXT NOT NULL,
    created_at TEXT NOT NULL DEFAULT (datetime('now'))
  )
`);

// Prepared statements (parameterized — no string concatenation, no injection).
const insertMessage = db.prepare("INSERT INTO messages (body) VALUES (?)");
const listMessages = db.prepare(
  "SELECT id, body, created_at FROM messages ORDER BY id DESC LIMIT 50"
);

// --- static ----------------------------------------------------------------
app.use("/static", express.static(STATIC_DIR));

app.get("/", (req, res) => {
  res.sendFile(path.join(STATIC_DIR, "index.html"));
});

// --- api -------------------------------------------------------------------
// List the most recent guestbook messages.
app.get("/api/messages", (req, res) => {
  res.json(listMessages.all());
});

// Add a new guestbook message.
app.post("/api/messages", (req, res) => {
  const body = typeof req.body?.body === "string" ? req.body.body.trim() : "";
  if (!body) {
    return res.status(400).json({ error: "body is required" });
  }
  if (body.length > 280) {
    return res.status(400).json({ error: "body must be 280 characters or fewer" });
  }
  const info = insertMessage.run(body);
  res.status(201).json({ id: Number(info.lastInsertRowid), body });
});

const PORT = process.env.PORT || 8000;
const HOST = process.env.HOST || "0.0.0.0";

app.listen(PORT, HOST, () => {
  console.log(`listening on http://${HOST}:${PORT} (db: ${DB_PATH})`);
});
