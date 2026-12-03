"use strict";
// Integration verification uses an explicit installed Chrome and isolated headless profile.
const assert = require("node:assert/strict");
const fs = require("node:fs");
const path = require("node:path");
const os = require("node:os");
const { pathToFileURL } = require("node:url");
const { engine, htmlPath } = require("./load-engine.cjs");
async function main() {
  const args = process.argv.slice(2),
    option = (name) => {
      const i = args.indexOf(name);
      return i < 0 ? null : args[i + 1];
    };
  const playwrightPath = option("--playwright"),
    chrome = option("--chrome"),
    output = option("--output");
  if (!playwrightPath || !chrome || !output)
    throw new Error(
      "Usage: node browser.cjs --playwright ABSOLUTE_MODULE_PATH --chrome ABSOLUTE_CHROME_PATH --output ARTIFACT_DIRECTORY",
    );
  const { chromium } = require(path.resolve(playwrightPath));
  fs.mkdirSync(output, { recursive: true });
  const profile = fs.mkdtempSync(
    path.join(os.tmpdir(), "ForeverPulse-owned-headless-"),
  );
  let context;
  try {
    context = await chromium.launchPersistentContext(profile, {
      executablePath: chrome,
      headless: true,
      viewport: { width: 1200, height: 900 },
      acceptDownloads: true,
      args: [
        "--no-first-run",
        "--disable-background-networking",
        "--disable-component-update",
        "--disable-default-apps",
        "--disable-sync",
      ],
    });
    const page = await context.newPage(),
      errors = [],
      requests = [];
    page.on("pageerror", (e) => errors.push(e.message));
    await context.route(/https?:\/\//, (route) => {
      requests.push(route.request().url());
      return route.abort();
    });
    await page.goto(pathToFileURL(htmlPath).href);
    await page.locator("#sample-log").click();
    assert.match(
      await page.locator("#import-status").innerText(),
      /Validated 1 session/,
    );
    assert.equal(await page.locator("#events-body tr").count(), 5);
    const before = await page.locator("#session-stats").innerText();
    await page.locator("summary").filter({ hasText: "Paste an addon" }).click();
    await page.locator("#log-text").fill('{"format":"bad"}');
    await page.locator("#import-log").click();
    assert.match(
      await page.locator("#import-error").innerText(),
      /missing|unsupported/,
    );
    assert.equal(await page.locator("#session-stats").innerText(), before);
    await page
      .locator("#log-file")
      .setInputFiles({
        name: "oversize.json",
        mimeType: "application/json",
        buffer: Buffer.alloc(engine.LIMIT.bytes + 1, 32),
      });
    assert.match(await page.locator("#import-error").innerText(), /2 MiB/);
    assert.equal(await page.locator("#session-stats").innerText(), before);
    const malicious = engine.sampleLog();
    malicious.sessions[0].events[0].label =
      "<img src=https://invalid.example/x onerror=alert(1)>";
    await page.locator("#log-text").fill(JSON.stringify(malicious));
    await page.locator("#import-log").click();
    assert.match(await page.locator("#events-body").innerText(), /<img src=/);
    assert.equal(await page.locator("#events-body img").count(), 0);
    const empty = {...malicious, sessions: []};
    await page.locator("#log-text").fill(JSON.stringify(empty));
    await page.locator("#import-log").click();
    assert.equal(await page.locator("#session-quality").innerText(), "No sessions in this recording.");
    assert.equal(await page.locator("#timeline-note").innerText(), "");
    assert.equal(await page.locator("#session-stats").innerText(), "");
    await page.locator("#log-text").fill(JSON.stringify(malicious));
    await page.locator("#import-log").click();
    await page.locator("#event-filter").selectOption("cast");
    assert.equal(await page.locator("#events-body tr").count(), 1);
    let downloadPromise = page.waitForEvent("download");
    await page.locator("#save-events").click();
    const download = await downloadPromise;
    await download.saveAs(path.join(output, "browser-filtered-events.csv"));
    assert.equal(
      fs
        .readFileSync(path.join(output, "browser-filtered-events.csv"), "utf8")
        .split("\r\n").length,
      2,
    );
    await page.locator('[data-tab="benchmarks"]').click();
    await page.locator("#sample-benchmarks").click();
    await page.locator("#derive-weights").click();
    assert.match(
      await page.locator("#benchmark-status").innerText(),
      /damagePerSecond/,
    );
    assert.equal(await page.locator("#weights-body tr").count(), 1);
    await page.locator('[data-tab="gear"]').click();
    await page.locator("#sample-gear").click();
    await page.locator("#search-gear").click();
    await page
      .locator("#gear-status")
      .filter({ hasText: "Best among supplied" })
      .waitFor();
    assert.match(await page.locator("#gear-status").innerText(), /33\.2/);
    await page.screenshot({
      path: path.join(output, "offline-desktop.png"),
      fullPage: true,
    });
    await page.setViewportSize({ width: 390, height: 844 });
    assert.equal(
      await page.evaluate(
        () => document.documentElement.scrollWidth <= window.innerWidth,
      ),
      true,
    );
    await page.screenshot({
      path: path.join(output, "offline-mobile.png"),
      fullPage: true,
    });
    assert.deepEqual(errors, []);
    assert.deepEqual(requests, []);
    fs.writeFileSync(
      path.join(output, "browser-evidence.json"),
      JSON.stringify(
        {
          chromeVersion: context.browser()?.version() || "persistent context",
          pageErrors: errors,
          httpRequests: requests,
          checks: [
            "canonical sample",
            "invalid import atomicity",
            "oversize import atomicity",
            "hostile label text rendering",
            "empty recording clears previous session labels",
            "filtered CSV download",
            "controlled weights",
            "gear known result",
            "390px responsive width",
          ],
          profile: "Temporary isolated owned profile removed after close",
        },
        null,
        2,
      ),
    );
    console.log("Offline browser integration passed; evidence: " + output);
  } finally {
    if (context) await context.close();
    fs.rmSync(profile, { recursive: true, force: true });
  }
}
main().catch((error) => {
  console.error(error);
  process.exitCode = 1;
});
