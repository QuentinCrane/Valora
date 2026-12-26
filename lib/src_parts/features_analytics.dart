part of '../main.dart';

class AnalyticsHomePage extends StatelessWidget {
  const AnalyticsHomePage({super.key});

  @override
  Widget build(BuildContext context) {
    final store = context.store;
    final snapshot = store.analyticsSnapshot;
    final active = _activeCosts(snapshot);
    final due = store.dueSoonAssets(limit: store.assets.length);
    final empty = store.assets.isEmpty;
    return SliverPageFrame(
      scrollKey: const PageStorageKey<String>('valora.analytics'),
      sections: [
        (_) => ValoraPageTitle(tr('analytics.title')),
        (_) => const SizedBox(height: 16),
        (_) => TutorialTargetAnchor(
          id: 'analytics.core',
          child: empty
              ? EmptyStateCard(
                  icon: '📦',
                  title: tr('analytics.noAssets'),
                  subtitle: tr('analytics.emptyHint'),
                  actionLabel: tr('home.addAsset'),
                  onAction: () => Navigator.push(
                    context,
                    softRoute(const ComposePage(initialTab: ComposeTab.asset)),
                  ),
                )
              : _CostSummary(store: store),
        ),
        if (due.isNotEmpty) ...[
          (_) => const SizedBox(height: 12),
          (_) => _AnalyticsAssets(assets: due, expiry: true),
        ],
        if (active.isNotEmpty) ...[
          (_) => const SizedBox(height: 12),
          (_) => _AnalyticsAssets(assets: active),
        ],
        (_) => const SizedBox(height: 12),
        (_) => TutorialTargetAnchor(
          id: 'analytics.lifecycle',
          child: AppCard(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            child: Column(
              children: [
                if (!empty) ...[
                  const _ReportLink(review: false),
                  const Divider(height: 1, indent: 50),
                ],
                const _ReportLink(review: true),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _CostSummary extends StatelessWidget {
  const _CostSummary({required this.store});
  final AppStore store;
  @override
  Widget build(BuildContext context) {
    final snapshot = store.analyticsSnapshot;
    Widget amount(double value, double size) => FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: Text(
        money(value, store.settings),
        style: TextStyle(
          fontSize: size,
          height: 1.2,
          fontWeight: FontWeight.w600,
          letterSpacing: -.4,
        ),
      ),
    );
    Widget stat(String label, double value) => Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(fontSize: 13, color: kMuted)),
          const SizedBox(height: 4),
          amount(value, 18),
        ],
      ),
    );
    return InkWell(
      borderRadius: BorderRadius.circular(22),
      onTap: () => showAnalyticsSummaryDetail(context, store),
      child: AppCard(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    tr('analytics.netCost'),
                    style: const TextStyle(fontSize: 16),
                  ),
                ),
                const Icon(Icons.chevron_right_rounded, color: kMuted),
              ],
            ),
            const SizedBox(height: 4),
            amount(snapshot.lifecycleNetConsumption, 32),
            const SizedBox(height: 16),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                stat(tr('analytics.totalInvested'), snapshot.totalPurchaseCost),
                const SizedBox(width: 12),
                stat(
                  tr('analytics.valueRecovered'),
                  snapshot.lifecycleRecoveredValue,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _AnalyticsAssets extends StatelessWidget {
  const _AnalyticsAssets({required this.assets, this.expiry = false});
  final List<Asset> assets;
  final bool expiry;

  @override
  Widget build(BuildContext context) {
    final store = context.store;
    final limit = expiry ? 2 : 3;
    final rows = assets;
    final more = rows.length > limit;
    final title = tr(expiry ? 'home.dueSoonTitle' : 'analytics.activeRanking');
    return AppCard(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Text(
                    title,
                    style: const TextStyle(
                      fontWeight: FontWeight.w500,
                      fontSize: 16,
                    ),
                  ),
                ),
              ),
              if (more)
                TextButton(
                  onPressed: () => Navigator.of(context).push(
                    softRoute(
                      _ValoraSubpage(
                        child: Builder(
                          builder: (context) {
                            final current = context.store;
                            final items = expiry
                                ? current.dueSoonAssets(
                                    limit: current.assets.length,
                                  )
                                : _activeCosts(current.analyticsSnapshot);
                            return SliverPageFrame(
                              sections: [
                                (_) => ValoraPageTitle(title),
                                (_) => const SizedBox(height: 16),
                                for (final item in items)
                                  (context) => _row(context, item, current),
                              ],
                            );
                          },
                        ),
                      ),
                    ),
                  ),
                  child: Text('${tr('common.all')} ${rows.length}'),
                ),
            ],
          ),
          for (final a in rows.take(limit)) _row(context, a, store),
        ],
      ),
    );
  }

  Widget _row(BuildContext context, Asset asset, AppStore store) {
    final days = expiry
        ? dateEpochDay(asset.expiresAt!) - dateEpochDay(DateTime.now())
        : null;
    final remaining = _daysToGoal(asset);
    final secondary = days != null
        ? dateText(asset.expiresAt!)
        : remaining == null
        ? homeDurationDaysText(asset)
        : remaining == 0
        ? tr('analytics.goalHit')
        : tr('analytics.untilGoal').replaceAll('{n}', '$remaining');
    final value = days == null
        ? '${money(asset.dailyCost, store.settings)}${tr('time.perDay')}'
        : days == 0
        ? tr('analytics.today')
        : tr('home.expiresIn').replaceAll('{n}', '$days');
    final tag = ValoraMotionTag(
      expiry ? 'analytics-expiry' : 'analytics-asset',
      asset.id,
    );
    return ValoraSharedSurface(
      tag: tag,
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => Navigator.of(context).push(
          valoraSharedRoute(
            context,
            AssetDetailPage(assetId: asset.id, motionTag: tag),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(
            children: [
              AssetIcon(asset: asset, store: store, size: 40),
              const SizedBox(width: 10),
              Expanded(
                flex: 3,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      asset.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      secondary,
                      style: const TextStyle(fontSize: 12, color: kMuted),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              Flexible(
                flex: 2,
                fit: FlexFit.tight,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerRight,
                  child: Text(
                    value,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w500,
                      color: days == null
                          ? null
                          : context.isDark
                          ? const Color(0xffffc776)
                          : const Color(0xffad570d),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

List<Asset> _activeCosts(AnalyticsSnapshot snapshot) => snapshot.topDailyAssets
    .where(
      (a) =>
          a.status == AssetStatus.serving &&
          a.serviceDays > 0 &&
          a.dailyCost > 0,
    )
    .toList();

int? _daysToGoal(Asset asset) {
  if (asset.targetMode != TargetMode.daily) return asset.remainingTargetDays;
  final goal = asset.targetDailyCost;
  if (goal == null || goal <= 0) return null;
  final days =
      asset.acquisitionCostAt(DateTime.now(), forDailyCost: true) / goal;
  if (!days.isFinite || days >= 9223372036854775808.0) return null;
  return math.max(0, days.ceil() - asset.serviceDays);
}

class _ReportLink extends StatelessWidget {
  const _ReportLink({required this.review});
  final bool review;
  @override
  Widget build(BuildContext context) {
    final title = tr(review ? 'analytics.review' : 'analytics.charts');
    return Material(
      type: MaterialType.transparency,
      child: ListTile(
        contentPadding: EdgeInsets.zero,
        leading: Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            color: kBrand.withValues(alpha: .18),
            borderRadius: BorderRadius.circular(13),
          ),
          child: Icon(
            review ? Icons.history_rounded : Icons.show_chart_rounded,
            color: context.isDark ? kBrand : kDarkBlueSoft,
            size: 21,
          ),
        ),
        title: Text(title),
        subtitle: Text(
          tr(review ? 'analytics.reviewHint' : 'analytics.chartsHint'),
          style: const TextStyle(color: kMuted, fontSize: 12),
        ),
        trailing: const Icon(Icons.chevron_right_rounded, color: kMuted),
        onTap: () =>
            Navigator.of(context)
                .push(softRoute(_AnalyticsReport(review: review))),
      ),
    );
  }
}

class _AnalyticsReport extends StatelessWidget {
  const _AnalyticsReport({required this.review});
  final bool review;
  @override
  Widget build(BuildContext context) {
    final store = context.store;
    final analytics = store.analyticsSnapshot;
    final category = analytics.categoryDistribution;
    final tags = analytics.tagDistribution;
    return _ValoraSubpage(
      child: SliverPageFrame(
        sections: [
          (_) => ValoraPageTitle(
            tr(review ? 'analytics.review' : 'analytics.charts'),
          ),
          (_) => const SizedBox(height: 14),
          if (review) ...[
            (_) => _AssetCheckupCard(insights: analytics.insights),
            (_) => const SizedBox(height: 12),
            (_) => LifecycleDashboardCard(store: store),
            (_) => const SizedBox(height: 12),
            (_) => PortfolioQualityCard(store: store),
            (_) => const SizedBox(height: 12),
            (_) => SnapshotCompareCard(store: store),
            (_) => const SizedBox(height: 12),
            if (store.walletLeaks().isNotEmpty) ...[
              (_) => WalletLeakCard(store: store),
              (_) => const SizedBox(height: 12),
            ],
            if (store.hasPricelessAssets) ...[
              (_) => PricelessHomeCard(store: store),
              (_) => const SizedBox(height: 12),
            ],
            (_) => LifecycleTimelineCard(store: store),
            (_) => const SizedBox(height: 12),
            (_) => ValueQuadrantCard(store: store),
            (_) => const SizedBox(height: 12),
          ] else ...[
            (_) => ChartPanel(
              title: tr('analytics.valueTrend'),
              subtitle: tr('analytics.valueTrendDesc'),
              onTap: (context) => showValueTrendDetail(context, store),
              semanticLabel: _trendChartSemantics(
                tr('analytics.valueTrend'),
                analytics.valueTrend,
                store.settings,
              ),
              child: SizedBox(
                height: 190,
                child: ValueTrendChart(points: analytics.valueTrend),
              ),
            ),
            (_) => const SizedBox(height: 12),
            (_) => ChartPanel(
              title: tr('analytics.dailyCostTrend'),
              subtitle: tr('analytics.dailyCostTrendDesc'),
              onTap: (context) => showDailyCostTrendDetail(context, store),
              semanticLabel: _trendChartSemantics(
                tr('analytics.dailyCostTrend'),
                analytics.dailyCostTrend,
                store.settings,
              ),
              child: SizedBox(
                height: 190,
                child: ValueTrendChart(points: analytics.dailyCostTrend),
              ),
            ),
            (_) => const SizedBox(height: 12),
            (_) => ChartPanel(
              title: tr('analytics.categoryValuation'),
              subtitle: tr('analytics.categoryValuationDesc'),
              onTap: (context) =>
                  showCategoryDistributionDetail(context, store),
              semanticLabel: category.isEmpty
                  ? '${tr('analytics.categoryValuation')}: ${tr('analytics.noData')}'
                  : '${tr('analytics.categoryValuation')}: ${category.entries.map((entry) => '${store.categoryDistributionLabel(entry.key)} ${money(entry.value, store.settings)}').join('，')}',
              child: category.isEmpty
                  ? SizedBox(
                      height: 120,
                      child: Center(child: Text(tr('analytics.noData'))),
                    )
                  : Row(
                      children: [
                        SizedBox(
                          width: 150,
                          height: 150,
                          child: PieChartLite(values: category.values.toList()),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: category.entries
                                .map(
                                  (e) => Padding(
                                    padding: const EdgeInsets.only(bottom: 8),
                                    child: Text(
                                      '${store.categoryDistributionLabel(e.key)}  ${money(e.value, store.settings)}',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.normal,
                                      ),
                                    ),
                                  ),
                                )
                                .toList(),
                          ),
                        ),
                      ],
                    ),
            ),
            (_) => const SizedBox(height: 12),
            (_) => ChartPanel(
              title: tr('analytics.tagDistribution'),
              subtitle: tr('analytics.tagDistributionDesc'),
              onTap: (context) => showTagDistributionDetail(context, store),
              semanticLabel: tags.isEmpty
                  ? '${tr('analytics.tagDistribution')}: ${tr('analytics.noTags')}'
                  : '${tr('analytics.tagDistribution')}: ${tags.entries.map((entry) => '${store.tagDistributionLabel(entry.key)} ${entry.value}').join('，')}',
              child: tags.isEmpty
                  ? SizedBox(
                      height: 80,
                      child: Center(child: Text(tr('analytics.noTags'))),
                    )
                  : Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: tags.entries
                          .map(
                            (e) => TinyTag(
                              label:
                                  '${store.tagDistributionLabel(e.key)} · ${e.value}',
                              color: kBrandStrong,
                            ),
                          )
                          .toList(),
                    ),
            ),
            (_) => const SizedBox(height: 12),
            (_) => AppCard(
              child: Material(
                type: MaterialType.transparency,
                child: ListTile(
                  onTap: () => showDailyCostRankingDetail(context, store),
                  title: Text(tr('analytics.dailyCostRanking')),
                  trailing: const Icon(Icons.chevron_right_rounded),
                ),
              ),
            ),
            (_) => const SizedBox(height: 12),
            (_) => ChartPanel(
              title: tr('analytics.serviceDuration'),
              subtitle: tr('analytics.serviceDurationDesc'),
              onTap: (context) => showServiceDurationDetail(context, store),
              semanticLabel:
                  '${tr('analytics.serviceDuration')}: ${store.assets.length} ${tr('analytics.countUnit')}',
              child: SizedBox(
                height: 170,
                child: BarChartLite(
                  values: store.assets
                      .map((a) => a.serviceDays.toDouble())
                      .toList(),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

String _trendChartSemantics(
  String title,
  List<AssetTrendPoint> points,
  AppSettings settings,
) {
  if (points.isEmpty) return '$title: ${tr('analytics.noTrendData')}';
  final first = points.first;
  final last = points.last;
  return '$title: ${points.length} ${tr('analytics.countUnit')}; '
      '${first.label} ${money(first.value, settings)}; '
      '${last.label} ${money(last.value, settings)}';
}

void showAnalyticsSummaryDetail(BuildContext context, AppStore store) {
  final analytics = store.analyticsSnapshot;
  final serving = store.assets
      .where((a) => a.status == AssetStatus.serving)
      .length;
  final retired = store.assets
      .where((a) => a.status == AssetStatus.retired)
      .length;
  final sold = store.assets.where((a) => a.status == AssetStatus.sold).length;
  appSheet(
    context,
    title: tr('analytics.coreMetricsDetail'),
    subtitle: tr('analytics.coreMetricsDetailDesc'),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        GridWrap(
          children: [
            DetailCell(
              label: tr('analytics.totalAssetValue'),
              value: money(analytics.totalAssetValue, store.settings),
            ),
            DetailCell(
              label: tr('analytics.avgDailyCost'),
              value: money(analytics.averageDailyCost, store.settings),
            ),
            DetailCell(
              label: tr('analytics.wishBudget'),
              value: money(analytics.wishBudget, store.settings),
            ),
            DetailCell(
              label: tr('analytics.valueRecovered'),
              value: money(analytics.lifecycleRecoveredValue, store.settings),
            ),
            DetailCell(
              label: tr('analytics.assetCount'),
              value: '${store.assets.length} ${tr('analytics.countUnit')}',
            ),
            DetailCell(
              label: tr('analytics.statusBreakdown'),
              value: '$serving / $retired / $sold',
            ),
            if (store.statusCount(AssetStatus.gifted) > 0)
              DetailCell(
                label: tr('status.giftGroup'),
                value: '${store.statusCount(AssetStatus.gifted)}',
              ),
            DetailCell(
              label: tr('analytics.totalInvested'),
              value: money(analytics.totalPurchaseCost, store.settings),
            ),
            DetailCell(
              label: tr('analytics.netCost'),
              value: money(analytics.lifecycleNetConsumption, store.settings),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Text(
          tr('analytics.summaryNote'),
          style: const TextStyle(color: kMuted, height: 1.45),
        ),
      ],
    ),
  );
}

void showValueTrendDetail(BuildContext context, AppStore store) {
  final points = store.analyticsSnapshot.valueTrend;
  appSheet(
    context,
    title: tr('analytics.valueTrendDetail'),
    subtitle: tr('analytics.valueTrendDetailDesc'),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (points.isEmpty)
          Text(
            tr('analytics.noTrendData'),
            style: const TextStyle(color: kMuted),
          )
        else
          ...points.map(
            (p) => Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                children: [
                  Expanded(child: Text(p.label)),
                  Text(
                    money(p.value, store.settings),
                    style: const TextStyle(fontWeight: FontWeight.normal),
                  ),
                ],
              ),
            ),
          ),
      ],
    ),
  );
}

void showDailyCostTrendDetail(BuildContext context, AppStore store) {
  final points = store.analyticsSnapshot.dailyCostTrend;
  appSheet(
    context,
    title: tr('analytics.dailyCostTrendDetail'),
    subtitle: tr('analytics.dailyCostTrendDetailDesc'),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (points.isEmpty)
          Text(
            tr('analytics.noTrendData'),
            style: const TextStyle(color: kMuted),
          )
        else
          ...points.map(
            (p) => Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                children: [
                  Expanded(child: Text(p.label)),
                  Text(
                    '${money(p.value, store.settings)} ${tr('time.perDay')}',
                    style: const TextStyle(fontWeight: FontWeight.normal),
                  ),
                ],
              ),
            ),
          ),
      ],
    ),
  );
}

void showCategoryDistributionDetail(BuildContext context, AppStore store) {
  final entries = store.analyticsSnapshot.categoryDistribution.entries.toList()
    ..sort((a, b) => b.value.compareTo(a.value));
  final valid = entries.every(
    (entry) => entry.value.isFinite && entry.value >= 0,
  );
  final maximum = valid
      ? entries.fold(0.0, (maxValue, entry) => math.max(maxValue, entry.value))
      : 0.0;
  final scaledTotal = maximum > 0
      ? entries.fold(0.0, (sum, entry) => sum + entry.value / maximum)
      : 0.0;
  appSheet(
    context,
    title: tr('analytics.categoryDetail'),
    subtitle: tr('analytics.categoryDetailDesc'),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (entries.isEmpty)
          Text(
            tr('analytics.noCategoryData'),
            style: const TextStyle(color: kMuted),
          )
        else
          ...entries.map((e) {
            final ratio = !valid
                ? null
                : scaledTotal == 0
                ? 0.0
                : (e.value / maximum) / scaledTotal;
            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(store.categoryDistributionLabel(e.key)),
                      ),
                      Flexible(
                        child: Text(
                          '${money(e.value, store.settings)} · '
                          '${ratio == null ? tr('common.valueOutOfRange') : '${(ratio * 100).toStringAsFixed(1)}%'}',
                          textAlign: TextAlign.end,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 5),
                  if (ratio != null)
                    ClipRRect(
                      borderRadius: BorderRadius.circular(999),
                      child: LinearProgressIndicator(
                        value: ratio,
                        minHeight: 7,
                        backgroundColor: context.isDark
                            ? Colors.white12
                            : const Color(0xFFEAF1F7),
                        color: kBrandStrong,
                      ),
                    ),
                ],
              ),
            );
          }),
      ],
    ),
  );
}

void showTagDistributionDetail(BuildContext context, AppStore store) {
  final entries = store.analyticsSnapshot.tagDistribution.entries.toList()
    ..sort((a, b) => b.value.compareTo(a.value));
  appSheet(
    context,
    title: tr('analytics.tagDetail'),
    subtitle: tr('analytics.tagDetailDesc'),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (entries.isEmpty)
          Text(tr('analytics.noTags'))
        else
          ...entries.map(
            (e) => ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(store.tagDistributionLabel(e.key)),
              trailing: Text('${e.value} ${tr('analytics.countUnit')}'),
            ),
          ),
      ],
    ),
  );
}

