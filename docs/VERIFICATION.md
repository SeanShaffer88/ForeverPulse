# Verification and limits

Run `npm ci --ignore-scripts --no-audit --no-fund`, then `npm test` with Node 22 or newer. Node packages are pinned development tools; none ship as an addon runtime dependency. The runner compiles all TOC Lua with luaparse 0.3.1 in Lua 5.1 grammar mode and runs isolated Fengari 0.1.5 / Lua 5.3 semantic/widget mocks. Neither is an exact client-matched Lua runtime. Offline tools have separate Node/browser checks.

## Cast-first candidate — 1.3.0-beta.1

The checks below distinguish source tests, scoped native observations and release artifact identity. Final release source and artifact identities are recorded in the GitHub release notes and SHA256SUMS; the dated native runtime observation below is bound separately to `b0da3a21fad56fc0e112ac18d371e4dd806f6cb2`. None of these checks qualifies intense-combat performance.

### Completed source and exporter checks

- Final local npm test exited 0: 161 combined regression assertions, 226 Core/analytics assertions, 145 GUI assertions and 22 isolated presentation/keyboard assertions (554 executed assertions). GUI checks also run inside the combined regression suite, so 554 is not a unique-case count.
- Twenty offline domain cases and six Lua 5.1 grammar parses passed. Structural TOC/load-graph validation reported valid with six modules, exit 0; this does not establish native API semantics.
- Fifteen standalone headless-browser checks passed, exit 0. They cover the actual local HTML, strict imports, capability/cadence presentation, legacy/partial data, form/search/download behavior and no HTTP dependencies.
- Two synthetic records from the actual addon schema-2 exporter passed 42 round-trip assertions through the standalone reviewer, exit 0. Casts-only: one session/four events, 18 casts per minute, null actual spending and null net mana rate. Complete-readable: one session/three events, 30 casts per minute, actual spending 100 and net mana rate -50. These are synthetic contract scenarios, not captured player fights.

Independent source audit reviewed capability/scoped-gap/null semantics and the small UI presentation/native-font ownership boundary. The helper import creates no frames, timers, font objects or persistence writes; the explicit keyboard adapter is separately guarded. Source tests do not replace matching-runtime or native interaction checks.

### Scoped native UI observations

The controller observed WoW: Forever 1.60.1 build 71139, Interface 16001, Lua 5.1. The deployed candidate's native JSON export identified addon 1.3.0-beta.1 and schema 2. Overview, Spells and Alerts were readable at 560×390 with Font 18; stock-button hover and disabled states remained clear, with no observed Lua error. Native close controls worked. All four export mode controls were present; plain and JSON exports opened readably, with scrolling available for detail.

Threshold keyboard checks observed Tab from reserve to next-fight target, Shift+Tab back, Enter producing Saved, and Escape clearing the focus marker without closing the main frame. This is scoped keyboard usability evidence, not screen-reader or accessibility certification.

Two older beta sessions remained preserved. Under the candidate UI, the latest older record displayed approximately 16.4 seconds, five casts, 18.3 casts/minute and four sampled intervals (median 3 seconds, longest 3.2 seconds), with partial detail. The other retained record included four Wrath casts. Legacy actual-resource summaries exported as null; declared cost was separately qualified as a lower-bound subtotal (130 in the exercised record). These observations qualify historical presentation of preserved records, not new-candidate event capture.

Restoration returned Font 12 and the main window to its 580×460 baseline. The saved point stayed unchanged because the frame was not dragged; export geometry remained 600×420. Existing history was not cleared. A local cropped Alerts screenshot is retained in task evidence outside the repository; no player/chat capture is embedded in source documentation.

**Fresh solo fight observed, 2026-12-03:** on runtime `b0da3a21fad56fc0e112ac18d371e4dd806f6cb2`, the user completed one natural fight on Forever 1.60.1/build 71139, Interface 16001, Lua 5.1. History increased from two to three sessions without clearing older records. The new session lasted 10.180000000007567 seconds (displayed 10.2), captured four casts (three Wrath and one Moonfire), and displayed 23.6 casts/minute. Three sampled intervals had median 2.9 seconds and longest 3.3 seconds. Known declared cost was 110 (60 Wrath + 50 Moonfire), not observed mana spending.

The actual schema-2 JSON identified addon 1.3.0-beta.1, complete cast and cost capture, unavailable mana and FSR, `partial=true`, zero omitted events and one initial time-zero mana/restricted gap. Actual gain, spending and FSR summaries were null. No Lua error was observed; Font 12 and preferences remained unchanged. This qualifies cast-first capture and populated cadence in this one restricted-mana fight. Readable-mana forecasts, real group transitions, intense-combat performance, combat taint and accessibility remain unqualified.

### Observed 1.2.0 baseline, not new-candidate qualification

Before the new candidate was deployed, the controller inspected a user-initiated natural solo fight in installed 1.2.0-beta.1 on Forever build 71139, Interface 16001. The old Spells view retained one approximately 10.6-second session with four Wrath casts while player mana was restricted and the top status remained PAUSED. The old UI displayed Spent 80, Gain/min +0, Net/min -452 and FSR 0%. Those are baseline presentation values, not verified actual resource measurements. They exposed why cast evidence must survive while resource provenance remains unavailable. This baseline does not qualify the new candidate's cadence calculations, export or rendering. Existing natural history must be preserved.

### Design rationale, separate from runtime evidence

