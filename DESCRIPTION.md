# ForeverPulse

Solo mana pacing and local performance review for WoW: Forever, Interface 16001.

**1.2.0-beta.1** adds a continuous Live Solo Outlook during combat and recovery. Recent Solo Pace estimates time to your reserve under continued observed spending. Stop Spending estimates time to next-pull readiness under observed recovery. Sample counts, timing, partial coverage and learning/paused/unavailable states explain when a forecast is useful. Empirical ranges are conditional observations, not guarantees.

Review paid casts per minute, five-second-rule free time and near-reset spends. Configure local visual reserve, readiness and optional short-runway alerts. Invalid threshold edits leave saved settings intact.

Keep 100 solo session summaries and page through historical spell counts and accounted mana. Costs unavailable from the API remain unknown. Detailed local events cover the newest 16 sessions, capped at 512 per session; omissions and gaps mark partial recordings. Export plain text, Markdown, CSV or JSON, then copy manually with Ctrl+C.

Open the bundled **ForeverPulse-Offline.html** in a browser to inspect local JSON recordings, filter events and save results. Controlled, manually stored dummy benchmarks can produce conditional stat weights for measured DPS or casts per 1,000 mana. At least three matched baseline/variant pairs are required per stat. Candidate gear search uses explicit weights, supported constraints and declared effect assumptions; incomplete searches are identified. These estimates do not establish universally optimal gear.

Both addon windows resize, and a saved Font slider supports sizes 10–18. Open with `/fp` or `/foreverpulse`; `/fp clear` asks for confirmation before deleting sessions.

WoW: Forever restricts damage-log access. Local records contain readable mana and cast observations; damage, output-per-mana and wand uptime remain unavailable. API guards, operation boundaries and bounded fixed-code diagnostics contain recoverable failures without a promise of error-free combat. No external server, telemetry, gameplay automation or executable SavedVariables import is used.

See [offline formats and assumptions](docs/OFFLINE.md) and [verification evidence](docs/VERIFICATION.md) for supported inputs, actual checks and remaining live-client qualification.