void showServiceDurationDetail(BuildContext context, AppStore store) {
  final list = [...store.assets]
    ..sort((a, b) => b.serviceDays.compareTo(a.serviceDays));
  appSheet(
    context,
    title: tr('analytics.serviceDurationRanking'),
    subtitle: tr('analytics.serviceDurationRankingDesc'),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (list.isEmpty)
          Text(tr('analytics.noAssets'))
        else
          ...list
              .take(12)
              .map(
                (a) => ValoraSharedSurface(
                  tag: ValoraMotionTag('duration-sheet-asset', a.id),
                  child: ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: SizedBox(
                      width: 38,
                      height: 38,
                      child: valoraIconVisual(
                        context,
                        a.iconValue,
                        emojiSize: 22,
                        borderRadius: 14,
                      ),
                    ),
                    title: Text(
                      a.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    subtitle: Text(
                      '${assetMetricLabel(a)} ${assetMetricValueText(a, store.settings)}',
                    ),
                    trailing: Text(
                      durationWithCalendarText(
                        a.serviceDays,
                        store.settings.durationMode,
                      ),
                    ),
                    onTap: () => Navigator.of(context).push(
                      valoraSharedRoute(
                        context,
                        AssetDetailPage(
                          assetId: a.id,
                          motionTag: ValoraMotionTag(
                            'duration-sheet-asset',
                            a.id,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
      ],
    ),
  );
}

void showDailyCostRankingDetail(BuildContext context, AppStore store) {
  final list =
      store.assets.where((a) => !a.isPriceless && a.includeInDailyCost).toList()
        ..sort((a, b) => b.dailyCost.compareTo(a.dailyCost));
  appSheet(
    context,
    title: tr('analytics.dailyCostDetail'),
    subtitle: tr('analytics.dailyCostDetailDesc'),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (list.isEmpty)
          Text(
            tr('analytics.noDailyCostAssets'),
            style: const TextStyle(color: kMuted),
          )
        else
          ...list.map(
            (a) => ValoraSharedSurface(
              tag: ValoraMotionTag('ranking-sheet-asset', a.id),
              child: ListTile(
                contentPadding: EdgeInsets.zero,
                leading: SizedBox(
                  width: 42,
                  height: 42,
                  child: valoraIconVisual(
                    context,
                    a.iconValue,
                    emojiSize: 23,
                    borderRadius: 15,
                  ),
                ),
                title: Text(
                  a.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                subtitle: Text(
                  '${tr('analytics.purchased')} ${assetBasePriceText(a, store.settings)} · ${tr('analytics.held')} ${durationWithCalendarText(a.serviceDays, store.settings.durationMode)} · ${store.categoryName(a.categoryId)}',
                ),
                trailing: Text(
                  '${money(a.dailyCost, store.settings)} ${tr('time.perDay')}',
                  style: const TextStyle(fontWeight: FontWeight.normal),
                ),
                onTap: () => Navigator.of(context).push(
                  valoraSharedRoute(
                    context,
                    AssetDetailPage(
                      assetId: a.id,
                      motionTag: ValoraMotionTag('ranking-sheet-asset', a.id),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    ),
  );
}

class _AssetCheckupCard extends StatelessWidget {
  const _AssetCheckupCard({required this.insights});

  final List<AssetInsight> insights;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            header: true,
            child: Text(
              tr('analytics.assetCheckup'),
              style: const TextStyle(fontSize: 18),
            ),
          ),
          for (final item in insights) ...[
            const SizedBox(height: 10),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: item.color.withValues(alpha: .16),
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: Icon(item.icon, color: item.color, size: 20),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(item.title),
                      const SizedBox(height: 2),
                      Text(
                        item.description,
                        style: const TextStyle(color: kMuted, height: 1.35),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class ValueTrendChart extends StatelessWidget {
  final List<AssetTrendPoint> points;
  const ValueTrendChart({super.key, required this.points});

  @override
  Widget build(BuildContext context) {
    if (points.isEmpty) return Center(child: Text(tr('analytics.noTrendData')));
    if (!_chartValuesRepresentable(points.map((point) => point.value))) {
      return Center(child: Text(tr('common.valueOutOfRange')));
    }
    return CustomPaint(painter: ValueTrendPainter(points), size: Size.infinite);
  }
}

class ValueTrendPainter extends CustomPainter {
  final List<AssetTrendPoint> points;
  ValueTrendPainter(this.points);

  @override
  void paint(Canvas canvas, Size size) {
    if (points.isEmpty || size.width <= 0 || size.height <= 0) return;
    final values = points.map((e) => e.value).toList();
    if (!_chartValuesRepresentable(values)) return;
    final maxV = math.max(values.reduce(math.max), 1.0);
    final minV = values.reduce(math.min);
    final range = math.max(maxV - minV, 1.0);
    final gridPaint = Paint()
      ..color = kMuted.withOpacity(.13)
      ..strokeWidth = 1;
    for (var i = 0; i < 4; i++) {
      final y = size.height * i / 3;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }
    final path = smoothPathFromValues(
      values,
      size,
      topPadding: 2,
      bottomPadding: 2,
    );
    final fill = Path.from(path)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    final fillPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          kBrand.withOpacity(.34),
          kBrand.withOpacity(.16),
          kBrand.withOpacity(0),
        ],
        stops: const [0, .52, 1],
      ).createShader(Rect.fromLTWH(0, 0, size.width, size.height))
      ..style = PaintingStyle.fill;
    canvas.drawPath(fill, fillPaint);
    final linePaint = Paint()
      ..color = kBrand
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(path, linePaint);
    final dotPaint = Paint()..color = kBrand;
    for (var i = 0; i < values.length; i++) {
      final x = size.width * i / math.max(values.length - 1, 1);
      final y = size.height - ((values[i] - minV) / range) * size.height;
      canvas.drawCircle(
        Offset(x, y),
        3.2,
        Paint()..color = Colors.white.withOpacity(.88),
      );
      canvas.drawCircle(Offset(x, y), 2.2, dotPaint);
    }
  }

  @override
  bool shouldRepaint(covariant ValueTrendPainter oldDelegate) =>
      oldDelegate.points != points;
}

class LifecycleTimelineCard extends StatelessWidget {
  final AppStore store;
  const LifecycleTimelineCard({super.key, required this.store});

  @override
  Widget build(BuildContext context) {
    final events = store.lifecycleEvents(limit: 6);
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.timeline_rounded, color: kBrandStrong),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  tr('analytics.timeMachine'),
                  style: const TextStyle(
                    fontWeight: FontWeight.normal,
                    fontSize: 18,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            tr('analytics.timeMachineDesc'),
            style: const TextStyle(color: kMuted, fontSize: 12),
          ),
          const SizedBox(height: 12),
          if (events.isEmpty)
            Text(
              tr('analytics.noEvents'),
              style: const TextStyle(color: kMuted),
            )
          else
            ...events.map(
              (event) => Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: event.color.withOpacity(.16),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(event.icon, color: event.color, size: 18),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            event.title,
                            style: const TextStyle(
                              fontWeight: FontWeight.normal,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${dateText(event.date)} · ${event.subtitle}',
                            style: const TextStyle(
                              color: kMuted,
                              fontSize: 12,
                              height: 1.3,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class PieChartLite extends StatelessWidget {
  final List<double> values;
  const PieChartLite({super.key, required this.values});
  @override
  Widget build(BuildContext context) =>
      values.any((value) => !value.isFinite || value < 0)
      ? Center(child: Text(tr('common.valueOutOfRange')))
      : CustomPaint(painter: PiePainter(values), size: Size.infinite);
}

class PiePainter extends CustomPainter {
  final List<double> values;
  PiePainter(this.values);
  @override
  void paint(Canvas canvas, Size size) {
    if (values.isEmpty || values.any((value) => !value.isFinite || value < 0)) {
      return;
    }
    final maximum = values.reduce(math.max);
    if (maximum <= 0) return;
    // Scaling first preserves proportions when the ordinary sum overflows.
    final total = values.fold(0.0, (sum, value) => sum + value / maximum);
    final colors = [
      kBrand,
      Colors.greenAccent,
      Colors.amber,
      Colors.purpleAccent,
      Colors.orangeAccent,
      Colors.blueAccent,
    ];
    var start = -math.pi / 2;
    final rect = Offset.zero & size;
    for (var i = 0; i < values.length; i++) {
      final sweep = (values[i] / maximum) / total * math.pi * 2;
      canvas.drawArc(
        rect.deflate(4),
        start,
        sweep,
        true,
        Paint()..color = colors[i % colors.length],
      );
      start += sweep;
    }
    canvas.drawCircle(
      size.center(Offset.zero),
      math.min(size.width, size.height) * .25,
      Paint()..color = Colors.white.withOpacity(.88),
    );
  }

  @override
  bool shouldRepaint(covariant PiePainter oldDelegate) =>
      oldDelegate.values != values;
}

class BarChartLite extends StatelessWidget {
  final List<double> values;
  const BarChartLite({super.key, required this.values});
  @override
  Widget build(BuildContext context) =>
      values.any((value) => !value.isFinite || value < 0)
      ? Center(child: Text(tr('common.valueOutOfRange')))
      : CustomPaint(painter: BarPainter(values), size: Size.infinite);
}

class BarPainter extends CustomPainter {
  final List<double> values;
  BarPainter(this.values);
  @override
  void paint(Canvas canvas, Size size) {
    if (values.isEmpty || values.any((value) => !value.isFinite || value < 0)) {
      return;
    }
    final maxV = math.max(values.reduce(math.max), 1.0);
    final barW = size.width / values.length * .58;
    final gap = size.width / values.length;
    for (var i = 0; i < values.length; i++) {
      final h = values[i] / maxV * size.height;
      final x = i * gap + (gap - barW) / 2;
      final r = RRect.fromRectAndRadius(
        Rect.fromLTWH(x, size.height - h, barW, h),
        const Radius.circular(8),
      );
      canvas.drawRRect(
        r,
        Paint()..color = kBrand.withOpacity(.45 + .45 * (values[i] / maxV)),
      );
    }
  }

  @override
  bool shouldRepaint(covariant BarPainter oldDelegate) =>
      oldDelegate.values != values;
}
