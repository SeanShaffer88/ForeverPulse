# ForeverPulse Changelog

## 1.3.0-beta.1 — 2026-12-03

- Preserve independent session cast capture and cadence when mana is unreadable. CASTS ONLY distinguishes useful cast tracking from paused resource forecasts.
- Show active-session count, full-duration casts/minute and sampled median/longest intervals; identify historical session selection and clear stale live cadence without an active session.
- Track cast, cost, mana and FSR capability provenance independently. Coalesce repeated failure transitions; resource failures do not erase eligible casts or force cast-chain gaps.
- Keep declared spell costs separate from actual observed resource spending. Unknown costs remain unknown; partial amounts are observed-only; complete coverage is required for full-session resource rates and FSR percent.
- Export schema 2 with nullable resource summaries and scoped gaps. Preserve old stored values and accept schema 1 as legacy/unqualified evidence.
- Share inert cadence fixtures between Lua and offline summaries. Reject incomplete required resource evidence in resource-derived offline benchmarks.
- Retain bounded logs, quiet visual alerts, standalone local review, native font/resize fixes and existing constraints on theorycrafting. No HUD, sound, practice engine or gameplay automation is added.
- Source regressions, offline/browser review and scoped native UI/keyboard checks passed. A fresh user fight and final release-artifact qualification remain pending; see docs/VERIFICATION.md.

## 1.2.0-beta.1 — 2026-12-03

- Add guarded API, tracking, UI and export boundaries with bounded fixed-code diagnostics. Restricted or missing observations produce gaps and partial quality instead of fabricated data.
- Add a continuous Live Solo Outlook for recent solo spending and stop-spending recovery, with empirical ranges, sample coverage and explicit learning/paused/unavailable states.
- Show paid casts per minute, five-second-rule free time and near-reset spends; distinguish unknown spell costs from free casts.
- Add atomic local visual-alert settings for reserve, next-pull readiness and optional short runway. Clear stale alerts when the outlook pauses.
- Retain detailed local events for the newest 16 sessions, capped at 512 per session, alongside 100 aggregate session summaries. Add schema-versioned JSON export and manual copy instructions.
- Bundle ForeverPulse-Offline.html for local recording review, filtered downloads, controlled paired dummy benchmarks and constrained candidate gear comparisons. Stat weights and gear results depend on explicit inputs and assumptions; incomplete searches remain labelled.
- Keep combat damage and other restricted metrics unavailable. No server, telemetry or gameplay automation is introduced.
- Correct the bottom-right resize grip to three visible diagonal pixel strokes without changing resize behavior.
- See docs/VERIFICATION.md for actual beta verification and remaining live-client qualification.

## 1.1.1-beta.2 — 2026-12-03 (implemented hotfix)

Implemented hotfix history; this heading does not assert a separately published release. Included in the subsequent beta scope.

- Remove the unsupported EditBox word-wrap method observed on Forever build 71139.
- Publish the export window only after successful construction; failed attempts can retry cleanly.
- Give Font its own row, enlarge session controls and align readable numeric columns at Font 18.
- Measure the title width and use compact KPI headings without shrinking text.
- Reject unsupported EditBox methods in offline mocks and exercise export construction, modes and retries.


## 1.1.1-beta.1 — 2026-12-03

Beta release for WoW Forever Interface 16001. Live-client compatibility, native UI behavior, taint and performance remain unverified.

- Reconcile mana once regardless of power/cast event order; preserve observed five-second-rule timestamps.
- Stop at group join, retain the solo portion, and resume a fresh session when leaving a group in combat.
- Page through every tracked spell; keep session controls separate and export text responsive to the Font slider.
- Enable bounded resizing, clamp restored sizes to the viewport, and end resizing when hidden.
- Add repeatable offline regression checks and CI; these do not certify live client behavior.

## 1.1.0

- Resize the tracker and export windows from their bottom-right corners.
- Adjust text size with a whole-number slider from 10 to 18.
- Save window sizes and text size between game sessions.
- Fit the layout to the window and let long export text scroll instead of cutting it off.
- Mark damage and wand details unavailable because WoW Forever does not let addons read that data.

## 1.0.4

- Fix the game error caused by trying to read restricted combat-log data.
- Keep mana and spell-cast tracking; mark damage and wand details unavailable instead of guessing.
