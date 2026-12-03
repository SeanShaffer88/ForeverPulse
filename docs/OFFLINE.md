# Local combat review and controlled theorycrafting

Open `tools/offline/ForeverPulse-Offline.html` in a current desktop browser. The HTML is the complete application: no installation, server, account, network connection or telemetry. Open an addon JSON export or paste its text, then select a session. Imports replace the view only after every record validates. Closing the page discards its in-memory data; downloads occur only when selected. The page does not read Lua SavedVariables, local directories, cookies or account identifiers.

## Combat review

The importer explicitly accepts [combat-log schema version 1](COMBAT-LOG-SCHEMA.md) and [version 2](COMBAT-LOG-SCHEMA-2.md), including the 2 MiB UTF-8 bound, depth 16, 100 sessions, 8,192 total detailed events, 512 events per session, strict keys/enums, finite values, ordering and quality constraints. Unsupported formats fail visibly. There is no Lua interpreter or executable import.

Review observed mana, cast marks, five-second windows, aggregate mana gained/spent, time inside the five-second rule and cast count. Independent cadence reports the full-session cast rate and sampled median/longest intervals. Mana-only gaps preserve cast chains; casts/clock/context/detail gaps interrupt them. Zero-time intervals are retained. Aggregate-only or omitted detail is visibly partial. Casts at 1, 3 and 6 seconds in a ten-second session yield 18 casts/minute, median interval 2.5 seconds and longest interval 3 seconds, even with unavailable mana.

Schema 2 shows coverage separately for casts, costs, mana and FSR. Unavailable resources display as unavailable, never zero. Partial numeric resources are labeled observed subtotals; full-session resource rates and FSR percentage require complete coverage. Known declared spell costs and unknown-cost casts are separate from actual resource spending. Schema 1 is visibly legacy/unqualified: original numbers remain readable as stored subtotals, but are not promoted to complete capability coverage or used for full-duration resource rates. Cost and a negative mana delta may describe the same spend and are never added together as independent loss. No damage, DPS or causal stat weights are inferred.

FSR shading is hidden for unavailable/legacy coverage or a null FSR subtotal. Raw FSR events remain inspectable/exportable as unqualified transitions. Partial readable coverage permits only paired recorded windows, qualified in the legend; an open window is extended to session end only with complete FSR coverage.

Filter events by kind, page through detail and save the filtered CSV or validated recording JSON. Text cells beginning with spreadsheet formula characters are prefixed with an apostrophe; numeric negative deltas remain numbers. All imported labels are rendered as literal text. Synthetic examples are marked and contain no captured player data.

## Controlled stat benchmarks

Paste `ForeverPulseBenchmarks` version 1 JSON. The synthetic example supplies a complete template. The exact root keys are `format`, `schemaVersion`, `objective`, `trials`. Objectives are `damagePerSecond` and `castsPer1000Mana`.

Each trial requires:

| Field                    | Meaning                                                                                           |
| ------------------------ | ------------------------------------------------------------------------------------------------- |
| `pairId`                 | Nonempty identifier shared by one baseline and one variant                                        |
| `phase`                  | `baseline` or `variant`                                                                           |
| `stat`                   | The one changed stat name                                                                         |
| `stats`                  | All declared stat totals; 1–32 finite numeric entries                                             |
| `duration`               | Measured duration in seconds, positive and at most seven days                                     |
| `context`                | Exactly `target`, `build`, `character`, `rotation`, `buffs`, `durationRule`, all nonempty strings |
| `quality`                | Must be `complete`                                                                                |
| `conditionsDeclared`     | Must be `true`; user attests controlled conditions                                                |
| `totalDamage`            | Required only for the manually measured DPS objective                                             |
| `castCount`, `manaSpent` | Required only for the mana objective; both positive                                               |

All trial contexts must match, including build, target and character setup. Within each pair, declared stat keys and every unchanged stat must match, the changed stat must have a nonzero difference, and durations may differ by at most 1% of the longer trial. Each stat needs at least three complete replicate pairs. Mixed, missing, nonfinite and confounded measurements are rejected. There are at most 600 trials.

For mana efficiency, `context.rotation` must explicitly include `spell mix:` and declare fixed spell proportions, for example `spell mix: 70% spell 1, 30% spell 2; unchanged cadence`. Match those proportions, target and conditions across trials. Counts from unrelated rotations do not identify a stat effect. The tool cannot independently prove a player's declaration or detect undeclared equipment, talents, proc, latency or rotation differences. Record those controls honestly in the context, and repeat measurements when conditions change.

