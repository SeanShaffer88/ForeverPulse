# ForeverPulse local combat-log schema, version 2

Version 2 preserves observed casts independently of unavailable resources. The importer explicitly accepts versions 1 and 2; version 1 retains its exact original shape and is displayed with legacy/unqualified capability provenance. Version 2 never reinterprets a declared spell cost as actual mana spent. Neither schema contains measured damage.

Encoding, ordinary-object rules, root/client keys, event ordering, reason codes, number/string bounds and import limits are unchanged from [schema 1](COMBAT-LOG-SCHEMA.md): UTF-8 JSON, 2 MiB, depth 16, 100 sessions, 512 events/session, 8,192 total events, duration 0–604800, amounts 0–1e12, counts/sequences at most 2147483647. Unknown keys and versions are rejected before replacing reviewer state.

Root keys remain exactly `format`, `schemaVersion`, `addonVersion`, `client`, `sessions`, `assumptions`. `format` is `ForeverPulseCombatLog`; `schemaVersion` is `2`. Each session retains exactly `id`, `duration`, `summary`, `events`, `quality`.

## Summary and capability coverage

`summary` requires exactly:

| Key                       | Contract                                                                               |
| ------------------------- | -------------------------------------------------------------------------------------- |
| `manaGained`, `manaSpent` | Finite amount or null, qualified by `capture.mana`                                     |
| `fsrSeconds`              | Finite seconds between 0 and duration or null, qualified by `capture.fsr`              |
| `castCount`               | Nonnegative integer; observed successful casts, independently of resource availability |
| `knownSpellCostTotal`     | Finite nonnegative declared-cost subtotal; never actual mana spent                     |
| `unknownCostCasts`        | Integer between 0 and castCount; unknown does not mean free                            |

`quality` requires exactly `partial`, `omittedEvents`, `gaps`, `capture`. The first three fields retain schema-1 bounds. `capture` requires exactly `casts`, `costs`, `mana`, `fsr`, each one of `complete`, `partial`, `unavailable`, `legacy`. Any noncomplete dimension, omitted events or gaps requires `quality.partial: true`. Overall partial resource coverage does not automatically invalidate independently complete cast evidence.

Recorded cast/gap counts cannot exceed their aggregate count. Complete cost evidence cannot contain a recorded unknown cost. A mana gap conflicts with complete mana/FSR coverage; casts gaps conflict with complete cast coverage; clock/context gaps conflict with complete cast/mana/FSR coverage. Detail gaps qualify sampled detail while safe aggregate capture may remain complete.

For each resource dimension, complete requires numeric values; unavailable and legacy require null. Partial permits a numeric observed subtotal only when readable coverage exists, otherwise null. Mana gained and spent must both be numeric or both null. Complete costs require zero unknown-cost casts. Null values must never become zero through import, display or rate calculation. Legacy saved numeric quantities remain preserved by the addon, but exported legacy resources are null. Schema-1 numeric values remain readable and explicitly unqualified.

Full-session resource rates and FSR percentage require complete coverage in their own dimension. Partial numeric subtotals remain useful observations but do not establish a full-duration rate. Known declared costs and unknown-cost cast counts are displayed separately.

## Events and cadence

All schema-1 event shapes remain unchanged except `gap`, which now additionally requires `scope`, one of `mana`, `casts`, `clock`, `context`, `detail`. Null cast IDs and costs are still supported. A cost-only unknown does not interrupt a readable cast chain.

Cast rate is aggregate `castCount * 60 / duration` when duration is positive, otherwise unavailable. Sampled intervals use recorded cast timestamps, include legitimate zero intervals, and never bridge casts/clock/context/detail gaps. Mana-only gaps preserve cast chains. A schema-1 gap has unknown scope and conservatively breaks the chain. Median and longest intervals are unavailable when no interval is sampled. Cadence detail is partial for noncomplete/legacy cast coverage, omissions, an interrupted cast chain, or fewer recorded casts than aggregate count.

`tests/fixtures/offline/valid-log-v2.json` is an inert casts-only example. `tests/fixtures/offline/cadence-v2.json` contains shared Lua/browser parity cases with exact canonical sessions and expected cast count, duration, full-session rate, interval count, median, longest interval and partial flag. These synthetic fixtures establish no live client behavior.

Manual `ForeverPulseBenchmarks` version 1 is a separate format. Combat logs of either version are rejected as benchmark inputs. Existing manual complete-evidence and controlled-condition declarations remain attestations, not proof of addon capture coverage. Incomplete/partial trials, null resource measurements and wrong formats cannot yield resource weights.
