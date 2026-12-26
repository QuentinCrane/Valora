# 2026-12-25 Android low-end performance validation

This directory records actual Windows-host Android Flutter profile tests on a dedicated two-core emulator (about 2.42 GiB guest memory), not a physical OnePlus Ace 5 or a battery test. The four isolated launches ran A/B/B/A, 88 scenarios per launch, all logical signatures/PNG hashes matched. Both source snapshots came from the current local checkout: original 383 Flutter tests and combined trial 386 tests passed.

Integrated into the worktree after guarded SHA-256 checks: daily-cost/days sorting and same-day cache correctness, asset searching including custom status and addon names, and capped widget-only counts preserving gifts/calendar-days/payloads. Three production source files and six regression fixture/test files; Git index unchanged. No push or issue closure.

Representative four-run median CPU timings (milliseconds; A1/A2 -> B1/B2):
- 240 assets, daily cost: 1.070/1.370 -> 0.436/0.447.
- 1000 assets, days: 3.675/3.673 -> 1.373/1.382.
- 1000 assets, search Chinese earphones: 2.236/2.172 -> 0.607/0.616.
- 240 assets, mixed widget payload: 0.238/0.231 -> 0.098/0.087.

Lifecycle timeline deferred-rendering was slower (240 assets 4.152/4.012 -> 4.820/5.770 ms); retained original. Sticker was initially deferred due combined-trial noise; a later dedicated PNG A/B/B/A with real current private brush strokes demonstrated matching SHA-256 for all six scenarios and stable large-image erase/restore benefit, so it was separately guarded and integrated. In the combined trial later A2 data inflated some sticker/widget timings, so use the original A1 and two B observations as conservative context, not an exaggerated speedup. No actual OS widget I/O or battery measurement.

Raw datasets and per-scenario reports are adjacent. Dedicated sticker data are sticker-special-ABBA.json and sticker-special-report.md. Actual 1800x1200 source is decoded at 1536x1024; no brush is approximately neutral (543/537 -> 544/521 ms), erase 492/496 -> 459/460 ms, erase+restore 551/544 -> 532/521 ms. Small 400x300 223/207 -> 220/205 ms. Peak process RSS 244.1/242.7 -> 240.3/240.8 MiB, but restore median RSS was higher; no overall phone memory claim. At actual decoded dimensions the redundant alpha arrays cost 3 MiB and erase-only snapshot 6 MiB per job; removing these allocations is deterministic.


Final actual local worktree regression after all four accepted changes: 386 tests passed (not only isolated trial). Source and prior Git index hashes were verified before and after writing. The four isolated profile APKs and full local regression logs are retained in ignored build/handoff, not distributed as the production app.
## Export rendering (later round)

The actual current-source before/after Android tests completed four 19-scenario launches, all output hashes matched. Actual Flutter targeted tests passed in both source snapshots: exact CSV reference (including current custom-status field, formula prefix, quotes, CR/LF) and 12,000 randomized Markdown inline values. Cloud exploratory tests also matched 114 complete exports + 60,000 randomized Markdown inline cases. Only Markdown D (lazy UTF16 buffer; existing backslash/CR/LF/Markdown mapping unchanged) has been accepted. At 240 heavy-markup assets the full report was 1.570/1.609 -> 0.996/1.011 ms; at 1000 heavy 6.501/6.491 -> 4.177/4.197 ms; long dense inline 6.63/6.75 -> 2.39/2.41 microseconds. CSV C streaming was rejected: 240 ordinary 0.936/0.938 -> 1.066/1.183 ms and the 10k process RSS peak increased in Android despite a cloud large-table improvement. Original CSV formula escaping, row build, persistence/encryption/backup and native file share stay untouched. Follow-up only tests regex reuse separately. No actual phone battery claims.

## Follow-up: aggregation and CSV regex reuse

Four isolated Android launches, 27 checks each; all exact CSV and aggregate results matched. Accepted daily-cost aggregate now captures the local date lazily once per eligible evaluation and uses the prior per-asset day cache. Empty, zero eligible, mixed eligibility, NaN/infinity/overflow, and ordinary finite output preserved. Mixed 24 assets 4.72/4.16 -> 0.92/0.79 us; 240 assets 47.24/42.96 -> 5.16/7.84 us; 1000 assets 204.8/188.2 -> 21.0/35.8 us. The all-ineligible 240 control 1.44/1.44 -> 1.60/1.48 us is approximately neutral; no actual power test.

Rejected CSV B regex reuse: median improved in many inputs but tail worsened in several runs (1000 plain P95 3.81/3.91 -> 3.66/8.15 ms; 5000 plain 22.64/22.89 -> 24.91/30.91 ms). Cumulative 10000-record process RSS 283.3/284.8 -> 296.4/295.5 MiB is unfavorable, though combined test RSS is not a heap-specific attribution. Original CSV remains unchanged; the accepted Markdown path remained present on both sides.

## Final regression and preservation

The actual local working tree after all six accepted optimizations passed **389/389 Flutter tests** in 50 seconds. The original staged-entry digest was unchanged before/after all writes. Existing user work was preserved. No production app installation, no remote push, and no issue closure. Logs and individual profile reports are retained with this handoff. A normal independent preview is constructed separately, using the ordinary app entrypoint; synthetic benchmark app APKs are not production-install previews.


## Trend chart trials (not merged)

Two exact-output Android trials were rejected despite a substantial default eight-sample benefit. V1 (27x4), in particular 240 mixed single-sample median 197.5/207.0 -> 409.8/384.5 us. V2 kept the original <=2 fold branch and passed the 384-case exact Flutter reference, but 240 mixed single-sample still worsened 206/198.7 -> 276.8/287.8 us across both B launches. Neither trial entered production. All 27x4 and 36x4 signatures matched; raw reports adjacent. V3 narrowly scoped only the private analytics snapshot path, leaving the public assetValueTrend function unchanged. All 33x4 Android signatures matched, actual analytics snapshot reference test passed (25 cases), and default 8 samples 1000 heavy improved 5.319/5.347 -> 1.886/1.856 ms. Actual one/two-day spans essentially neutral; nonetheless 240 simple public one-sample 161.5/154.0 -> 202.7/217.0 us and two-sample 196.3/197.2 -> 252.8/276.7 us regressed in both B launches, and end-of-run RSS rose modestly. V3 also rejected; do not claim a public performance regression was caused by a changed function because the public function is unchanged. Final production remains six accepted changes, 389 actual tests, and the verified normal ARM64 release preview.

Final normal-entrypoint smoke test: same current worktree app library, separate x86_64-compatible profile package; clean install on disposable emulator, launcher resumed, onboarding semantics and screenshot matched, no fatal startup runtime errors, then uninstalled. ARM64 release preview is independently package/ABI/v2-signature validated, not installed on physical hardware.
