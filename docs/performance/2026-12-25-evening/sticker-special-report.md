# Specialized actual Android sticker PNG ABBA

Current production private brush logic, 2-core emulator with current 1536 cap. Four clean installs, 1 warmup + 5 measured complete PNG renders each, scenario exact PNG SHA256 across runs.

| Scenario | A1 median/P95 ms | B1 | B2 | A2 | Matching |
|---|---:|---:|---:|---:|---|
| (400, 300, 'none') | 223.42/276.80 | 219.51/272.81 | 204.66/274.54 | 206.66/248.57 | yes |
| (1024, 768, 'none') | 347.34/352.86 | 344.90/358.81 | 341.33/347.66 | 347.32/352.06 | yes |
| (1024, 768, 'erase') | 339.48/347.30 | 332.34/347.13 | 330.01/336.27 | 340.38/341.38 | yes |
| (1800, 1200, 'none') | 542.80/562.00 | 543.73/557.48 | 521.31/530.81 | 537.39/550.93 | yes |
| (1800, 1200, 'erase') | 491.72/547.01 | 458.88/516.38 | 459.90/510.75 | 495.67/550.35 | yes |
| (1800, 1200, 'restore') | 551.31/556.57 | 532.03/534.70 | 520.70/546.58 | 544.33/551.43 | yes |

Whole-process cumulative RSS peak MiB: 244.1, 240.3, 240.8, 242.7. Not a direct count of Dart arrays or per-stage memory.
