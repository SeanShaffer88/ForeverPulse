# Offline verification

Run `npm ci --ignore-scripts --no-audit --no-fund`, then `npm test` with Node 22 or newer. Dependencies are pinned development tools only; distribute only the `ForeverPulse` addon folder. No Node dependency ships with the addon.

`luaparse` checks Lua 5.1 grammar, not a client-matched interpreter. Fengari executes Lua 5.3 semantic mocks of unchanged addon files. The mock supplies controlled clock, event ordering, power values, group membership and frame methods. Neither check establishes the exact Forever client Lua/API profile, native rendering, secure/taint behavior, physical UI scale transitions or performance. No live client was launched.

Accounting assumes a preceding observed loss within 0.4 seconds belongs to the successful cast up to its declared cost. A partial preceding match anchors that cast's full cost to the observed timestamp; later power updates consume only its remaining credit and do not extend the five-second window. Unmatched losses retain independent timestamps and deadlines. Joining a group saves the solo prefix at the first observed membership change; missed notifications cannot reconstruct the true earlier join timestamp.

The supported minimum UI viewport is 600 by 430 UI units (tracker minimum 560 by 390), with Font 10–18. Spell paging reserves a separate row above session controls. Saved sizes are clamped on creation; SetClampedToScreen keeps frame position reachable. Native display/scale changes and actual font glyph metrics remain live-client checks.

API declarations inspected from Gethe/wow-ui-source Forever branch at commit `d9c22e32cb240afb82bb2ecefbb78ef935333f59`:

- [Frame APIs: SetResizable, SetResizeBounds, SetClampedToScreen](https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_APIDocumentationGenerated/SimpleFrameAPIDocumentation.lua).
- [EditBox GetFont/SetFont](https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_APIDocumentationGenerated/SimpleEditBoxAPIDocumentation.lua).
- [GROUP_ROSTER_UPDATE](https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_APIDocumentationGenerated/PartyInfoDocumentation.lua).

These current branch declarations do not establish native behavior for the documented exact build 1.60.1.71139 / Interface 16001. Validate resizing, minimum-size Font 18 layout, all paging controls, export scrolling, combat transitions and taint on that client before claiming live qualification.

## Forever build 71139 correction

The beta.1 release was installed and loaded in WoW Forever 1.60.1 build 71139, Interface 16001, Lua 5.1. Its export window raised a real client error because EditBox has no `SetWordWrap` method. Offline mocks had incorrectly accepted unknown widget methods. The correction relies on native multiline EditBox wrapping constrained by width and publishes the shared export frame only after complete construction. EditBox mocks now allow only the explicitly exercised API and reject this unsupported method. A fault-injected builder test verifies failure propagation and a clean retry; the application does not suppress construction errors.

The revised minimum 560×390 tracker uses separate Font and spell-pager rows, larger session controls, measured title width and shared numeric column widths. Mock text metrics check bounds but do not certify native glyph rendering. Candidate live validation must be recorded separately before a new beta release. The original 34-assertion result belongs to beta.1; the correction's expanded suite result is recorded with its release evidence.

Font 18 live testing also showed `GetStringWidth()` can report a title already constrained by its old width. The title now reserves `GetUnboundedStringWidth()` before layout. Its declaration is present in [Forever FontString API documentation](https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_APIDocumentationGenerated/SimpleFontStringAPIDocumentation.lua). The regression models constrained versus natural width across a Font 12→18 transition; native recheck remains separate.
