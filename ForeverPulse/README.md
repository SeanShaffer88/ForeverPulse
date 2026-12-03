# ForeverPulse 1.1.1-beta.1

ForeverPulse is a World of Warcraft Forever addon for tracking solo combat sessions. It saves up to 100 sessions and reports mana gain and spend, five-second-rule time, spell casts, and spell mana costs.

Both windows can be resized from the bottom-right corner. Use the Font slider to change text size from 10 to 18; window sizes and font size are saved.

## Install

1. Close World of Warcraft.
2. Copy the `ForeverPulse` folder into the WoW Forever client's `Interface/AddOns` folder.
3. Start the game and enable **ForeverPulse** in the AddOns list.
4. Use `/fp` or `/foreverpulse` to open or hide the tracker.

The addon records fights when the character is not in a party or raid. It opens the last session when combat ends. Use **Export** to copy plain text, Markdown, or CSV from the export window. Use `/fp clear` to delete the saved and current session after confirming.

## Notes

- Session history is stored locally in `ForeverPulseDB`; it is limited to the latest 100 sessions.
- Mana costs use the game's spell-cost API when available. Mana changes not attributed to a spell cost are included in the session total.
- WoW Forever blocks addon registration for combat-log events. Per-spell damage, output-per-mana, and wand uptime are shown as unavailable rather than guessed.
- The TOC targets WoW Forever interface **16001** (client build **1.60.1.71139**).

## Beta fixes and verification

Joining a group ends and saves the solo portion; leaving the group during combat starts a fresh solo session. Separate spell paging reaches every spell without changing session selection. Export text follows the Font slider. Resizing is explicitly enabled, with bounded restored sizes.

Offline verification and remaining live-client checks: [developer verification](VERIFICATION.md). This is a beta for Interface 16001. Live-client compatibility, native resizing, taint and performance remain unverified.
