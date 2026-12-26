# Actual Android follow-up: CSV regex reuse and daily aggregate

Both snapshots include already integrated Markdown D (not a new variable). Only original CSV formula regex is reused per export and included daily aggregate captures one date lazily per evaluation. Dedicated two-core Android profile, 4 fresh isolated launches; not physical phone or power measurement.

| Scenario | A1 median/P95 us | B1 | B2 | A2 | Output match |
|---|---:|---:|---:|---:|---|
| CSV / 24 / plain | 123.56/139.12 | 91.04/130.60 | 94.08/154.48 | 129.80/232.44 | True |
| CSV / 24 / heavy | 153.16/168.76 | 130.20/151.16 | 127.52/322.00 | 145.72/165.24 | True |
| CSV / 240 / plain | 1207.75/1462.58 | 1067.58/1235.33 | 849.92/926.92 | 1189.25/1284.50 | True |
| CSV / 240 / heavy | 1088.33/1500.33 | 967.33/1460.83 | 970.42/1805.42 | 1070.67/1158.67 | True |
| CSV / 1000 / plain | 3678.50/3810.75 | 3380.75/3664.00 | 3685.50/8146.50 | 3740.75/3907.00 | True |
| CSV / 1000 / heavy | 4556.75/5234.25 | 4528.50/5745.75 | 4451.50/5381.50 | 4720.00/5852.25 | True |
| CSV / 5000 / plain | 21659.50/22638.00 | 21240.00/24913.50 | 20449.50/30913.50 | 21914.00/22894.00 | True |
| CSV / 5000 / heavy | 26369.50/28618.50 | 24190.50/28258.50 | 25264.50/31995.50 | 26914.00/28895.50 | True |
| CSV-memory / 10000 | 151335.00/151335.00 | 143651.00/143651.00 | 149093.00/149093.00 | 143059.00/143059.00 | True |

Cumulative peak RSS MiB (one-call large CSV, not direct heap profile): 283.3, 296.4, 295.5, 284.8.

| AVG / 0 / mixed | 0.02/0.03 | 0.03/1.78 | 0.03/0.04 | 0.02/0.03 | True |
| AVG / 0 / ineligible | 0.02/0.04 | 0.03/0.03 | 0.03/0.04 | 0.02/0.03 | True |
| AVG / 0 / overflow | 0.02/0.02 | 0.03/0.09 | 0.03/0.04 | 0.02/0.03 | True |
| AVG / 5 / mixed | 0.90/1.04 | 0.33/1.19 | 0.31/0.33 | 0.77/0.93 | True |
| AVG / 5 / ineligible | 0.06/0.06 | 0.06/0.89 | 0.06/0.07 | 0.05/0.07 | True |
| AVG / 5 / overflow | 2.10/4.09 | 0.48/2.53 | 0.48/0.63 | 1.89/3.03 | True |
| AVG / 24 / mixed | 4.72/5.92 | 0.92/2.50 | 0.79/0.81 | 4.16/5.06 | True |
| AVG / 24 / ineligible | 0.25/0.36 | 0.18/0.19 | 0.20/0.20 | 0.23/0.27 | True |
| AVG / 24 / overflow | 11.01/13.46 | 1.24/1.36 | 1.94/2.12 | 9.57/12.51 | True |
| AVG / 80 / mixed | 16.30/32.25 | 1.87/3.57 | 2.73/5.25 | 14.35/16.70 | True |
| AVG / 80 / ineligible | 0.60/0.62 | 0.52/0.53 | 0.53/0.82 | 0.53/0.57 | True |
| AVG / 80 / overflow | 38.50/52.67 | 3.68/5.17 | 5.27/6.75 | 33.90/46.18 | True |
| AVG / 240 / mixed | 47.24/53.32 | 5.16/5.76 | 7.84/8.44 | 42.96/50.96 | True |
| AVG / 240 / ineligible | 1.44/1.44 | 1.60/1.64 | 1.48/1.48 | 1.44/1.44 | True |
| AVG / 240 / overflow | 110.64/149.92 | 10.20/12.84 | 17.36/20.60 | 104.04/124.76 | True |
| AVG / 1000 / mixed | 204.80/243.50 | 21.00/31.00 | 35.80/45.70 | 188.20/271.00 | True |
| AVG / 1000 / ineligible | 5.90/6.20 | 6.00/6.40 | 6.20/6.40 | 5.90/6.00 | True |
| AVG / 1000 / overflow | 483.30/583.30 | 46.90/71.20 | 100.40/123.50 | 457.50/550.90 | True |

Mismatches: []
