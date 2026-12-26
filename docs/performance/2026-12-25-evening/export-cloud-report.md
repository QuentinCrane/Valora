# Valora CSV/Markdown export candidate C+D

Public export code shape with the current local important statusLabel and gifted semantics substituted in the standalone model; actual current Windows source still requires the targeted Flutter/Android verifier. No export persistence, backup encryption, schema or OS share/write code changed.

## Correctness

114 complete export comparisons per verification and 60,000 randomized Markdown inline comparisons passed, including current custom statuses, quotes, formulas, Unicode, malformed surrogate edge cases, backslashes, Markdown specials and linebreaks. 28 formula/quote/newline security rows parsed through Python CSV; all fields and full UTF-8 CSV/MD bytes identical among initial A/B/C. D passed the same full and inline String-equality tests. Exact existing formula rule is preserved; no new claim of formula protection beyond that rule.

## Initial six fresh Dart AOT processes – median µs

A original, B reuses CSV formula regex and Markdown one-pass regex, C streams CSV rows and scans Markdown into StringBuffer. 21 samples per scenario, fixed deterministic clock to isolate computation. Results and counts match every scenario. Plain/short-heavy/full report paths included. B Markdown is rejected due heavy punctuation slowdown. C scanner was better for actual reports but slower on long dense punctuation. C CSV is selected for reduced intermediate row retention as well as repeatable typical CPU benefit.
| Scenario | A1 | B1 | C1 | C2 | B2 | A2 |
|---|:---:|:---:|:---:|:---:|:---:|:---:|
| perf / 5 / plain / csv | 19.16 | 18.39 | 17.40 | 17.01 | 17.36 | 20.54 |
| perf / 5 / plain / report | 36.33 | 35.73 | 30.53 | 30.46 | 35.40 | 37.36 |
| perf / 5 / heavy / csv | 21.89 | 21.16 | 19.67 | 21.21 | 19.64 | 21.99 |
| perf / 5 / heavy / report | 49.26 | 56.80 | 39.87 | 41.06 | 56.53 | 49.76 |
| perf / 24 / plain / csv | 84.47 | 73.94 | 76.01 | 79.47 | 75.20 | 84.29 |
| perf / 24 / plain / report | 211.63 | 199.56 | 188.17 | 187.19 | 205.81 | 212.00 |
| perf / 24 / heavy / csv | 101.86 | 87.74 | 89.79 | 90.67 | 87.67 | 97.79 |
| perf / 24 / heavy / report | 278.67 | 295.41 | 236.84 | 230.70 | 296.94 | 267.84 |
| perf / 80 / plain / csv | 294.33 | 250.87 | 262.77 | 254.97 | 247.20 | 296.07 |
| perf / 80 / plain / report | 641.63 | 576.50 | 547.67 | 535.97 | 602.40 | 668.63 |
| perf / 80 / heavy / csv | 346.03 | 305.83 | 313.40 | 298.37 | 306.10 | 351.67 |
| perf / 80 / heavy / report | 814.73 | 853.47 | 696.53 | 682.20 | 894.57 | 825.77 |
| perf / 240 / plain / csv | 888.83 | 760.08 | 783.92 | 772.42 | 768.25 | 920.92 |
| perf / 240 / plain / report | 1814.50 | 1708.17 | 1600.58 | 1633.75 | 1782.25 | 1932.92 |
| perf / 240 / heavy / csv | 976.25 | 928.92 | 929.17 | 919.25 | 934.67 | 1026.42 |
| perf / 240 / heavy / report | 2426.42 | 2546.50 | 2041.33 | 2055.00 | 2698.92 | 2428.75 |
| perf / 1000 / plain / csv | 3683.25 | 3254.00 | 3375.75 | 3356.50 | 3355.75 | 3810.00 |
| perf / 1000 / plain / report | 7853.00 | 7252.00 | 6786.00 | 6811.75 | 7694.25 | 8066.75 |
| perf / 1000 / heavy / csv | 5140.75 | 4694.50 | 4724.00 | 4568.25 | 4692.50 | 5115.75 |
| perf / 1000 / heavy / report | 10260.25 | 10978.75 | 8706.00 | 8718.75 | 11273.50 | 10326.75 |
| perf / 5000 / plain / csv | 20719.00 | 18174.00 | 18117.00 | 19232.00 | 18738.00 | 20969.00 |
| perf / 5000 / heavy / csv | 23578.00 | 21579.00 | 23154.00 | 23560.00 | 21796.00 | 25300.00 |
| inline / plainShort | 0.24 | 0.10 | 0.02 | 0.02 | 0.10 | 0.24 |
| inline / punctuationShort | 1.12 | 1.49 | 0.77 | 0.97 | 1.41 | 1.15 |
| inline / plainLong | 1.95 | 0.32 | 0.51 | 0.58 | 0.31 | 1.98 |
| inline / punctuationLong | 7.57 | 14.89 | 10.21 | 10.69 | 14.54 | 7.92 |

