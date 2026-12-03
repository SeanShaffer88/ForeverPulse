# ForeverPulse Changelog

## 1.1.1-beta.2 — 2026-12-03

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