Manual benchmark format version 1 remains unchanged. A complete-quality declaration is the player's attestation, not verified addon capability coverage. Combat-log versions 1 and 2 are never accepted as benchmark inputs or converted into weights automatically. Partial trials, missing/null mana and unsupported formats are rejected.

Each pair yields `(variant objective − baseline objective) / (variant stat − baseline stat)`. DPS is manually supplied total damage divided by measured duration. Mana efficiency is casts per 1,000 spent mana. The reported weight is the median paired difference; its empirical range is the smallest to largest paired result, not a confidence interval. Save the derived result or copy weights into the gear form. Weights apply only near the measured context, stat ranges and objective; linear extrapolation can fail at breakpoints or interactions.

## Candidate gear search

Paste `ForeverPulseGear` version 1 with exactly `format`, `schemaVersion`, `objective`, `weights`, `items`. `weights` maps stat names to explicit finite objective-per-point values; deliberately use zero to ignore a stat. Items require `id`, `slot`, `stats`, with optional `name`, `uniqueGroup`, `twoHanded`, `fixedContribution`, `unsupportedEffects` (an array of explanatory strings). Candidate IDs are unique and a single candidate cannot fill two slots. Identical members of a `uniqueGroup` cannot coexist. Two-handed mainhands force an empty offhand.

Supported slots: `head`, `neck`, `shoulder`, `back`, `chest`, `wrist`, `hands`, `waist`, `legs`, `feet`, `finger1`, `finger2`, `trinket1`, `trinket2`, `mainhand`, `offhand`, `ranged`. Generic `finger` and `trinket` candidates can fill either corresponding slot. Enter separate IDs for two independently owned copies of a non-unique item. Only supplied slots are optimized; absent slots are not guessed.

The objective must match the weights' source. Score is `sum(stat × weight) + fixedContribution`. Missing stat weights exclude the candidate and produce a warning. Procs and set effects are excluded when listed in `unsupportedEffects` unless an explicit fixed contribution is provided. That contribution is a user assumption in the same objective units; set synergies and conditional procs are not simulated. Do not silently omit relevant effects from inputs.

At most 100 items, ten supplied candidates per slot and seventeen slots are accepted. Search yields to the browser, supports cancellation and stops after 100,000 visited nodes. A fully explored/pruned search reports the best valid set among supplied candidates under explicit assumptions. A capped or cancelled search reports “best found; search incomplete”; it may have found no valid set yet. No result establishes universally optimal equipment. Save results to preserve objective, configured slots, score, warnings, node count and completeness.

## Verification and development

Domain tests consume the actual `foreverpulse-engine` script extracted from the deliverable:

```text
node --test tests/offline/run.cjs
```

`tests/offline/load-engine.cjs` exposes `engine.importLog(text)`, `engine.validateLog(value)`, `engine.summarizeSession(session)`, `engine.deriveWeights(value)`, `engine.validateGear(value)` and `engine.optimizeGear(value, options)` to integration tests. Inputs are ordinary validated objects. `importLog` also applies parsing limits. `optimizeGear` supports `maxNodes` (1–100000), `yieldEvery` (1–4096), `cancelled()` and `onProgress(snapshot)`; its ordinary call defaults to the production bounds. None of these APIs starts background work on import.

Headless integration takes explicit development-only tooling and an installed Chrome executable, uses its own temporary profile and removes that profile after closing. It does not control the user's browser or WoW client:

The web keyboard checks cover native Tab/Shift+Tab focus order between navigation buttons, Enter activation and hidden panels, associated form labels, alert/status roles, visible focus outline and coverage-qualified SVG descriptions. These scoped checks do not establish screen-reader compatibility, assistive-technology behavior or WCAG conformance. There are no custom global key handlers or ARIA tab-pattern emulation.

```text
node tests/offline/browser.cjs --playwright ABSOLUTE_PLAYWRIGHT_CORE_DIRECTORY --chrome ABSOLUTE_CHROME_EXE --output ABSOLUTE_EVIDENCE_DIRECTORY
```

Development tooling used for this change: `playwright-core` 1.65.2, source `https://registry.npmjs.org/playwright-core/-/playwright-core-1.65.2.tgz`, npm integrity `sha512-aHu9F46Mx5ha9iiB+VLZMUUtex3PBw4am9MHptc0IXaJhz++6YXsH96eEyThwCwMkIUiB8TdZcwXqnb3xKDzmA==`. This dependency remains outside the shipped application. Browser tests cover import atomicity, hostile labels, no HTTP requests, downloads, benchmarks, constrained search and responsive width; they do not prove in-game compatibility or accessibility certification. Consult final task evidence for actual execution status.
