"use strict";
const test = require("node:test");
const assert = require("node:assert/strict");
const fs = require("node:fs");
const path = require("node:path");
const { engine: api, html } = require("./load-engine.cjs");
const clone = (value) => JSON.parse(JSON.stringify(value));
const fixture = () =>
  JSON.parse(
    fs.readFileSync(
      path.resolve(__dirname, "../fixtures/offline/valid-log.json"),
      "utf8",
    ),
  );
test("canonical fixture imports without inventing damage", () => {
  const log = api.importLog(JSON.stringify(fixture()));
  assert.equal(log.sessions[0].summary.manaSpent, 100);
  assert.equal(log.sessions[0].events.length, 5);
  assert.equal(log.sessions[0].summary.totalDamage, undefined);
});
const v2Fixture = () =>
  JSON.parse(
    fs.readFileSync(
      path.resolve(__dirname, "../fixtures/offline/valid-log-v2.json"),
      "utf8",
    ),
  );
test("schema 2 casts-only resources stay null while full-session cadence stays useful", () => {
  const log = api.importLog(JSON.stringify(v2Fixture())),
    session = log.sessions[0],
    result = api.summarizeSession(session);
  assert.equal(session.summary.manaSpent, null);
  assert.equal(session.summary.fsrSeconds, null);
  assert.equal(result.castsPerMinute, 18);
  assert.equal(result.medianInterval, 2.5);
  assert.equal(result.longestInterval, 3);
  assert.equal(result.netManaPerSecond, null);
  assert.equal(result.fsrPercent, null);
  assert.equal(result.partial, false);
  assert.equal(session.summary.knownSpellCostTotal, 120);
  assert.equal(session.summary.unknownCostCasts, 1);
});
test("unqualified FSR transitions remain raw data without granting plotted coverage", () => {
  const value = v2Fixture(),
    s = value.sessions[0];
  s.events.push(
    { sequence: 5, t: 7, kind: "fsr", active: true },
    { sequence: 6, t: 9, kind: "fsr", active: false },
  );
  assert.equal(api.validateLog(value).sessions[0].events.length, 6);
  assert.equal(api.canPlotFSR(s), false);
  assert.equal(api.canPlotFSR(fixture().sessions[0]), false);
  s.quality.capture.fsr = "partial";
  assert.equal(api.canPlotFSR(s), false);
  s.summary.fsrSeconds = 2;
  api.validateLog(value);
  assert.equal(api.canPlotFSR(s), true);
});
test("shared canonical cadence fixtures agree with frozen Lua/browser expectations", () => {
  const cases = JSON.parse(
    fs.readFileSync(
      path.resolve(__dirname, "../fixtures/offline/cadence-v2.json"),
      "utf8",
    ),
  ).cases;
  for (const item of cases) {
    const document = v2Fixture();
    document.sessions = [item.session];
    api.validateLog(document);
    const actual = api.summarizeSession(item.session);
    for (const [key, expected] of Object.entries(item.expected))
      assert.equal(actual[key], expected, item.name + "." + key);
  }
});
test("schema 2 strictly rejects hostile null, enum, bounds and coverage combinations", () => {
  for (const mutate of [
    (v) => (v.schemaVersion = 3),
    (v) => delete v.sessions[0].quality.capture,
    (v) => (v.sessions[0].quality.capture.mana = "secret"),
    (v) => (v.sessions[0].quality.capture.extra = "complete"),
    (v) => (v.sessions[0].quality.partial = false),
    (v) => (v.sessions[0].quality.capture.mana = "complete"),
    (v) => (v.sessions[0].summary.manaSpent = 0),
    (v) => (v.sessions[0].summary.fsrSeconds = 0),
    (v) => (v.sessions[0].summary.knownSpellCostTotal = Infinity),
    (v) => (v.sessions[0].summary.unknownCostCasts = 4),
    (v) => (v.sessions[0].summary.unknownCostCasts = null),
    (v) => (v.sessions[0].summary.unknownCostCasts = 0),
    (v) => (v.sessions[0].quality.capture.costs = "complete"),
    (v) => (v.sessions[0].events[1].scope = "costs"),
    (v) => delete v.sessions[0].events[1].scope,
    (v) => (v.sessions[0].events[0].value = null),
    (v) => (v.sessions[0].summary.castCount = null),
    (v) => (v.sessions[0].quality.gaps = 0),
    (v) => (v.sessions[0].summary.castCount = 2),
    (v) => {
      v.sessions[0].quality.capture.mana = "complete";
      v.sessions[0].summary.manaGained = 0;
      v.sessions[0].summary.manaSpent = 0;
    },
  ]) {
    const value = v2Fixture();
    mutate(value);
    assert.throws(() => api.validateLog(value));
  }
  const mixed = v2Fixture();
  mixed.sessions[0].quality.capture.mana = "partial";
  mixed.sessions[0].summary.manaSpent = 10;
  assert.throws(() => api.validateLog(mixed), /both gained/);
});
test("legacy input retains raw values without inventing verified resource rates", () => {
  const value = fixture(),
    result = api.summarizeSession(api.validateLog(value).sessions[0]);
  assert.equal(value.sessions[0].summary.manaSpent, 100);
  assert.equal(result.legacy, true);
  assert.equal(result.capture.mana, "legacy");
  assert.equal(result.netManaPerSecond, null);
  assert.equal(result.fsrPercent, null);
});
test("partial resource subtotals do not become full-duration rates", () => {
  const value = v2Fixture(),
    s = value.sessions[0];
  s.quality.capture.mana = "partial";
  s.quality.capture.fsr = "partial";
  s.summary.manaGained = 10;
  s.summary.manaSpent = 20;
  s.summary.fsrSeconds = 2;
  api.validateLog(value);
  assert.equal(api.summarizeSession(s).netManaPerSecond, null);
  assert.equal(api.summarizeSession(s).fsrPercent, null);
  s.quality.capture.mana = "complete";
  s.quality.capture.fsr = "complete";
  s.events = s.events.filter((e) => e.kind !== "gap");
  s.quality.gaps = 0;
  api.validateLog(value);
  assert.equal(api.summarizeSession(s).netManaPerSecond, -1);
  assert.equal(api.summarizeSession(s).fsrPercent, 20);
});
test("combat records and incomplete manual resource evidence cannot produce weights", () => {
  assert.throws(() => api.deriveWeights(v2Fixture()));
  const value = api.sampleBenchmarks();
  value.objective = "castsPer1000Mana";
  for (const t of value.trials) {
    delete t.totalDamage;
    t.castCount = 10;
    t.manaSpent = 100;
    t.context.rotation = "spell mix: fixed synthetic 1";
  }
  value.trials[0].manaSpent = null;
  assert.throws(() => api.deriveWeights(value));
  value.trials[0].manaSpent = 100;
  value.trials[0].quality = "partial";
  assert.throws(() => api.deriveWeights(value));
});
test("strict schema rejects unknown keys, nonfinite values, enum and ordering defects", () => {
  for (const mutate of [
    (v) => (v.extra = 1),
    (v) => (v.client.interface = 0),
    (v) => (v.sessions[0].summary.manaSpent = Infinity),
    (v) => (v.sessions[0].events[1].sequence = 1),
    (v) => (v.sessions[0].events[1].t = 0),
    (v) => (v.sessions[0].events[1].value = 1001),
    (v) => (v.sessions[0].events[0].kind = "damage"),
    (v) => (v.sessions[0].quality.gaps = 1),
    (v) => v.sessions.push(clone(v.sessions[0])),
    (v) => (v.sessions[0].events[0].label = "\u0000"),
  ]) {
    const value = fixture();
    mutate(value);
    assert.throws(() => api.validateLog(value));
  }
  assert.throws(() => api.importLog('{"__proto__":{}}'), /reserved/);
});
test("byte, depth, session and event limits reject bounded inputs", () => {
  assert.throws(
    () => api.boundedParse(" ".repeat(api.LIMIT.bytes + 1)),
    /2 MiB/,
  );
  assert.throws(
    () => api.boundedParse("[".repeat(18) + "0" + "]".repeat(18)),
    /nesting/,
  );
  let value = fixture();
  value.sessions = Array.from({ length: 101 }, (_, i) => ({
    ...clone(value.sessions[0]),
    id: "s" + i,
  }));
  assert.throws(() => api.validateLog(value), /array/);
  value = fixture();
  value.sessions[0].events = Array.from({ length: 513 }, (_, i) => ({
    sequence: i + 1,
    t: 0,
    kind: "fsr",
    active: true,
  }));
  assert.throws(() => api.validateLog(value), /array/);
  value = fixture();
  const session = value.sessions[0];
  value.sessions = Array.from({ length: 17 }, (_, i) => ({
    ...clone(session),
    id: "s" + i,
    events: Array.from({ length: 512 }, (_, j) => ({
      sequence: j + 1,
      t: 0,
      kind: "fsr",
      active: true,
    })),
  }));
  assert.throws(() => api.validateLog(value), /global event/);
});
test("CSV neutralizes hostile text while negative numeric deltas remain numbers", () => {
  const session = fixture().sessions[0];
  session.events[0].label = '=HYPERLINK("https://invalid")';
  const csv = api.eventsCSV(session);
  assert.ok(csv.includes('"\'=HYPERLINK(""https://invalid"")"'));
  assert.ok(csv.includes(",-100,"));
  assert.equal(api.eventsCSV(session, "cast").split("\r\n").length, 2);
});
test("observed cadence does not bridge continuity gaps", () => {
  const session = fixture().sessions[0];
  session.duration = 20;
  session.events = [
    { sequence: 1, t: 1, kind: "cast", spellId: 1, cost: 1 },
    { sequence: 2, t: 3, kind: "cast", spellId: 1, cost: 1 },
    { sequence: 3, t: 4, kind: "gap", reason: "restricted" },
    { sequence: 4, t: 18, kind: "cast", spellId: 1, cost: 1 },
    { sequence: 5, t: 19, kind: "cast", spellId: 1, cost: 1 },
  ];
  session.quality = { partial: true, gaps: 1, omittedEvents: 0 };
  const result = api.summarizeSession(session);
  assert.equal(result.castIntervals, 2);
  assert.equal(result.medianCastInterval, 1.5);
  assert.equal(result.longestCastInterval, 2);
  assert.equal(result.partial, true);
});
test("DPS weights use >=3 matched pairs and empirical range", () => {
  const result = api.deriveWeights(api.sampleBenchmarks());
  assert.equal(result.objective, "damagePerSecond");
  assert.equal(result.rows[0].weight, 1);
  assert.ok(Math.abs(result.rows[0].low - 0.9) < 1e-10);
  assert.ok(Math.abs(result.rows[0].high - 1.1) < 1e-10);
  assert.equal(result.rows[0].pairs, 3);
  assert.match(result.conditions, /not a confidence interval/);
});
test("confounded, missing, mixed or unsupported benchmark inputs fail", () => {
  for (const mutate of [
    (v) => v.trials.pop(),
    (v) => v.trials.splice(-2),
    (v) => v.trials[1].stats.spirit++,
    (v) => (v.trials[1].stats.intellect = 50),
    (v) => (v.trials[1].context.buffs = "changed"),
    (v) => (v.trials[1].duration = 20),
    (v) => (v.trials[1].quality = "partial"),
    (v) => (v.trials[1].conditionsDeclared = false),
    (v) => delete v.trials[1].totalDamage,
    (v) => (v.trials[1].totalDamage = NaN),
  ]) {
    const value = api.sampleBenchmarks();
    mutate(value);
    assert.throws(() => api.deriveWeights(value));
  }
});
test("mana objective requires explicit matched spell mix and cannot produce DPS", () => {
  const value = api.sampleBenchmarks();
  value.objective = "castsPer1000Mana";
  for (const trial of value.trials) {
    delete trial.totalDamage;
    trial.castCount = 10;
    trial.manaSpent = trial.phase === "baseline" ? 1000 : 900;
    trial.context.rotation = "spell mix: 100% synthetic spell 1; fixed cadence";
  }
  const result = api.deriveWeights(value);
  assert.equal(result.objective, "castsPer1000Mana");
  assert.ok(result.rows[0].weight > 0);
  value.trials.forEach((t) => (t.context.rotation = "unknown mix"));
  assert.throws(() => api.deriveWeights(value), /spell mix/);
});
test("gear search matches small exhaustive reference and respects two-hand constraints", async () => {
  const result = await api.optimizeGear(api.sampleGear());
  assert.equal(result.complete, true);
  assert.ok(Math.abs(result.score - 33.2) < 1e-9);
  assert.deepEqual(
    result.items.map((i) => i.id),
    ["synthetic-wand", "synthetic-orb", "synthetic-hood-b"],
  );
  const value = api.sampleGear();
  value.items.find((i) => i.twoHanded).stats.intellect = 40;
  const two = await api.optimizeGear(value);
  assert.ok(two.items.some((i) => i.slot === "offhand" && i.id === null));
});
test("unique groups and item identity enforce mutually exclusive ring choices", async () => {
  const value = {
    format: "ForeverPulseGear",
    schemaVersion: 1,
    objective: "damagePerSecond",
    weights: { intellect: 1 },
    items: [
      { id: "a", slot: "finger", uniqueGroup: "one", stats: { intellect: 10 } },
      { id: "b", slot: "finger", uniqueGroup: "one", stats: { intellect: 9 } },
      { id: "c", slot: "finger", stats: { intellect: 3 } },
    ],
  };
  const result = await api.optimizeGear(value);
  assert.equal(result.score, 13);
  assert.equal(new Set(result.items.map((i) => i.id)).size, 2);
});
test("missing weights and unsupported effects exclude candidates until explicitly modeled", async () => {
  const value = api.sampleGear();
  value.items[0].stats.unknown = 1;
  value.items[1].unsupportedEffects = ["unmodeled proc"];
  const result = await api.optimizeGear(value);
  assert.equal(result.score, null);
  assert.ok(result.warnings.some((w) => w.includes("missing explicit weight")));
  assert.ok(result.warnings.some((w) => w.includes("unsupported effects")));
  value.weights.unknown = 0;
  value.items[1].fixedContribution = 0;
  assert.notEqual((await api.optimizeGear(value)).score, null);
});
test("search cap, cancellation and candidate limits are explicit", async () => {
  const capped = await api.optimizeGear(api.sampleGear(), { maxNodes: 2 });
  assert.equal(capped.complete, false);
  const cancelled = await api.optimizeGear(api.sampleGear(), {
    cancelled: () => true,
  });
  assert.equal(cancelled.cancelled, true);
  assert.equal(cancelled.complete, false);
  const input = api.sampleGear();
  input.items = Array.from({ length: 11 }, (_, i) => ({
    id: "h" + i,
    slot: "head",
    stats: { intellect: i },
  }));
  assert.throws(() => api.validateGear(input), /ten supplied/);
});
test("shipped page has no external loading or unsafe HTML execution sinks", () => {
  assert.match(html, /connect-src 'none'/);
  assert.doesNotMatch(
    html,
    /\b(?:fetch|XMLHttpRequest|eval)\s*\(|innerHTML\s*=|<script[^>]+src=|<link[^>]+href=/i,
  );
});
