# ForeverPulse UI module

The addon composes Overview, Spells, Alerts and the existing copy/help modal. Layout targets the supported minimum 560×390 window and Font slider 10–18. The user-selected design basis is the native World of Warcraft interface: stock dialog textures, faction-neutral borders, game fonts, stock gold buttons/close controls and native inputs/slider. No custom brand palette, faction insignia, copied game assets or additional runtime skin dependency is shipped.

## Module boundary and consumption

Load Safety, Data, Analytics, Core, UIPresentation, then UI through the TOC. UIPresentation.lua exposes only NS.UIPresentation. Import creates no frames, timers, global bindings or SavedVariables writes. The pure StatusText and ResourceText helpers accept already sanitized ordinary snapshots/values from the owning Core/Data boundary; they do not access game APIs or infer resource evidence. They must not be handed secret or unvalidated numeric values. Unknown/legacy resources remain Unavailable; partial amounts are labelled Observed only. A legitimate complete zero stays zero.

The keyboard binder is the one explicit host-adapter seam. BindThresholdKeys takes three ordered EditBoxes and injected save/restoreField callbacks. Calling it installs guarded widget callbacks through NS.RuntimeGuard; import does not bind anything. RuntimeGuard.Run and IsReadable must be available. Optional missing/erroring focus helpers are contained as diagnostics rather than aborting tracking. It does not intercept global keys, start background work or own persistence. UI.lua keeps construction, view selection, resizing, font ownership, session selection and atomic settings composition.

Consumption example inside the addon namespace, after sanitization:

~~~lua
local heading, explanation = NS.UIPresentation.StatusText(NS.GetAnalysisSnapshot())
headingText:SetText(heading)
explanationText:SetText(explanation)
local amount = NS.UIPresentation.ResourceText(session.manaSpent, session.capture.mana)
-- UI composition owns the widgets and the validated Core settings call.
local releaseFocus = NS.UIPresentation.BindThresholdKeys(inputs, {
    save = SaveValidatedAlertDraft,
    restoreField = RestoreOneSavedField,
})
~~~

The actual UI consumes these helpers. Developer tests load the real module from the selected addon path, including FOREVERPULSE_SOURCE extracted-package overrides; no duplicate presentation implementation is tested. Isolated import/keyboard cases are in tests/ui-presentation.lua, and composed form/view cases are in tests/ui-analysis.lua. Consult VERIFICATION.md for execution evidence; these file descriptions do not assert tests have run.

## Friendly states and local editing

Overview distinguishes no active fight, observed casts with unavailable mana, and missing/partial cast detail. Full-fight casts/minute and sampled intervals have separate meaning. Spells identifies the selected fight, shows only Spell/Casts/Known cost columns, qualifies older/partial resource evidence, and consumes only Data's declaredCostTotal for each cost cell. There is no actualSpent or baseCost multiplication fallback. Help explains that spell cost is declared API evidence, not measured resource spending; damage, output-per-mana, per-spell actual spending and wand uptime remain unavailable.

Selected tabs have brackets as well as borders. Alert inputs have labels, a native caret and a textual > focus marker. Saved, Unsaved changes and Not saved are text states. Tab/Shift+Tab wraps among the three fields; Enter uses the same validated save callback as Save alerts. Invalid input remains editable and focus moves to the offending field. Escape restores only that field from saved values, clears its focus, and preserves other drafts. Switching panels or hiding releases focus without saving. Focus helpers are restricted to threshold EditBoxes; export keeps its existing Escape and single-owner font behavior.

Help is a persistent click target in every view. Alerts hides Offline Review where Save alerts uses the same footer slot; Diagnostics, Help and Copy/Export remain available. Long explanations use the existing scrollable modal rather than a whole-window scrollbar or smaller text. The resize grip retains its 18×18 hit area and 24 drawn pixels, with no per-frame rebuilding.

## Native skin and font ownership

Primary source is the Forever branch pinned at d9c22e32cb240afb82bb2ecefbb78ef935333f59:

- [Backdrop.lua](https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_SharedXML/Backdrop.lua) defines BACKDROP_DIALOG_32_32. Both outer windows reference the base dialog background and neutral border, preserving tile/tileEdge, 32-unit tile/edge geometry and 11/12/12/11 insets. They are not color tinted. Inner composition does not add solid branded cards.
- [SharedUIPanelTemplates.xml](https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_SharedXML/Mainline/SharedUIPanelTemplates.xml) supplies UIPanelButtonTemplate, UIPanelCloseButton and UISliderTemplate. Native normal/hover/pressed/disabled skins remain template owned. InputBoxTemplate retains its existing keyboard callbacks and native border/caret.
- [SimpleButton API](https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_APIDocumentationGenerated/SimpleButtonAPIDocumentation.lua) documents the existing button font string, font-role setters and selected button state. The addon reuses that one template-owned label; it creates no overlapping custom label.
- [FontableFrameMixin.lua](https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_SharedXML/FontableFrameMixin.lua) demonstrates explicit CreateFont ownership and copying; [SimpleFont API](https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_APIDocumentationGenerated/SimpleFontAPIDocumentation.lua) defines CopyFontObject and font metrics.

During explicit UI construction, three bounded addon-owned font roles copy native normal/highlight/disabled objects. Immutable base metrics are recorded before scaling. The slider updates these owned roles once per scale; recursive font scaling skips their native button label. Hover and disabled states therefore use the same chosen size without changing shared GameFont objects. Fixed role names are reused across construction retries/module instances. Export EditBoxes retain their separate single-owner font correction. No font object is created during UIPresentation import.

Template declarations establish available source interfaces, not exact build 71139 rendering or keyboard behavior. Native textured backgrounds and state-dependent fonts cannot be qualified by a contrast ratio computed for a superseded flat palette. Scoped controller checks of minimum-size glyph bounds, native hover/disabled text, threshold keyboard focus, close controls and restored user settings are recorded in VERIFICATION.md; they do not establish broader accessibility or combat-performance qualification. No screen-reader, WCAG or operating-system accessibility qualification is claimed.

## Provenance and license

UIPresentation.lua and this composition are original ForeverPulse work, covered by the repository [MIT license](../LICENSE). No third-party UI framework, runtime dependency, game asset, raw screenshot or player log is embedded. Primary widget/keyboard API evidence and the verified native font/resize limits are retained in VERIFICATION.md and the approved task contract; declarations alone do not establish exact-build native behavior.
