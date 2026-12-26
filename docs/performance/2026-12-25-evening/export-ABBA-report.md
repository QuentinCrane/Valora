# Actual Android Valora export A/B/B/A

Current real source snapshots, dedicated two-core emulator, clean isolated package install each launch. Time only building CSV/Markdown strings and inline text; not native share/backup I/O. Same data, report timestamp normalized only for hash.

| Scenario | A1 median/P95 µs | B1 | B2 | A2 | Output match |
|---|---:|---:|---:|---:|---|
| export / 24 / plain / csv | 137.96/209.92 | 119.00/141.80 | 108.28/300.32 | 141.32/240.12 | True |
| export / 24 / plain / report | 180.88/217.24 | 133.64/150.68 | 131.56/146.08 | 187.80/204.44 | True |
| export / 24 / heavy / csv | 162.00/177.16 | 133.28/151.68 | 140.56/155.12 | 156.28/176.08 | True |
| export / 24 / heavy / report | 283.32/319.16 | 155.24/174.16 | 153.28/179.08 | 284.88/321.88 | True |
| export / 240 / plain / csv | 936.00/1320.67 | 1066.42/1335.17 | 1183.08/1276.42 | 938.42/1003.67 | True |
| export / 240 / plain / report | 1068.67/1144.50 | 844.17/927.50 | 876.08/922.08 | 1066.08/1139.50 | True |
| export / 240 / heavy / csv | 1084.50/1117.00 | 972.67/1030.08 | 985.50/1051.83 | 1080.58/1121.08 | True |
| export / 240 / heavy / report | 1570.08/1617.42 | 995.75/1038.58 | 1010.92/1075.00 | 1608.67/1796.08 | True |
| export / 1000 / plain / csv | 3748.75/3908.25 | 3460.25/3669.00 | 3651.00/3856.25 | 3972.50/4471.00 | True |
| export / 1000 / plain / report | 4470.50/4603.25 | 3553.50/3828.50 | 3602.00/3870.75 | 4437.75/4674.75 | True |
| export / 1000 / heavy / csv | 4559.75/5389.75 | 4184.00/4873.25 | 4506.75/5352.50 | 4662.50/5589.25 | True |
| export / 1000 / heavy / report | 6501.00/6776.50 | 4177.25/4354.75 | 4197.00/4404.75 | 6491.00/6684.25 | True |
| export / 5000 / plain / csv | 21948.00/22305.50 | 19226.00/21660.50 | 19834.00/21524.50 | 22631.50/23851.00 | True |
| export / 5000 / heavy / csv | 26113.00/27841.00 | 23135.50/25036.00 | 24322.00/26040.00 | 26317.50/27704.00 | True |
| inline / plainShort | 0.20/0.51 | 0.03/0.04 | 0.03/0.03 | 0.20/0.48 | True |
| inline / punctuationShort | 1.14/1.60 | 0.25/0.30 | 0.26/0.34 | 1.12/1.44 | True |
| inline / plainLong | 1.38/1.66 | 0.39/0.43 | 0.40/0.43 | 1.37/1.62 | True |
| inline / punctuationLong | 6.63/7.06 | 2.39/2.64 | 2.41/2.93 | 6.75/7.06 | True |
| memory / 10000 | 134339.00/134339.00 | 125228.00/125228.00 | 125304.00/125304.00 | 134473.00/134473.00 | True |

Large CSV one-call memory proxy; output units 9671874. Whole-process cumulative RSS peak MiB: 288.5, 293.9, 292.7, 289.2. Initial RSS: 231.6, 229.8, 232.9, 232.8. Final RSS: 288.5, 293.9, 292.7, 289.2. Not a direct heap profile.


Output mismatches: []
