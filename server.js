// Minimal Fly.io sample app.
//
// A single-file Express service that serves one static page. No database,
// no auth, no frontend framework — just enough to demonstrate the
// deploy.sh / runlocal.sh / fly.toml / Dockerfile pattern.

const path = require("path");
const express = require("express");

const app = express();

const STATIC_DIR = path.join(__dirname, "static");

// Serve static assets (CSS, images, etc.) under /static.
app.use("/static", express.static(STATIC_DIR));

// Serve the landing page.
app.get("/", (req, res) => {
  res.sendFile(path.join(STATIC_DIR, "index.html"));
});

const PORT = process.env.PORT || 8000;
const HOST = process.env.HOST || "0.0.0.0";

app.listen(PORT, HOST, () => {
  console.log(`listening on http://${HOST}:${PORT}`);
});
