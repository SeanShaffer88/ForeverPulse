# ForeverPulse

ForeverPulse helps solo mana users in WoW: Forever study combat pacing, plan recovery between pulls, and review their own local recordings. Version **1.3.0-beta.1** keeps observed cast cadence useful when mana is unavailable, with capability-aware exports and offline review.

Docs: [Features](https://github.com/SeanShaffer88/ForeverPulse/blob/main/FEATURES.md) · [Description](https://github.com/SeanShaffer88/ForeverPulse/blob/main/DESCRIPTION.md) · [Offline tools](https://github.com/SeanShaffer88/ForeverPulse/blob/main/docs/OFFLINE.md) · [Changelog](https://github.com/SeanShaffer88/ForeverPulse/blob/main/CHANGELOG.md) · [Verification](https://github.com/SeanShaffer88/ForeverPulse/blob/main/docs/VERIFICATION.md) · [UI module](https://github.com/SeanShaffer88/ForeverPulse/blob/main/docs/UI.md)

## Cast-first session analysis

During an active solo session, readable successful casts remain recorded even if mana is restricted. **CASTS ONLY** means cast capture continues while resource forecasts are paused. Analysis shows the active session’s cast count, casts per minute over its full duration, and sampled median/longest cast intervals. Legitimate same-time casts produce zero intervals. A mana-only interruption does not erase casts or break an otherwise intact cast chain.

No active session shows a fresh empty cadence view. The **Spells** tab labels historical selection explicitly and summarizes that selected session. Missing or interrupted detail remains partial; legacy records retain their values without being promoted to complete observations.

## Conditional mana outlook

The **Overview** tab follows your continuous solo mana observations, including recovery outside combat. Recent Solo Pace estimates time to your reserve threshold if the observed pace continues. Stop Spending estimates recovery to your next-pull mana target under the observed recovery conditions. Both display sample counts, observation windows, state and timing information. Ranges describe observed variation; they are not probability intervals or guaranteed outcomes. Learning, paused and unavailable states replace unsupported forecasts.

Review paid casts per minute, time outside the five-second rule and spends near the rule's reset. The **Alerts** tab controls local visual notifications: reserve and readiness alerts are enabled by default; short-runway alerts are optional. Reserve defaults to 20% mana, readiness to 80%, and runway to 15 seconds. Invalid edits leave saved thresholds intact.

## Session review and exports

- Record solo combat sessions. Joining a party or raid saves the solo portion; leaving during combat starts a fresh solo baseline.
- Keep up to 100 aggregate sessions. Detailed local events are retained for the newest 16 sessions, capped at 512 events per session. Overflow and observation gaps are marked as partial while aggregate tracking continues.
- Inspect historical spell counts and capability-qualified resources in the **Spells** tab. Full-session resource rates and FSR percentage require complete coverage. Partial records show labelled observed subtotals; unavailable or legacy resource metrics show N/A.
- Known declared spell costs appear as a separate subtotal, with lower-bound qualifiers where evidence is partial or legacy. Declared cost is not actual spent mana; missing costs are unknown, never free. Per-spell actual spending remains unavailable.
- Export a selected session as plain text, Markdown, CSV or schema-versioned JSON. Select the text and press **Ctrl+C**; the addon does not write local files or use a clipboard API.
- Resize both windows and choose text sizes from 10 to 18. Window position, sizes and font size persist.

## Offline review and theorycrafting

Open **ForeverPulse-Offline.html** from the release files in a desktop browser. Import or paste an addon JSON export to review mana, casts, five-second windows, cadence and detailed events. Save filtered CSV or validated JSON through explicit browser downloads. No server, account or network connection is needed.

New JSON exports use [schema 2](https://github.com/SeanShaffer88/ForeverPulse/blob/main/docs/COMBAT-LOG-SCHEMA-2.md), with explicit cast/cost/mana/FSR capability states, nullable unknown resources and scoped continuity gaps. The reviewer also accepts existing [schema 1](https://github.com/SeanShaffer88/ForeverPulse/blob/main/docs/COMBAT-LOG-SCHEMA.md) recordings as legacy/unqualified evidence. It never converts unknown resources to zero.

The tool can derive conditional stat weights from manually stored, controlled dummy benchmarks: at least three matched baseline/variant pairs per stat, with matching conditions and one changed stat. Objectives are manually measured DPS or casts per 1,000 mana. Ordinary addon mana/cast recordings cannot establish damage or causal stat weights. Resource-derived benchmarks reject incomplete or unavailable required resource evidence.

Supply candidate gear and explicit weights to search for the best valid set under those inputs. The search respects supported slot, unique-item and two-hand constraints; capped or cancelled searches report incomplete results. Procs, set effects, interactions and undeclared changes are not simulated. Results do not establish universally optimal gear. See [offline formats and assumptions](https://github.com/SeanShaffer88/ForeverPulse/blob/main/docs/OFFLINE.md).

## Install

1. Close World of Warcraft.
2. Download and extract `ForeverPulse-1.3.0-beta.1.zip`. For offline review, also download the standalone `ForeverPulse-Offline.html` release asset (or use its copy under `tools/offline` in a full package).
3. Copy its `ForeverPulse` folder into the client's `Interface/AddOns` folder.
4. Start WoW: Forever and enable **ForeverPulse**.
5. Use `/fp` or `/foreverpulse` to open or hide the window.

Use `/fp clear` to delete current and saved sessions after confirmation. Keep the standalone HTML file outside the AddOns folder for convenient offline review.

## Compatibility and resilience

The addon targets WoW: Forever Interface **16001**; the observed client baseline is build **1.60.1.71139**. Missing, failing and restricted APIs produce fixed diagnostics and gaps rather than fabricated measurements. Tracking, rendering and export operations have separate error boundaries. This containment reduces disruption; it does not guarantee error-free behavior in every encounter.

WoW: Forever restricts combat-log access. These local logs contain readable mana and spell-cast observations, not a complete damage combat log. Damage per spell, output-per-mana and wand uptime remain unavailable. No gameplay automation, chat transmission, external server or telemetry is added.

Actual offline and live-client evidence, and checks still outstanding for this beta, are recorded in [verification](https://github.com/SeanShaffer88/ForeverPulse/blob/main/docs/VERIFICATION.md). Mock tests do not qualify live-client taint or intense-combat performance.

## Source modules

`Safety.lua` contains API guards and bounded diagnostics; `Data.lua` owns snapshots and serialization; `Analytics.lua` calculates the continuous solo outlook; `Core.lua` handles game events and persistence; `UI.lua` renders views and export controls. The standalone reviewer is in `tools/offline/ForeverPulse-Offline.html`.

## License

MIT — see [LICENSE](https://github.com/SeanShaffer88/ForeverPulse/blob/main/LICENSE).
