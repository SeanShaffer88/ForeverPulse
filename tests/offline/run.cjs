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
