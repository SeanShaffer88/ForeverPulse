"use strict";
// Load the exact shipped script, without duplicating domain implementation.
const fs = require("node:fs");
const path = require("node:path");
const Module = require("node:module");
const htmlPath = path.resolve(
  process.env.FOREVERPULSE_SOURCE || path.resolve(__dirname, "../.."),
  "tools/offline/ForeverPulse-Offline.html",
);
const html = fs.readFileSync(htmlPath, "utf8");
const match = html.match(
  /<script id="foreverpulse-engine">([\s\S]*?)<\/script>/,
);
if (!match) throw new Error("Shipped offline engine script is missing");
const loaded = new Module(htmlPath, module);
loaded.filename = htmlPath;
loaded.paths = module.paths;
loaded._compile(match[1], htmlPath);
module.exports = { engine: loaded.exports, html, htmlPath };
