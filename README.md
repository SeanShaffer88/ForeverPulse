# ForeverPulse

**TL;DR:** ForeverPulse tracks your solo fights in WoW: Forever. It records mana gain and spend, five-second-rule time, and every spell you cast with its mana cost. It saves your last 100 sessions and can export any session as plain text, Markdown, or CSV.

Docs: [Features](FEATURES.md) · [Description](DESCRIPTION.md) · [Changelog](CHANGELOG.md)

## What it does

- Starts a session when you enter combat solo. It does not record in a party or raid.
- Tracks mana gained, mana spent, five-second-rule time, spell casts, and the mana cost of each spell.
- Opens the last session when combat ends.
- Saves up to 100 sessions in `ForeverPulseDB`.
- Exports a session as plain text, Markdown, or CSV.

## Version 1.1.1-beta.1

- Resize the tracker and export windows from the bottom-right corner.
- Change text size with the Font slider, from 10 to 18.
- Window sizes and text size are saved between sessions.

## Install

1. Close World of Warcraft.
2. Download `ForeverPulse-1.1.1-beta.1.zip` and unzip it.
3. Copy the `ForeverPulse` folder into the WoW Forever client's `Interface/AddOns` folder.
4. Start the game and enable **ForeverPulse** in the AddOns list.
5. Use `/fp` or `/foreverpulse` to open or hide the tracker.

Use `/fp clear` to delete the saved and current sessions. It asks you to confirm first.

## Notes

- The TOC targets WoW Forever interface **16001** (client build **1.60.1.71139**).
- Mana costs use the game's spell-cost API when available. Mana changes not linked to a spell cost are still counted in the session total.
- WoW Forever blocks addons from reading combat-log events. Per-spell damage, output-per-mana, and wand uptime cannot be read, so the addon shows them as unavailable instead of guessing.

## Files

- `ForeverPulse/ForeverPulse.toc` — addon metadata, interface 16001, version 1.1.1-beta.1
- `ForeverPulse/Data.lua` — session data and export helpers
- `ForeverPulse/Core.lua` — combat and mana tracking
- `ForeverPulse/UI.lua` — tracker and export windows

## License

MIT — see [LICENSE](LICENSE).

## Beta fixes and verification

Joining a group ends and saves the solo portion; leaving the group during combat starts a fresh solo session. Separate spell paging reaches every spell without changing session selection. Export text follows the Font slider. Resizing is explicitly enabled, with bounded restored sizes.

Offline verification and remaining live-client checks: [developer verification](docs/VERIFICATION.md). This beta targets Interface 16001. Live-client compatibility, native resizing, taint and performance remain unverified.
