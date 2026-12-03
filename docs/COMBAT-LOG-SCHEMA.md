# ForeverPulse local combat-log schema, version 1

This frozen version-1 contract remains supported for existing imports as legacy/unqualified evidence. New exports default to [schema version 2](COMBAT-LOG-SCHEMA-2.md), which adds capability provenance, nullable resource summaries and scoped gaps. The version-1 field contract below is unchanged.

This is a frozen interface for addon JSON export and the standalone offline reviewer. It is a local record of readable mana/cast observations, not access to the client's restricted damage log. Damage, DPS, stat weights, benchmark results, and candidate gear are never inferred or fabricated in this format. Manual benchmarks and gear inputs belong to separate offline forms/data formats.

## Encoding and limits

UTF-8 JSON; one object; no executable content. Required keys are listed below. Unknown keys are rejected by the version-1 importer so mismatched formats fail visibly. Optional keys may be absent; nullable fields accept JSON `null`. Arrays must be dense. Every number must be finite. Times and amounts may have fractional values; counts and sequence values must be integers. Strings must contain no control characters except ordinary JSON whitespace escapes within assumption text.

Import limit: 2 MiB before parsing, nesting depth 16, 100 sessions, 8,192 events across the document, 512 events per session, 32 assumptions of at most 256 characters, spell labels at most 128 characters, identifiers/versions at most 64 characters. Validate depth iteratively after parsing; do not recursively traverse arbitrary input. Reject the document before replacing current reviewer state if any record fails validation. Render imported text as text, never HTML or code. Never execute Lua SavedVariables for import.

Detailed logs are retained for at most the newest 16 sessions; existing aggregate session history remains capped at 100. Older aggregate-only sessions export with an empty events array and `quality.partial: true`, because their detail is unavailable. At the per-session event limit, stop appending detail and increment a bounded omitted count while aggregates continue. No total is presented as fully observed after a data gap.

## Root object

| Key | Type / contract |
| --- | --- |
| `format` | Literal `"ForeverPulseCombatLog"` |
| `schemaVersion` | Integer `1` |
| `addonVersion` | Nonempty string, at most 64 characters; actual exporting addon version |
| `client` | Object described below |
| `sessions` | Array, 0–100 session objects; IDs unique within document |
| `assumptions` | Array of explanatory strings, 0–32 |

`client` requires `version` (string or null), `build` (string or null), `interface` (positive integer or null), and `lua` (string or null). Unknown identity is null, never a fabricated target identity. Build numbers are strings to preserve source representation.

## Session object

Required keys: `id`, `duration`, `summary`, `events`, `quality`.

- `id`: nonempty local opaque string, at most 64 characters. It must not contain player/account identifiers. It identifies this exported session, not a globally unique person.
- `duration`: finite seconds in [0, 604800].
- `summary`: exactly `manaGained`, `manaSpent`, `fsrSeconds`, `castCount`. Amounts are finite [0, 1e12], count integer [0, 2147483647], and FSR seconds [0, duration]. These are observed/accounted values; partial quality qualifies their completeness.
- `events`: ordered array of the event objects below. Sequence numbers strictly increase, timestamps never decrease, and each timestamp lies in [0, duration]. A sequence need not be contiguous when omissions are declared.
- `quality`: exactly `partial` (boolean), `omittedEvents` (integer [0, 2147483647]), `gaps` (integer [0, 2147483647]). `gaps` counts observed continuity interruptions, not an array. Nonzero omissions or gaps require partial=true. Partial may also indicate legacy/missing detail. Do not derive aggregate equality by summing detail when detail is partial.

## Event objects

Every event requires `sequence` (positive integer up to 2147483647), `t` (session-relative seconds), and `kind`. No absolute time or player identity is required.

| `kind` | Additional keys |
| --- | --- |
| `cast` | Required `spellId`: positive integer or null. Required `cost`: finite [0, 1e12] or null. Optional `label`: readable string, at most 128 characters. One event means one observed successful cast. Null cost means unknown, not free. |
| `mana` | Required `value`: finite [0, 1e12]. Required `delta`: finite [-1e12, 1e12]. Optional `max`: positive finite <=1e12; when present value<=max. Delta is the observed snapshot change, not proof of spell attribution. |
| `fsr` | Required `active`: boolean. This records a readable observed timing-state transition, not measured regeneration. |
| `gap` | Required `reason`: one of `missing-api`, `restricted`, `invalid-data`, `api-error`, `clock`, `overflow`, `context-reset`. Never include raw API values or exception text. |

Session-relative FSR events describe only transitions within that session. The continuous solo forecasting context may retain a prior spend timestamp outside that session; do not fabricate a cast at session time zero to represent it. Event detail and account reconciliation are different views: consumers must not add cast cost and negative mana deltas together as independent spending.

## Trust and interpretation

The export contains sanitized ordinary values only. No secret value, secret table, or raw error object may enter serialization, table keys, diagnostics, or string formatting. Present restricted observations as gaps/partial quality. A build declaration does not certify live compatibility.

The inert example is `tests/fixtures/offline/valid-log.json`. Its version/build values describe a synthetic fixture. It is not a captured player encounter, test result, or benchmark. Its event summary is deliberately simple; offline import must not convert it into damage or gear weights.
