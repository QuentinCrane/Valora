# Valora: lifecycle timeline on a two-core Android profile

Scope: CPU time of the production analytics card’s six-event query, not frame times, battery consumption or OnePlus Ace 5 hardware. Synthetic data only.

The baseline eagerly decorated every event. The candidate retains the original date/key ordering and formats just the selected rows, with no persistent cache or invalidation. Each row is checked in the complete-list hash.

## Method

Windows host, own two-core x86_64 Android emulator with 2560 MiB assigned, Flutter 3.50.1 Android profile (AOT), same synthetic data and same harness. Two fresh process starts for each APK, order A/B/B/A. Per workload and launch: 3 warmups, 21 timed calls to AppStore.lifecycleEvents(limit:6); time excludes startup, fixture construction, hashing and logging. P95 is the nearest-rank percentile. Values are per launch; process RSS collected after the full-list query is not transient allocation or power draw.

| Assets / recoveries | A1 median / P95 (ms) | B1 median / P95 | B2 median / P95 | A2 median / P95 |
|---|---:|---:|---:|---:|
| 24 / 12 | 0.210 / 0.909 | 0.251 / 0.747 | 0.233 / 0.338 | 0.240 / 0.773 |
| 80 / 40 | 0.788 / 1.216 | 1.186 / 1.777 | 1.119 / 1.995 | 0.995 / 1.566 |
| 240 / 120 | 4.152 / 9.263 | 4.820 / 8.545 | 5.770 / 9.404 | 4.012 / 5.710 |

fullHash and visibleHash match across all four runs at all three sizes (date, sort key, title, subtitle, icon, color). Regression tests cover arbitrary limits, negative limit errors, edits, and the rendered timeline card. No user stores, backup files or credentials were used.

## Reproduction

Run tooling/timeline_profile.dart as the Flutter Android profile entrypoint from each source revision. Use a separate application ID com.valora.assets.timelinebench for both benchmark-only APKs and set --dart-define=TIMELINE_PHASE=before or after. Do not install on top of the existing Valora app. Then call tooling/compare_timeline_profile.ps1 -Serial <test-device> -Before <baseline.apk> -After <candidate.apk> -OutFile timeline-ABBA.json. Raw individual samples are attached in timeline-ABBA.json.