Bounded public-player research found requests for clearer visual timing and quiet/independent feedback. Examples include the [new-player FSR question](https://www.reddit.com/r/wowforever/comments/1y06367/new_player_priest_31_does_the_5_second_rule_only/), a [low-mana sound complaint](https://www.reddit.com/r/wowforever/comments/1y5sqw0/anyone_know_how_to_turn_off_low_mana_alert_sound/) and a [fight-length/resource-comparison discussion](https://www.reddit.com/r/wowaddons/comments/1xyah3p/i_made_an_addon_for_wow_forever_that_shows_the/). These are qualitative individual reports, not representative demand or measured benefit; the sound complaint is not attributed to ForeverPulse. Existing manual benchmarks already match context/duration, and this slice adds no new sound or HUD.

Preserving eligible casts and nullable resource provenance is an engineering inference that supports dependable timing. Players did not explicitly request this implementation or schema. It does not justify restricted-value reconstruction, source-specific mana attribution, damage estimates or universal optimal-gear claims.

### Release identity and remaining qualification limits

Release notes and SHA256SUMS identify the final reviewed release revision and assets separately from the runtime tested above. Release preparation verifies Git-blob identity, strict package inventory and extracted-package consumption against that revision. Broader readable-mana accuracy, real group transitions, combat taint, accessibility and representative intense-combat performance require separate evidence; neither the single observed fight nor passing mocks supplies those claims.

## Prior native hotfix evidence

The hotfix merged as `0c4a1624ab32ebac389cc53eebcca45461c8b6e1` was exercised in WoW Forever 1.60.1 build 71139, Interface 16001, Lua 5.1 on 2026-12-03. Empty-history Plain Text/Markdown/CSV export opened; native wrapping and export resize to 440×300 worked. The 560×390 tracker at Font 18 showed full title, readable controls and headings. Native fresh export at Font 18 reported EditBox owner and internal text approximately 20.999998, matching the native base 14 scaled once. History remained empty, and original font/geometry settings were restored.

Those checks corrected an unsupported EditBox SetWordWrap call, constrained title measurement and owner/internal double scaling. Strict EditBox mocks, unbounded text-width assertions and one-way font ownership regressions preserve those contracts. The application now contains UI failures at named operation boundaries and records fixed diagnostics; it does not claim to make unsupported calls succeed or suppress all client errors.

The prior hotfix passed 70 mock assertions and 3 Lua 5.1 grammar parses. No natural solo fight or group transition, populated native detail paging, intense-load measurement, taint certification or accessibility qualification occurred. The native probe confirmed issecretvalue, issecrettable, UnitPowerMax and C_Timer.After callable, not unrestricted return values.

## Published 1.2.0-beta.1 evidence

Version 1.2.0-beta.1 adds API resilience, continuous forecasts, detailed local JSON, visual alerts and standalone offline review/theorycraft. These are separate inputs and verification gates from the hotfix. Focused source is Safety/Data/Analytics/Core/UI; API behavior and budgets are documented in [API-RESILIENCE.md](https://github.com/SeanShaffer88/ForeverPulse/blob/main/docs/API-RESILIENCE.md), analytics assumptions in [ANALYTICS.md](https://github.com/SeanShaffer88/ForeverPulse/blob/main/docs/ANALYTICS.md), and JSON in [COMBAT-LOG-SCHEMA.md](https://github.com/SeanShaffer88/ForeverPulse/blob/main/docs/COMBAT-LOG-SCHEMA.md).

Final local `npm test` exited 0: 94 preserved/UI regressions, 82 dedicated Core/analytics assertions and 78 analysis/alerts UI assertions (254 total), plus 13 offline engine cases and five Lua 5.1 grammar parses. The actual addon JSON exporter produced a synthetic record accepted by the standalone reviewer: one session, three events. Nine standalone browser checks and TOC/load-graph checks also passed in the controller's recorded evidence. These are exercised synthetic/structural results, not natural combat or measured native performance.

The expanded six-file runtime candidate was backed up and deployed only to the selected addon folder. Native reload and `/fp` worked; Analysis, Alerts and fixed-code Diagnostics rendered without a visible Lua error. At 560×390 and Font 18, Analysis/Alerts remained readable. The native form visibly rejected reserve 75/readiness 80, then accepted restored defaults 20/80/runway 15.

**Observed native limitation:** in this actual build 71139 session, `issecretvalue(UnitPower("player",0))` returned true even out of combat. The addon correctly reported `power | restricted` and paused without forecasts. No alternative API, conversion or setting was used to bypass the restriction. The forecasting feature requires readable observations and cannot promise estimates in this restricted client state. This is a scoped observation of the exercised build/session, not a claim that every client always exposes or restricts mana the same way.

Native JSON export also opened without error and identified addon 1.2.0-beta.1, client 1.60.1/build 71139/Interface 16001/Lua 5.1, with an empty sessions array. The final missing-coverage correction displayed FSR-free time as unavailable while power was restricted. The final 24-pixel-stair grip visibly formed three diagonal strokes; a native drag resized the tracker from 580×460 to 650×510. The grip appearance changed without changing the existing resize behavior.

Final restoration returned Font 12, the main frame to 580×460 and its original saved point/offsets, and the closed export frame to saved 600×420. A local diagnostic confirmed session history remained 0. Only the selected addon runtime files were deployed after backup; no WTF/SavedVariables files or other addons were edited directly. No natural fight/group transition, intense-load performance, taint certification or accessibility qualification is established by this smoke check.

Primary API declarations were inspected in Gethe/wow-ui-source Forever branch at `d9c22e32cb240afb82bb2ecefbb78ef935333f59`, including frame sizing/clamping, EditBox font ownership APIs, FontString GetUnboundedStringWidth, group roster and UNIT_MAXPOWER. Current branch declarations do not alone prove every behavior on the exact native build. Native combat/API restrictions, event ordering, rendering, physical scale transitions, taint and measured performance remain scoped live checks.
