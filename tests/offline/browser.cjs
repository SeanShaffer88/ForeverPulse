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
  const tempRoot = fs.realpathSync(os.tmpdir());
  const profilePrefix = "ForeverPulse-owned-headless-";
  const profile = fs.mkdtempSync(path.join(tempRoot, profilePrefix));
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
    const reviewButton = page.locator('[data-tab="review"]'),
      benchButton = page.locator('[data-tab="benchmarks"]');
    await reviewButton.focus();
    await page.keyboard.press("Tab");
    assert.equal(
      await benchButton.evaluate((node) => node === document.activeElement),
      true,
    );
    const focus = await benchButton.evaluate((node) => {
      const style = getComputedStyle(node);
      return {
        width: parseFloat(style.outlineWidth),
        style: style.outlineStyle,
      };
    });
    assert.ok(focus.width >= 3);
    assert.notEqual(focus.style, "none");
    await page.keyboard.press("Enter");
    assert.equal(await page.locator("#benchmarks").isVisible(), true);
    assert.equal(await page.locator("#review").isHidden(), true);
    assert.equal(await benchButton.getAttribute("aria-pressed"), "true");
    await page.keyboard.press("Shift+Tab");
    assert.equal(
      await reviewButton.evaluate((node) => node === document.activeElement),
      true,
    );
    await page.keyboard.press("Enter");
    assert.equal(await page.locator("#review").isVisible(), true);
    assert.equal(await page.locator("#benchmarks").isHidden(), true);
    assert.equal(
      await page.getByLabel("Open log JSON").getAttribute("id"),
      "log-file",
    );
    assert.equal(
      await page.getByLabel("Export text (maximum 2 MiB)").getAttribute("id"),
      "log-text",
    );
    assert.equal(
      await page.getByLabel("Session", { exact: true }).getAttribute("id"),
      "session-select",
    );
    assert.equal(
      await page.getByLabel("Events", { exact: true }).getAttribute("id"),
      "event-filter",
    );
    assert.equal(
      await page.getByLabel("ForeverPulseBenchmarks JSON").getAttribute("id"),
      "benchmark-text",
    );
    assert.equal(
      await page.getByLabel("ForeverPulseGear JSON").getAttribute("id"),
      "gear-text",
    );
    for (const id of ["import-error", "benchmark-error", "gear-error"])
      assert.equal(await page.locator("#" + id).getAttribute("role"), "alert");
    for (const id of ["import-status", "benchmark-status", "gear-status"]) {
      assert.equal(await page.locator("#" + id).getAttribute("role"), "status");
      assert.equal(
        await page.locator("#" + id).getAttribute("aria-live"),
        "polite",
      );
    }
    await page.locator("#sample-log").click();
    assert.match(
      await page.locator("#import-status").innerText(),
      /Validated 1 session/,
    );
    assert.equal(await page.locator("#events-body tr").count(), 5);
    assert.equal(await page.locator("#timeline rect").count(), 0);
    assert.match(
      await page.locator("#timeline").getAttribute("aria-label"),
      /FSR coverage legacy\/unqualified; FSR bands hidden/,
    );
    assert.match(
      await page.locator("#timeline-note").innerText(),
      /FSR bands hidden/,
    );
    const before = await page.locator("#session-stats").innerText();
    await page.locator("summary").filter({ hasText: "Paste an addon" }).click();
    await page.locator("#log-text").fill('{"format":"bad"}');
    await page.locator("#import-log").click();
    assert.match(
      await page.locator("#import-error").innerText(),
      /missing|unsupported/,
    );
    assert.equal(await page.locator("#session-stats").innerText(), before);
    await page.locator("#log-file").setInputFiles({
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
    const empty = { ...malicious, sessions: [] };
    await page.locator("#log-text").fill(JSON.stringify(empty));
    await page.locator("#import-log").click();
    assert.equal(
      await page.locator("#session-quality").innerText(),
      "No sessions in this recording.",
    );
    assert.equal(await page.locator("#timeline-note").innerText(), "");
    assert.equal(await page.locator("#session-stats").innerText(), "");
    const v2 = JSON.parse(
      fs.readFileSync(
        path.resolve(__dirname, "../fixtures/offline/valid-log-v2.json"),
        "utf8",
      ),
    );
    v2.sessions[0].events.push(
      { sequence: 5, t: 7, kind: "fsr", active: true },
      { sequence: 6, t: 9, kind: "fsr", active: false },
    );
    await page.locator("#log-text").fill(JSON.stringify(v2));
    await page.locator("#import-log").click();
    assert.match(
      await page.locator("#session-quality").innerText(),
      /CASTS ONLY/,
    );
    const stat = (label) =>
      page
        .locator(".stat")
        .filter({ has: page.locator("span", { hasText: label }) })
        .locator("strong");
    assert.equal(await stat("Session casts/min").innerText(), "18");
    assert.equal(await stat("Median cast interval (s)").innerText(), "2.5");
    assert.equal(await stat("Actual mana spent").innerText(), "Unavailable");
    assert.equal(await stat("Inside FSR (s)").innerText(), "Unavailable");
    assert.equal(await stat("Known declared spell costs").innerText(), "120");
    assert.match(
      await page.locator("#timeline").getAttribute("aria-label"),
      /cast coverage complete; mana coverage unavailable; FSR coverage unavailable; FSR bands hidden/,
    );
    assert.equal(
      await page.locator("#timeline").getAttribute("aria-describedby"),
      "timeline-note",
    );
    assert.equal(await page.locator("#timeline rect").count(), 0);
    assert.match(
      await page.locator("#timeline-note").innerText(),
      /FSR bands hidden/,
    );
    assert.doesNotMatch(
      await page.locator("#timeline-note").innerText(),
      /observed five-second windows/i,
    );
    assert.match(
      await page.locator("#events-body").innerText(),
      /Recorded FSR transition \(unqualified\)/,
    );
    assert.match(
      await page.locator("#timeline-note").innerText(),
      /Net mana\/s: Unavailable; FSR share: Unavailable/,
    );
    await page.screenshot({
      path: path.join(output, "offline-v2-casts-only.png"),
      fullPage: true,
    });
    const validView = await page.locator("#session-stats").innerText();
    v2.sessions[0].quality.capture.mana = "hostile";
    await page.locator("#log-text").fill(JSON.stringify(v2));
    await page.locator("#import-log").click();
    assert.match(
      await page.locator("#import-error").innerText(),
      /capture status/,
    );
    assert.equal(await page.locator("#session-stats").innerText(), validView);
    await page.locator("#log-text").fill(JSON.stringify(malicious));
    await page.locator("#import-log").click();
    assert.match(
      await page.locator("#session-quality").innerText(),
      /Legacy \/ unqualified/,
    );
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
            "native Tab/Shift+Tab and Enter navigation",
            "visible focused-button outline and associated control labels",
            "alert/status semantics and qualified timeline accessible description",
            "invalid import atomicity",
            "oversize import atomicity",
            "hostile label text rendering",
            "empty recording clears previous session labels",
            "schema 2 independent casts-only cadence and unavailable resources",
            "schema 2 hostile capture enum preserves current view",
            "schema 1 explicit legacy provenance",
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
    // Preserve anything replaced or redirected after creation; delete only our owned temp directory.
    const profileInfo = fs.lstatSync(profile);
    const resolvedProfile = fs.realpathSync(profile);
    if (
      !profileInfo.isDirectory() ||
      profileInfo.isSymbolicLink() ||
      !path.isAbsolute(resolvedProfile) ||
      path.dirname(resolvedProfile) !== tempRoot ||
      !path.basename(resolvedProfile).startsWith(profilePrefix) ||
      resolvedProfile !== path.resolve(profile)
    )
      throw new Error(
        "Headless profile cleanup refused: owned temporary path changed; preserved.",
      );
    fs.rmSync(resolvedProfile, { recursive: true, force: true });
  }
}
main().catch((error) => {
  console.error(error);
  process.exitCode = 1;
});
