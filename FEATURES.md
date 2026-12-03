# ForeverPulse — Features

Version **1.2.0-beta.1**, for WoW: Forever Interface **16001**.

## Continuous solo outlook

- Live Analysis works during solo combat and recovery outside combat; historical session selection does not change its observation window.
- Recent Solo Pace estimates time to a configurable reserve if recent observed spending continues.
- Stop Spending estimates time to a configurable next-pull readiness target if observed recovery continues without spending.
- Learning, ready, paused and unavailable states expose insufficient or interrupted observations. Sample counts, observation windows and as-of information qualify forecasts.
- Empirical ranges describe observed rate variation, not confidence intervals or guaranteed recovery times.
- Paid casts per minute, time outside the five-second rule and near-reset spends help players inspect resource pacing. Gaps mark partial coverage.

## Local visual alerts

- Reserve and next-pull readiness alerts default to enabled; short-runway alerts are optional.
- Defaults: reserve 20%, readiness 80%, runway 15 seconds.
- Reserve accepts whole percentages 0–90; readiness accepts 10–100 and must be at least reserve + 10. Runway accepts 5–120 seconds.
- Apply validates the complete edit before saving. Invalid numbers or ordering display a reason and preserve saved settings.
- Alert hysteresis and a cooldown limit repeated notifications. Paused or unavailable outlooks clear stale alerts.
- Alerts provide visual information only; they do not cast spells or change rotations automatically.

## Solo sessions and spell review

- Start sessions in solo combat. Group joins save the solo prefix; leaving a group during combat starts a fresh baseline.
- Keep up to 100 aggregate sessions, with separate history navigation in Spells.
- Page through every recorded spell and inspect cast counts and observed/accounted mana.
- Unknown spell costs display as unavailable. Missing API costs are not treated as zero-cost spells.
- Track mana gained, mana spent and observed five-second-rule time. Readable mana changes not matched to a spell remain part of session accounting.

## Bounded local logs and exports

- Keep detailed events for the newest 16 sessions, capped at 512 events per session. Overflow records omissions; interrupted observations record gaps. Aggregate tracking continues with partial-quality markers.
- Export selected sessions as plain text, Markdown, CSV or versioned JSON.
- JSON records readable casts, mana changes, five-second-rule transitions and quality gaps. Older aggregate-only sessions export empty detail with partial quality.
- Copy manually with Ctrl+C. The addon writes no files and uses no clipboard or external server API.
- Fixed-code diagnostics expose bounded operation/reason counters without raw exceptions or private API values.

## Standalone offline tools

- Open `ForeverPulse-Offline.html` directly in a desktop browser; import or paste a local JSON export.
- Review mana, casts, five-second windows, cadence summaries and filtered event detail. Gaps interrupt chart/cadence continuity.
- Save filtered CSV, validated logs and calculated results through explicit local downloads.
- Imports enforce schema, ordering, finite-value and resource bounds before replacing the current view. Labels render as literal text.
- Derive median paired stat effects from at least three controlled baseline/variant dummy pairs per stat. DPS requires manually measured damage; mana efficiency uses a declared fixed spell mix.
- Compare candidate gear using supplied objective weights and explicit assumptions. Respect supported slots, unique-item groups and two-hand/offhand constraints; expose unsupported effects and incomplete searches.
- No network, server, account, telemetry, executable SavedVariables import or universal optimal-gear claim. See [offline documentation](docs/OFFLINE.md).

## Windows and commands

- Tracker and export windows resize from the bottom-right corner; export text scrolls.
- A whole-number Font slider supports sizes 10–18. Window sizes, position and font size persist.
- `/fp` or `/foreverpulse` opens or hides the window.
- `/fp clear` deletes saved and current sessions after confirmation.

## Limits and verification

Restricted combat-log access prevents per-spell damage, output-per-mana and wand uptime measurements. Offline benchmarks accept explicit player measurements; they do not recover those values from addon observations. Missing, failing or restricted APIs produce gaps or unavailable states. Error boundaries reduce disruption but cannot promise that every encounter is error-free.

See [verification](docs/VERIFICATION.md) for the actual checks run and remaining live-client, taint and performance qualification. Synthetic fixtures and offline mocks are not captured encounters or proof of intense-combat behavior.