## Final A/D/D/A Markdown UTF-16 buffer – median µs

D keeps the same character mapping and only allocates Uint16List after encountering an escapable character or CR/LF; unchanged strings return as-is. Single pass and one buffer avoids regex callback or many intermediate substring allocations. D preserves surrogate units and CRLF two spaces.
| Scenario | FA1 | D1 | D2 | FA2 |
|---|:---:|:---:|:---:|:---:|
| perf / 5 / plain / report | 36.80 | 32.07 | 31.97 | 38.67 |
| perf / 5 / heavy / report | 50.41 | 36.96 | 34.76 | 50.34 |
| perf / 24 / plain / report | 210.19 | 196.20 | 200.34 | 222.19 |
| perf / 24 / heavy / report | 269.87 | 211.47 | 211.94 | 285.24 |
| perf / 80 / plain / report | 620.77 | 541.57 | 553.67 | 654.83 |
| perf / 80 / heavy / report | 794.03 | 590.17 | 615.53 | 827.03 |
| perf / 240 / plain / report | 1874.00 | 1642.75 | 1645.00 | 1898.33 |
| perf / 240 / heavy / report | 2349.58 | 1767.25 | 1906.17 | 2436.83 |
| perf / 1000 / plain / report | 7892.75 | 6970.75 | 7209.00 | 8146.50 |
| perf / 1000 / heavy / report | 10538.25 | 7599.75 | 7852.00 | 10185.25 |
| inline / plainShort | 0.27 | 0.03 | 0.03 | 0.25 |
| inline / punctuationShort | 1.16 | 0.24 | 0.24 | 1.14 |
| inline / plainLong | 2.63 | 0.79 | 0.80 | 2.52 |
| inline / punctuationLong | 8.10 | 2.62 | 2.70 | 7.80 |

## 23,000-assets wide CSV memory six fresh processes

Input output length 22,437,009 UTF-16 units; one CSV export each, whole-process peak not Dart heap retained bytes. A/B/C/C/B/A, same output fingerprint. Each process started from comparable fixture RSS.

| Run | Time ms | Initial RSS MiB | Final RSS MiB | Peak RSS MiB |
|---|---:|---:|---:|---:|
| MA1 | 1452.65 | 90.0 | 187.2 | 186.9 |
| MB1 | 1493.53 | 90.1 | 189.1 | 188.7 |
| MC1 | 1333.15 | 89.8 | 180.3 | 180.1 |
| MC2 | 1392.65 | 90.1 | 180.8 | 180.4 |
| MB2 | 1345.02 | 90.2 | 188.4 | 188.0 |
| MA2 | 1501.32 | 90.2 | 186.3 | 185.8 |

Selection C+D. C wide CSV RSS peaks ~180.1/180.4 vs A186.9/185.8MiB, B188.7/188.0. Ordinary reports C may reduce execution, final D avoids C dense punctuation micro-regression. These are cloud CPU/memory proxies, not yet actual Android; do not apply to real repository before local checks.
