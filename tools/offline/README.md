# ForeverPulse offline tools

Open `ForeverPulse-Offline.html` directly in a current Chromium or Firefox browser. This single file includes its engine, interface, styles and synthetic examples. It uses no server, network requests, telemetry, third-party scripts or external runtime. Nothing runs until you open the page, and no recording is loaded until you select or paste it.

See `../../docs/OFFLINE.md` for schemas, controls, assumptions and verification commands. Domain logic is exposed as the small immutable `globalThis.ForeverPulseOffline` interface so tests load the same shipped engine rather than a second implementation. Its import and analysis functions have no persistence or network side effects; `optimizeGear` yields asynchronously and accepts explicit cancellation/progress callbacks.

Original project code, covered by the repository's root license. No third-party code or assets are embedded. Development-only browser testing uses separately installed Playwright; it is not included in the deliverable.
