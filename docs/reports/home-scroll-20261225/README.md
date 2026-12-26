# Home scrolling: segmented profile, 2026-12-25

Decision: do not add the experimental overview-card repaint boundary. Both themes remain unchanged. No production code or stored user data changed. This is a performance investigation, not a new build for users.

Two-core Android 36 x86_64 read-only emulator, 2560 MB configured, host GPU, Flutter 3.50.1 Profile/AOT. Actual AssetHomePage mounted in a synthetic AppScope + Scaffold rather than the full app shell (32 assets / 16 recoveries). Equal 48 dp oscillations (8 round trips, 250 ms each direction) at scroll offsets 0-48 and 400-448. At the upper segment the search button is visible or partially clipped; at the lower segment it is wholly outside the viewport. Recorded actual button center Y and frame counts. Near vs far changes visible CONTENT as well as position, so the difference does not isolate blur. Initial two baseline runs (seg-run files) showed considerable latency variance; do not confuse them with the controlled ABBA comparison or the earlier 320 dp Classic entry-and-scroll measurement.

A = original. B = exactly one RepaintBoundary around the AssetOverviewCard in HomeHeroHeader; this does not remove or reduce any blur, recolor a card, or change settings. No compile or subsequent code editing during measurement runs. A, B, B, A were separately installed and started on the same emulator. Application process was cold; host caches were not reset. Values below are worst-5% threshold (raster P95, milliseconds), not end-to-end FPS or power.

| Theme / segment | A1 | B1 | B2 | A2 |
|---|---:|---:|---:|---:|
| Classic upper | 26.44 | 22.87 | 18.73 | 17.98 |
| Classic lower | 17.16 | 21.71 | 16.93 | 3.62 |
| Liquid upper | 19.34 | 25.50 | 17.41 | 19.92 |
| Liquid lower | 16.84 | 17.31 | 3.08 | 3.74 |

The candidate was slower than the first liquid upper baseline in B1 and faster in B2, while the classic upper original was fastest on its last run. Lower-segment variability is also large. No reproducible gain established; do not ship or claim an improvement. DLL/SDK/DB code untouched. No physical Ace 5 frame time or battery measurement. No production regression suite rerun for a discarded candidate. Files: segmented_home_1415.dart (entry point); seg-ABBA-1415.json (unrounded microseconds, per-run frames, budgets and screen coordinates); two original exploratory captures. The on-device benchmark package is com.valora.assets.lowendbench, independent of the production app.
