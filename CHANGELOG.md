# Changelog

## 0.81.3

Build 89 · 2026-12-26

- 新增 467 款离线贴纸，涵盖折叠屏手机、电脑、耳机、相机、车辆和日常用品等。
- 内建图示扩充至 200 款，丰富 Emoji 选择，支持按分类和关键词查找图标。相关反馈见 [#13](https://github.com/QuentinCrane/Valora/issues/13)。

## 0.81.2

Build 86 · 2026-12-26

- 改进批量提醒、WebDAV 备份状态显示和归档恢复时的图片处理。
- 优化资产搜索、排序、图标滚动和统计计算。

## 0.81.1

Build 85 · 2026-12-14

- 资产可标为「送人」，停止计时、移出持有总额，不产生售出收入。自定义状态可选择继续计时、停用或转出，并支持搜索与筛选。
- 打开主资产文件夹后，点按附加物品即可查看、编辑或更换图标，金额仍只计入主资产。
- 底部 Dock 略微上移。首页金额提示采用玻璃效果，两秒后自动收起。

## 0.81.0

Build 84 · 2026-12-14 · [中文更新说明](docs/v081_release_notes.md)

### Home and navigation

- Search and filters open from their own buttons in frosted panels and return to the same buttons when dismissed.
- Add-ons have individual icons and searchable names. A small arrow inside the parent opens a folder in the current card, list or sticker style. Choose a compact folder, a four-cell grid or a nine-cell grid per asset. Add-ons keep their existing cost inclusion settings and stay under their parent.
- Reduced the height and bottom gap of the Dock, aligned the add button and kept both clear of the system gesture area.
- Redesigned Settings with a searchable overview, grouped cards and consistent subpage navigation.
- Matched Settings controls to the home screen with round icons, pill-shaped selectors, highlighted menu choices and theme-aware switches. The glass softness slider previews its percentage while dragging and commits on release.

### Analytics

- The overview highlights net cost, investment and recoveries, the next two expiries and the three highest daily costs among active assets. Open an asset to act on it or view the full list.
- Moved historical charts and distributions to Trends and breakdowns. Checkups, lifecycle tools and snapshot comparisons are available under Asset review.

### Asset entry and image editing

- Grouped the cover, name, price and purchase date in one entry card. Goals, expiry reminders, add-ons, lifecycle status and notes expand on demand. Asset and wish editors share the same controls.
- Added tap-to-zoom on detail covers and tuned shared-element motion with damped springs. An optional Android build can use SharedView Kit for cover zoom. The standard build uses Flutter transitions.
- Reduced rebuilds and glass rendering work when the keyboard opens in creation and editing forms.
- Reorganized cropping, automatic and manual cutout, brush correction, outline controls and preview. A light blue canvas makes white edges visible.
- Aligned sticker previews and PNG output, guarded against transparent results and fixed rapid navigation that could leave a missing sticker after an icon change.
- Updated Simplified Chinese, Traditional Chinese and English labels. Existing records without folder settings load with a four-cell layout.
- Moved large pixel operations off the UI thread, corrected brush placement after zooming and prevented a second navigation pop when leaving during a save.

### Maintenance

- Removed the duplicate tutorial route, unused onboarding anchors, retired home widgets and redundant calculations. The active tutorial, data migration, restore and undo flows remain available.
- Consolidated date parsing and streamlined the debug build scripts, user guide, technical guide and pull request checklist. The Windows script now returns from Flutter commands and runs every build step.

Valora uses `liquid_glass_easy` for glass rendering, blur, refraction and rim highlights. See [third-party notices](THIRD_PARTY_NOTICES.md).

## 0.80.3

- Expanded Liquid Glass integration across the bottom navigation, add action, shared controls, sheets, tutorial panels, settings switches, and sliders, while retaining classic and reduced-motion paths.
- Updated crypto and AndroidX Core, Activity, and WorkManager dependencies to compatible stable releases.
- Preserved the arm64 release ABI filter with the current Flutter Gradle plugin so the APK does not advertise incomplete native libraries for other architectures.
- Updated `liquid_glass_easy` to 5.2.0 and migrated the Dock and page controls to its layout-driven lens and style APIs.

## 0.80.2

- Added a three-page first-launch welcome flow for fresh installs that introduces the brand, the daily-cost concept, and the four workspaces, then hands over to the existing tutorial prompt on the home screen.
- Added the `welcomeCompleted` setting so upgraded users and users who already saw the flow are never interrupted by it.
- Added local boot repair for legacy assets, wishes, and recovery records that reference removed categories, tags, or assets.
- Preserved affected records and removed only dangling relationships so a signed update can open the existing local database safely.
- Added regression coverage for the `data_invalid_reference` recovery path.
- Reduced main-thread work without behavior changes: per-asset day metrics (`serviceDays`, `dailyCost`) are cached per calendar day, empty home queries skip search-haystack construction, invariant localization lookups were hoisted out of per-asset loops, and the money formatter reuses a compiled thousands-separator pattern.
- Added guard tests that keep filtering, sorting, and cached day-metric results numerically identical to the eager computations.

## 0.80.1

This maintenance release closes the core reliability, performance, accessibility, localization, and release-provenance work tracked in the implementation plan.

- Hardened SQLite persistence, schema migration, backup/restore validation, WebDAV conflict handling, credentials, reminders, media flows, and wish conversion.
- Added generated Simplified Chinese, Traditional Chinese, and English localization resources with explicit locale routing.
- Added reproducible performance checks, lazy list surfaces, bounded glass effects, analytics caching, modular boundaries, and adaptive/accessible interactions.
- Hardened signed arm64 APK/AAB release provenance with pinned Actions, Dependabot, dependency notices, Pub SBOM, hashes, certificate fingerprints, and artifact attestation.
- Updated current documentation to distinguish implemented SQLite/ML Kit/Widget behavior from historical design notes.

## 0.80

This is the first experience-polish update after the v0.79 public release.

### Highlights

- Refined the liquid glass and fallback frosted-glass visual system, including shape refraction, Optical Border, capture clarity, button translucency, and reduced over-bright rim highlights.
- Upgraded the bottom Dock interaction with nonlinear press/drag magnification, smoother icon return motion, and animated liquid-glass lens participation.
- Restored Android predictive back behavior through Flutter's `PredictiveBackPageTransitionsBuilder` and reduced heavy transition effects on secondary pages.
- Improved onboarding so the tutorial starts only after user confirmation, records completion only after the final step, and behaves better on small screens.
- Added the `值谱｜轻量卡片` 2x1 Android widget and refreshed widget layouts, previews, size constraints, quick action cards, and HyperOS / MIUI compact variants.
- Polished sticker mode with a consistent light-mode paper-card style, subtle rotation, improved shadowing, and dark-mode cards that follow the app surface.
- Reduced release size by focusing release packaging on `arm64-v8a`, keeping only Chinese and English resources, and retaining minification and resource shrinking.

### Third-Party Notices

- Added `THIRD_PARTY_NOTICES.md` and README acknowledgement for `liquid_glass_easy` 2.0.1.
- Release notes should continue to disclose that Valora uses `liquid_glass_easy` for real-time liquid glass, refraction, blur, Optical Border, and dynamic lens rendering.

## 0.79

First public release of Valora.

- Added local-first asset lifecycle management with serving, retired, sold, and archived states.
- Added wish lists, analytics, export, backup, optional WebDAV / Nextcloud / JianGuoYun sync, and Android widgets.
- Prepared public project metadata, open-source documentation, Apache-2.0 license, NOTICE, contribution guide, security policy, and GitHub Actions checks.
