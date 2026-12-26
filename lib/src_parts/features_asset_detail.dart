part of '../main.dart';

class AssetDetailPage extends StatelessWidget {
  final String assetId;
  final String? addonId;
  final bool sharedFromHome;
  final ValoraMotionTag? motionTag;
  const AssetDetailPage({
    super.key,
    required this.assetId,
    this.addonId,
    this.sharedFromHome = false,
    this.motionTag,
  });

  @override
  Widget build(BuildContext context) {
    final store = context.store;
    final parent = store.assets.where((a) => a.id == assetId).firstOrNull;
    if (parent == null) return MissingPage(title: tr('detail.assetNotFound'));
    final addon = addonId == null
        ? null
        : parent.addons.where((item) => item.id == addonId).firstOrNull;
    if (addonId != null && addon == null)
      return MissingPage(title: tr('detail.assetNotFound'));
    // This projection only supplies the existing summary and cover widgets.
    // Edits always target the nested record on the latest parent.
    final asset = addon == null
        ? parent
        : Asset.fromMap({
            'id': addon.id,
            'name': addon.name,
            'iconValue': addon.iconValue,
            'price': addon.price,
            'purchaseDateYmd': dateStorageText(
              addon.effectivePurchaseDate(parent.purchaseDate) ??
                  parent.purchaseDate,
            ),
            'includeInDailyCost': addon.includeInDailyCost,
            'includeInTotal': addon.includeInTotal,
          });
    void edit() => Navigator.of(context).push(
      valoraSharedRoute(
        context,
        AssetEditorPage(
          initial: asset,
          sharedFromDetail: true,
          addonParentId: addon == null ? null : parent.id,
          addon: addon,
        ),
      ),
    );
    final category = store.categoryById(asset.categoryId);
    final useLiquidGlass = valoraUseSceneLiquidGlass(context);
    final homeSummary = sharedFromHome && motionTag == null;

    final summaryText = <Widget>[
      const SizedBox(height: 12),
      Text(
        asset.name,
        textAlign: TextAlign.center,
        style: const TextStyle(fontSize: 21, fontWeight: FontWeight.normal),
      ),
      const SizedBox(height: 4),
      Text(
        addon == null
            ? '${category?.name ?? tr('common.uncategorized')} · ${asset.statusLabel}'
            : '${parent.name} · ${tr('model.addonItem')}',
        style: const TextStyle(color: kMuted),
      ),
      const SizedBox(height: 12),
      Text(
        assetValueLabelText(asset, store.settings),
        style: const TextStyle(fontSize: 23, fontWeight: FontWeight.normal),
      ),
      if (addon == null) ...[
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: DetailMini(
                label: asset.isPriceless
                    ? tr('detail.recordTime')
                    : tr('detail.holdingTime'),
                value: durationWithCalendarText(
                  asset.serviceDays,
                  store.settings.durationMode,
                ),
                onTap: () => showHoldingTimeExplanation(context, asset, store),
              ),
            ),
            Expanded(
              child: DetailMini(
                label: assetMetricLabel(asset),
                value: assetMetricValueText(asset, store.settings),
              ),
            ),
          ],
        ),
      ],
    ];

    final content = SafeArea(
      bottom: false,
      child: Stack(
        children: [
          PageFrame(
            padding: const EdgeInsets.fromLTRB(kPagePad, 72, kPagePad, 30),
            children: [
              ValoraSharedSurface(
                tag: motionTag ?? ValoraMotionTag('asset', asset.id),
                destination: true,
                enabled: motionTag != null,
                child: AppCard(
                  assetMotionId: homeSummary ? asset.id : null,
                  assetMotionDestination: homeSummary,
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    children: [
                      _ZoomableCover(
                        asset: asset,
                        child: homeSummary
                            ? _AssetCoverHero(asset: asset, size: 78)
                            : AssetIcon(asset: asset, size: 78),
                      ),
                      ...summaryText,
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              if (addon != null)
                AppCard(
                  child: Column(
                    children: [
                      DetailCell(
                        label: tr('editor.addonPurchaseDate'),
                        value: addon.effectivePurchaseDateLabel(
                          parent.purchaseDate,
                        ),
                      ),
                      const SizedBox(height: 12),
                      GridWrap(
                        children: [
                          DetailCell(
                            label: tr('editor.includeInTotal'),
                            value: tr(
                              addon.includeInTotal ? 'common.yes' : 'common.no',
                            ),
                          ),
                          DetailCell(
                            label: tr('editor.includeInDailyCost'),
                            value: tr(
                              addon.includeInDailyCost
                                  ? 'common.yes'
                                  : 'common.no',
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                )
              else ...[
                AssetLifecycleQuickActions(asset: asset, store: store),
                const SizedBox(height: 12),
                if (asset.isPriceless)
                  PricelessRecordCard(asset: asset, store: store)
                else
                  ChartPanel(
                    title: tr('detail.dailyCostTrend'),
                    subtitle: tr('detail.dailyCostTrendDesc'),
                    onTap: (motionContext) =>
                        showAssetTrendGuide(motionContext, asset, store),
                    semanticLabel:
                        '${tr('detail.dailyCostTrend')}: ${asset.name}',
                    child: Column(
                      children: [
                        SizedBox(
                          height: 190,
                          child: DailyCostTrendChart(asset: asset),
                        ),
                        const SizedBox(height: 10),
                        TrendExplainRow(asset: asset),
                      ],
                    ),
                  ),
                const SizedBox(height: 12),
                if (!asset.isPriceless) ...[
                  AssetValueReplayCard(asset: asset, store: store),
                  const SizedBox(height: 12),
                ],
                AppCard(
                  padding: const EdgeInsets.all(10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              asset.isPriceless
                                  ? tr('detail.recordGoal')
                                  : tr('detail.dailyCostGoal'),
                              style: const TextStyle(
                                fontWeight: FontWeight.normal,
                                fontSize: 16,
                              ),
                            ),
                          ),
                          Text(
                            asset.isPriceless
                                ? '${tr('detail.sinceLast')} ${asset.serviceDays} ${tr('time.day')}'
                                : '${money(asset.dailyCost, store.settings)}${tr('detail.perDay')}',
                            style: const TextStyle(
                              fontWeight: FontWeight.normal,
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      TargetProgressBar(
                        ratio: asset.targetRatio,
                        label: asset.targetMode == TargetMode.none
                            ? (asset.isPriceless
                                  ? tr('detail.noRecordGoal')
                                  : tr('detail.noDailyCostGoal'))
                            : asset.isPriceless &&
                                  asset.targetMode == TargetMode.daily
                            ? tr('detail.recordGoalUseDate')
                            : asset.targetMode == TargetMode.daily
                            ? '${tr('detail.target')} ${money(asset.targetDailyCost ?? 0, store.settings)} ${tr('detail.perDay')}'
                            : '${tr('detail.targetMode')}: ${asset.targetMode.localizedLabel}',
                      ),
                      const SizedBox(height: 10),
                      GridWrap(
                        children: [
                          DetailCell(
                            label: asset.isPriceless
                                ? tr('detail.currentInterval')
                                : tr('detail.currentDailyCost'),
                            value: asset.isPriceless
                                ? durationWithCalendarText(
                                    asset.serviceDays,
                                    store.settings.durationMode,
                                  )
                                : money(asset.dailyCost, store.settings),
                          ),
                          DetailCell(
                            label: tr('detail.targetDays'),
                            value: asset.targetDays == null
                                ? '—'
                                : '${asset.targetDays} ${tr('time.day')}',
                          ),
                          DetailCell(
                            label: tr('detail.estimatedTarget'),
                            value: asset.estimatedTargetDate == null
                                ? '—'
                                : dateText(asset.estimatedTargetDate!),
                          ),
                          DetailCell(
                            label: tr('detail.remainingDays'),
                            value: asset.remainingTargetDays == null
                                ? '—'
                                : '${asset.remainingTargetDays} ${tr('time.day')}',
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                AppCard(
                  padding: const EdgeInsets.all(10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        tr('detail.assetRecords'),
                        style: TextStyle(
                          fontWeight: FontWeight.normal,
                          fontSize: 16,
                        ),
                      ),
                      const SizedBox(height: 8),
                      GridWrap(
                        children: asset.isPriceless
                            ? [
                                DetailCell(
                                  label: tr('detail.recordDate'),
                                  value: dateText(asset.purchaseDate),
                                ),
                                DetailCell(
                                  label: tr('detail.valueMark'),
                                  value: '∞',
                                ),
                                DetailCell(
                                  label: tr('detail.currentInterval'),
                                  value: durationWithCalendarText(
                                    asset.serviceDays,
                                    store.settings.durationMode,
                                  ),
                                ),
                                DetailCell(
                                  label: tr('detail.statBasis'),
                                  value: tr('detail.noAmountOrCost'),
                                ),
                              ]
                            : [
                                DetailCell(
                                  label: tr('detail.purchaseDate'),
                                  value: dateText(asset.purchaseDate),
                                ),
                                DetailCell(
                                  label: tr('detail.assetBody'),
                                  value: money(asset.price, store.settings),
                                ),
                                DetailCell(
                                  label: tr('detail.addonIncluded'),
                                  value: money(
                                    asset.addonTotal,
                                    store.settings,
                                  ),
                                ),
                                DetailCell(
                                  label: tr('detail.soldPrice'),
                                  value: asset.soldPrice == null
                                      ? '—'
                                      : money(asset.soldPrice!, store.settings),
                                ),
                                DetailCell(
                                  label: tr('detail.netCost'),
                                  value: money(
                                    store.getAssetNetConsumptionAfterRecovery(
                                      asset,
                                    ),
                                    store.settings,
                                  ),
                                ),
                              ],
                      ),
                      if (!asset.isPriceless && asset.addons.isNotEmpty) ...[
                        const SizedBox(height: 14),
                        SectionLabel(tl('附加项目')),
                        ...asset.addons.map(
                          (a) => Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                _AddonIcon(a),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(a.name),
                                      const SizedBox(height: 2),
                                      Text(
                                        tlf('购买时间：{date}', {
                                          'date': a.effectivePurchaseDateLabel(
                                            asset.purchaseDate,
                                          ),
                                        }),
                                        style: const TextStyle(
                                          color: kMuted,
                                          fontSize: 12,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Text(
                                  money(a.price, store.settings),
                                  style: const TextStyle(
                                    fontWeight: FontWeight.normal,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                AssetLifecycleEventCard(asset: asset, store: store),
                const SizedBox(height: 12),
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        tl('备注'),
                        style: const TextStyle(
                          fontWeight: FontWeight.normal,
                          fontSize: 18,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(asset.note.isEmpty ? tl('暂无备注。') : asset.note),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: asset.tagIds
                            .map(
                              (id) => TinyTag(
                                label: store.tagName(id),
                                color: parseColor(
                                  store.tagById(id)?.color ?? '#7cc6f2',
                                ),
                              ),
                            )
                            .toList(),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );

    if (!useLiquidGlass) {
      return GradientScaffold(
        child: Stack(
          children: [
            content,
            GlobalBackButton(onTap: () => Navigator.pop(context)),
            Positioned(
              right: 16,
              top: MediaQuery.viewPaddingOf(context).top + 16,
              child: Row(
                children: [
                  ValoraSharedSurface(
                    tag: ValoraMotionTag('asset-edit', asset.id),
                    child: HeaderIcon(icon: Icons.edit_rounded, onTap: edit),
                  ),
                  if (addon == null) ...[
                    const SizedBox(width: 8),
                    HeaderIcon(
                      icon: Icons.delete_outline_rounded,
                      onTap: () => confirmDeleteAsset(context, asset),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      );
    }

    final safe = MediaQuery.viewPaddingOf(context);
    final dark = context.isDark;
    Widget glassButton({
      required double width,
      required double height,
      required Alignment alignment,
      required EdgeInsets margin,
      required Widget child,
      required VoidCallback onTap,
    }) {
      return ValoraPositionedGlass(
        width: width,
        height: height,
        position: lge.LiquidGlassAlignPosition(
          alignment: alignment,
          margin: margin,
        ),
        style: valoraFloatingGlass(context),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () {
            lightHaptic();
            onTap();
          },
          child: Center(child: child),
        ),
      );
    }

    return GradientScaffold(
      child: lge.LiquidGlassView(
        realTimeCapture: valoraLiquidGlassRealtimeCapture(context),
        useSync: valoraLiquidGlassUseSync(context),
        refreshRate: valoraLiquidGlassRefreshRate(context),
        pixelRatio: liquidGlassCapturePixelRatio(context),
        backgroundWidget: ValoraGlassSceneBackground(
          child: RepaintBoundary(child: content),
        ),
        child: Stack(
          children: [
            glassButton(
              width: 92,
              height: 48,
              alignment: Alignment.topLeft,
              margin: EdgeInsets.only(left: 18, top: safe.top + 16),
              onTap: () => Navigator.pop(context),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.chevron_left_rounded,
                    size: 24,
                    color: dark
                        ? Colors.white.withOpacity(.94)
                        : kText.withOpacity(.88),
                  ),
                  const SizedBox(width: 2),
                  Text(
                    tr('common.back'),
                    style: TextStyle(
                      color: dark
                          ? Colors.white.withOpacity(.92)
                          : kText.withOpacity(.88),
                      fontWeight: FontWeight.normal,
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
            ),
            glassButton(
              width: 46,
              height: 46,
              alignment: Alignment.topRight,
              margin: EdgeInsets.only(
                right: addon == null ? 70 : 16,
                top: safe.top + 17,
              ),
              onTap: edit,
              child: ValoraSharedSurface(
                tag: ValoraMotionTag('asset-edit', asset.id),
                child: Icon(
                  Icons.edit_rounded,
                  size: 22,
                  color: dark
                      ? Colors.white.withOpacity(.94)
                      : kText.withOpacity(.90),
                ),
              ),
            ),
            if (addon == null)
              glassButton(
                width: 46,
                height: 46,
                alignment: Alignment.topRight,
                margin: EdgeInsets.only(right: 16, top: safe.top + 17),
                onTap: () => confirmDeleteAsset(context, asset),
                child: Icon(
                  Icons.delete_outline_rounded,
                  size: 22,
                  color: dark
                      ? Colors.white.withOpacity(.94)
                      : kText.withOpacity(.90),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class PricelessRecordCard extends StatelessWidget {
  final Asset asset;
  final AppStore store;
  const PricelessRecordCard({
    super.key,
    required this.asset,
    required this.store,
  });

  @override
  Widget build(BuildContext context) {
    final targetDays = asset.targetDays;
    final remaining = asset.remainingTargetDays;
    final targetLabel = targetDays == null
        ? tl('未设置周期')
        : tlf('目标 {days} 天', {'days': '$targetDays'});
    final remainingLabel = remaining == null
        ? tl('可在目标里设置日期或天数')
        : remaining <= 0
        ? tl('已经达到记录周期')
        : tlf('还差 {days} 天', {'days': '$remaining'});
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.auto_awesome_rounded, color: kBrandStrong),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  tr('AssetValueMode.priceless'),
                  style: const TextStyle(
                    fontWeight: FontWeight.normal,
                    fontSize: 18,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            tlf('从记录日期开始，已经过去 {duration}', {
              'duration': durationWithCalendarText(
                asset.serviceDays,
                store.settings.durationMode,
              ),
            }),
            style: const TextStyle(color: kMuted, height: 1.35),
          ),
          const SizedBox(height: 12),
          TargetProgressBar(
            ratio: asset.serviceProgressRatio,
            label: '$targetLabel · $remainingLabel',
          ),
          const SizedBox(height: 10),
          GridWrap(
            children: [
              DetailCell(
                label: tr('detail.recordDate'),
                value: dateText(asset.purchaseDate),
              ),
              DetailCell(
                label: tr('detail.sinceLast'),
                value: durationWithCalendarText(
                  asset.serviceDays,
                  store.settings.durationMode,
                ),
              ),
              DetailCell(
                label: tl('预计节点'),
                value: asset.estimatedTargetDate == null
                    ? '—'
                    : dateText(asset.estimatedTargetDate!),
              ),
              DetailCell(
                label: tl('价值'),
                value: assetValueLabelText(asset, store.settings),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class AssetLifecycleQuickActions extends StatelessWidget {
  final Asset asset;
  final AppStore store;
  const AssetLifecycleQuickActions({
    super.key,
    required this.asset,
    required this.store,
  });

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.bolt_rounded, color: kBrandStrong),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  asset.isPriceless ? tl('记录状态') : tl('快捷流转'),
                  style: const TextStyle(
                    fontWeight: FontWeight.normal,
                    fontSize: 18,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            asset.isPriceless
                ? tl('无价之宝用于记录对自己有价值的时间节点，不参与卖出和日耗复盘。')
                : tr('status.hint'),
            style: const TextStyle(color: kMuted, height: 1.35),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (asset.status != AssetStatus.serving &&
                  asset.status != AssetStatus.sold)
                OutlinedButton.icon(
                  onPressed: () async {
                    tapHaptic();
                    await store.markAssetServing(asset.id);
                    if (!context.mounted) return;
                    showNativeSnack(
                      context,
                      asset.isPriceless ? tl('已恢复记录') : tl('已恢复为服役中'),
                    );
                  },
                  icon: const Icon(Icons.play_circle_fill_rounded),
                  label: Text(asset.isPriceless ? tl('恢复记录') : tl('恢复服役')),
                ),
              if (asset.status == AssetStatus.serving)
                OutlinedButton.icon(
                  onPressed: () async {
                    tapHaptic();
                    await store.markAssetRetired(asset.id);
                    if (!context.mounted) return;
                    showNativeSnack(
                      context,
                      asset.isPriceless ? tl('已暂停记录') : tl('已标记为退役'),
                    );
                  },
                  icon: const Icon(Icons.archive_rounded),
                  label: Text(asset.isPriceless ? tl('暂停记录') : tl('标记退役')),
                ),
              if (!asset.isPriceless && asset.status != AssetStatus.sold)
                FilledButton.icon(
                  onPressed: () => showAssetSoldDialog(context, asset, store),
                  icon: const Icon(Icons.swap_horiz_rounded),
                  label: Text(tl('记录卖出')),
                ),
              if (asset.status != AssetStatus.gifted ||
                  asset.customStatus.isNotEmpty)
                OutlinedButton.icon(
                  onPressed: () => _choose(context, store, gift: true),
                  icon: const Icon(Icons.card_giftcard_rounded),
                  label: Text(tr('AssetStatus.gifted')),
                ),
              OutlinedButton.icon(
                onPressed: () => _choose(context, store),
                icon: const Icon(Icons.edit_outlined),
                label: Text(tr('status.custom')),
              ),
              if (asset.status == AssetStatus.sold)
                OutlinedButton.icon(
                  onPressed: () => _choose(context, store, restore: true),
                  icon: const Icon(Icons.play_circle_fill_rounded),
                  label: Text(tl('恢复服役')),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _choose(
    BuildContext context,
    AppStore store, {
    bool gift = false,
    bool restore = false,
  }) async {
    final choice = await _pickStatus(
      context,
      asset.status,
      asset.customStatus,
      priceless: asset.isPriceless,
      gift: gift,
      custom: !gift && !restore,
      restore: restore,
    );
    if (!context.mounted ||
        choice == null ||
        (asset.status == choice.status && choice.name == asset.customStatus))
      return;
    if (choice.status == AssetStatus.sold) {
      showAssetSoldDialog(context, asset, store);
      return;
    }
    try {
      await store.changeAssetStatus(
        asset.id,
        choice.status,
        customStatus: choice.name,
        date: choice.status == asset.status ? asset.retiredAt : null,
      );
    } on DomainValidationException catch (error) {
      if (context.mounted) showNativeSnack(context, tr(error.firstIssue.key));
    }
  }
}

void showAssetSoldDialog(BuildContext context, Asset asset, AppStore store) {
  final priceCtl = TextEditingController(
    text: _decimalInputText(asset.soldPrice),
  );
  final dateCtl = TextEditingController(
    text: dateText(asset.soldAt ?? DateTime.now()),
  );
  showDialog(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text(tlf('记录卖出：{name}', {'name': asset.name})),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: priceCtl,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(labelText: tl('卖出价')),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: dateCtl,
            decoration: InputDecoration(labelText: tl('卖出日期 YYYY-MM-DD')),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext),
          child: Text(tr('common.cancel')),
        ),
        FilledButton(
          onPressed: () async {
            mediumHaptic();
            final parsedSoldDate = parseUserDateOrNull(dateCtl.text);
            if (parsedSoldDate == null) {
              showNativeSnack(context, tl('卖出日期格式不正确'));
              return;
            }
            if (parsedSoldDate.isBefore(dateOnly(asset.purchaseDate))) {
              showNativeSnack(context, tr('editor.dateBeforePurchase'));
              return;
            }
            final soldPrice = parseUserDouble(priceCtl.text);
            if (soldPrice == null || !soldPrice.isFinite || soldPrice < 0) {
              showNativeSnack(context, tr('common.invalidNumber'));
              return;
            }
            await store.markAssetSold(
              asset.id,
              soldAt: parsedSoldDate,
              soldPrice: soldPrice,
            );
            if (!context.mounted) return;
            Navigator.pop(dialogContext);
            showNativeSnack(context, tl('已记录卖出，资产复盘已更新'));
          },
          child: Text(tr('common.save')),
        ),
      ],
    ),
  );
}

class AssetValueReplayCard extends StatelessWidget {
  final Asset asset;
  final AppStore store;
  const AssetValueReplayCard({
    super.key,
    required this.asset,
    required this.store,
  });

  @override
  Widget build(BuildContext context) {
    final soldRecovered = asset.status == AssetStatus.sold
        ? (asset.soldPrice ?? 0)
        : 0.0;
    final earningRecovered = store.getAssetRecoveryIncome(asset.id);
    final recovered = soldRecovered + earningRecovered;
    final consumed = store.getAssetNetConsumptionAfterRecovery(asset);
    final maxValue = math.max(asset.acquisitionCost, 1.0);
    final recoveredRatio = (recovered / maxValue).clamp(0, 1).toDouble();
    final consumedRatio = (consumed / maxValue).clamp(0, 1).toDouble();
    final records = store.recoveryRecordsForAsset(asset.id);
    return AppCard(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  tl('价值回收'),
                  style: const TextStyle(
                    fontWeight: FontWeight.normal,
                    fontSize: 16,
                  ),
                ),
              ),
              ValoraMotionTrigger(
                builder: (sourceContext) => TextButton.icon(
                  onPressed: () => showRecoveryRecordSheet(
                    sourceContext,
                    store,
                    seedAsset: asset,
                  ),
                  icon: const Icon(Icons.add_circle_outline_rounded, size: 18),
                  label: Text(tl('记录收益')),
                ),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            tl('除了二手卖出，也可以把一组资产实际带来的收入记入回收，例如拍摄接单、游戏设备直播收益、工具维修收入等。'),
            style: const TextStyle(color: kMuted, height: 1.32, fontSize: 12),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: TargetProgressBar(
                  ratio: consumedRatio,
                  label: tlf('净消耗 {value}', {
                    'value': money(consumed, store.settings),
                  }),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: TargetProgressBar(
                  ratio: recoveredRatio,
                  label: tlf('已回收 {value}', {
                    'value': money(recovered, store.settings),
                  }),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          GridWrap(
            children: [
              DetailCell(
                label: tl('总投入'),
                value: money(asset.acquisitionCost, store.settings),
              ),
              DetailCell(
                label: tl('二手回收'),
                value: money(soldRecovered, store.settings),
              ),
              DetailCell(
                label: tl('使用收益'),
                value: money(earningRecovered, store.settings),
              ),
              DetailCell(
                label: tl('回收后日耗'),
                value:
                    '${money(consumed / math.max(asset.serviceDays, 1), store.settings)} ${tr('time.perDay')}',
              ),
            ],
          ),
          if (records.isNotEmpty) ...[
            const SizedBox(height: 10),
            ...records
                .take(3)
                .map(
                  (r) => Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            '${dateText(r.date)} · ${r.title}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 12.5),
                          ),
                        ),
                        Text(
                          money(
                            store.getAssetRecoveryIncomeAt(asset.id, r.date),
                            store.settings,
                          ),
                          style: const TextStyle(
                            fontWeight: FontWeight.normal,
                            fontSize: 12.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
          ],
        ],
      ),
    );
  }
}

void showRecoveryRecordSheet(
  BuildContext context,
  AppStore store, {
  Asset? seedAsset,
}) {
  final titleCtl = TextEditingController(
    text: seedAsset == null
        ? tl('使用收益')
        : tlf('{name} 带来的收益', {'name': seedAsset.name}),
  );
  final amountCtl = TextEditingController();
  final dateCtl = TextEditingController(text: dateText(DateTime.now()));
  final noteCtl = TextEditingController();
  final recoverableAssets = store.assets
      .where((asset) => !asset.isPriceless)
      .toList();
  final selected = <String>{
    if (seedAsset != null && !seedAsset.isPriceless) seedAsset.id,
  };
  appSheet(
    context,
    title: tl('记录价值回收'),
    subtitle: tl('选择参与产生收益的资产，并记录它们实际赚回来的金额。多件资产会在详情页里均摊显示。'),
    child: StatefulBuilder(
      builder: (context, setLocal) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AppField(controller: titleCtl, label: tl('收益名称')),
            const SizedBox(height: 10),
            AppField(controller: amountCtl, label: tl('收益金额'), number: true),
            const SizedBox(height: 10),
            DateFormField(controller: dateCtl, label: tl('收益日期')),
            const SizedBox(height: 10),
            TextField(
              controller: noteCtl,
              minLines: 1,
              maxLines: 3,
              decoration: InputDecoration(labelText: tl('备注')),
            ),
            const SizedBox(height: 12),
            SectionLabel(tl('参与资产')),
            const SizedBox(height: 8),
            if (recoverableAssets.isEmpty)
              Text(tl('暂无可参与价值回收的普通资产'), style: const TextStyle(color: kMuted))
            else
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: recoverableAssets.map((asset) {
                  final active = selected.contains(asset.id);
                  return FilterChip(
                    chipAnimationStyle: _ValoraMotion.chipStyle(context),
                    selected: active,
                    avatar: SizedBox(
                      width: 24,
                      height: 24,
                      child: valoraIconVisual(
                        context,
                        asset.iconValue,
                        emojiSize: 14,
                        borderRadius: 9,
                      ),
                    ),
                    label: Text(
                      asset.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    onSelected: (v) => setLocal(() {
                      if (v) {
                        selected.add(asset.id);
                      } else {
                        selected.remove(asset.id);
                      }
                    }),
                  );
                }).toList(),
              ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.pop(context),
                    child: Text(tr('common.cancel')),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton.icon(
                    onPressed: () async {
                      final amount = asDouble(amountCtl.text);
                      final parsedDate = parseUserDateOrNull(dateCtl.text);
                      if (amount <= 0) {
                        showNativeSnack(context, tl('请输入大于 0 的收益金额'));
                        return;
                      }
                      if (selected.isEmpty) {
                        showNativeSnack(context, tl('至少选择一件资产'));
                        return;
                      }
                      if (parsedDate == null) {
                        showNativeSnack(context, tl('收益日期格式不正确'));
                        return;
                      }
                      await store.addRecoveryRecord(
                        ValueRecoveryRecord(
                          id: newId('recovery'),
                          title: titleCtl.text.trim().isEmpty
                              ? tl('使用收益')
                              : titleCtl.text.trim(),
                          assetIds: selected.toList(),
                          amount: amount,
                          date: parsedDate,
                          note: noteCtl.text.trim(),
                          createdAt: DateTime.now(),
                          updatedAt: DateTime.now(),
                        ),
                      );
                      if (context.mounted) Navigator.pop(context);
                      if (context.mounted)
                        showNativeSnack(context, tl('已记录价值回收收益'));
                    },
                    icon: const Icon(Icons.savings_rounded),
                    label: Text(tr('common.save')),
                  ),
                ),
              ],
            ),
          ],
        );
      },
    ),
  );
}

class AssetLifecycleEventCard extends StatelessWidget {
  final Asset asset;
  final AppStore store;
  const AssetLifecycleEventCard({
    super.key,
    required this.asset,
    required this.store,
  });

  @override
  Widget build(BuildContext context) {
    final events = <({DateTime date, String title, String subtitle, IconData icon, Color color})>[
      (
        date: asset.purchaseDate,
        title: asset.isPriceless ? tl('记录') : tl('买入'),
        subtitle:
            '${dateText(asset.purchaseDate)} · ${assetBasePriceText(asset, store.settings)}',
        icon: Icons.add_circle_rounded,
        color: kBrandStrong,
      ),
      if (asset.expiresAt != null)
        (
          date: asset.expiresAt!,
          title: tl('到期/保修节点'),
          subtitle:
              '${dateText(asset.expiresAt!)} · ${tlf('提前 {days} 天提醒', {'days': '${asset.remindBeforeDays ?? 0}'})}',
          icon: Icons.event_available_rounded,
          color: const Color(0xFFFFB020),
        ),
      if (asset.retiredAt != null)
        (
          date: asset.retiredAt!,
          title: asset.status.usesEndDate
              ? asset.statusLabel
              : tr('AssetStatus.retired'),
          subtitle:
              '${dateText(asset.retiredAt!)} · ${tlf('持有 {duration}', {'duration': durationWithCalendarText(asset.serviceDays, store.settings.durationMode)})}',
          icon: asset.status == AssetStatus.gifted
              ? Icons.card_giftcard_rounded
              : Icons.archive_rounded,
          color: const Color(0xFFFF8A65),
        ),
      if (asset.soldAt != null)
        (
          date: asset.soldAt!,
          title: tr('AssetStatus.sold'),
          subtitle:
              '${dateText(asset.soldAt!)} · ${tlf('回收 {value}', {'value': money(asset.soldPrice ?? 0, store.settings)})}',
          icon: Icons.swap_horiz_rounded,
          color: const Color(0xFF4ADE80),
        ),
      ...store
          .recoveryRecordsForAsset(asset.id)
          .map(
            (r) => (
              date: r.date,
              title: tl('使用收益'),
              subtitle:
                  '${dateText(r.date)} · ${r.title} · ${tlf('分摊 {value}', {'value': money(r.amount / math.max(r.assetIds.length, 1), store.settings)})}',
              icon: Icons.savings_rounded,
              color: const Color(0xFF22C55E),
            ),
          ),
    ]..sort((a, b) => a.date.compareTo(b.date));
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            tl('资产时间线'),
            style: const TextStyle(fontWeight: FontWeight.normal, fontSize: 18),
          ),
          const SizedBox(height: 12),
          ...events.map(
            (event) => Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 34,
                    height: 34,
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
                          style: const TextStyle(fontWeight: FontWeight.normal),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          event.subtitle,
                          style: const TextStyle(color: kMuted, fontSize: 12),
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

void showHoldingTimeExplanation(
  BuildContext context,
  Asset asset,
  AppStore store,
) {
  final endDate = asset.serviceEndDate;
  final endLabel = asset.status == AssetStatus.serving
      ? tr('date.today')
      : asset.status == AssetStatus.sold
      ? tl('卖出日期')
      : asset.status == AssetStatus.gifted
      ? tr(asset.customStatus.isEmpty ? 'status.giftDate' : 'status.end')
      : tl('退役日期');
  final startLabel = asset.isPriceless
      ? tr('detail.recordDate')
      : tr('detail.purchaseDate');
  showDialog(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text(asset.isPriceless ? tl('记录时间说明') : tl('持有时间说明')),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('$startLabel: ${dateText(asset.purchaseDate)}'),
          const SizedBox(height: 6),
          Text('$endLabel: ${dateText(endDate)}'),
          const SizedBox(height: 6),
          Text(tlf('原始天数：{days} 天', {'days': '${asset.serviceDays}'})),
          const SizedBox(height: 6),
          Text(
            tlf('当前显示：{duration}', {
              'duration': durationWithCalendarText(
                asset.serviceDays,
                store.settings.durationMode,
              ),
            }),
          ),
          const SizedBox(height: 12),
          Text(
            asset.isPriceless
                ? tl(
                    '计算方式：从记录日期到当前日期或退役日期，按包含首尾日期的方式统计。你可以在“设置 - 外观交互 - 时长显示”里切换天、周、月或年/月显示。',
                  )
                : tl(
                    '计算方式：从购买日期到当前日期、退役日期或卖出日期，按包含首尾日期的方式统计。你可以在“设置 - 外观交互 - 时长显示”里切换天、周、月或年/月显示。',
                  ),
            style: const TextStyle(color: kMuted, fontSize: 12, height: 1.45),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext),
          child: Text(tl('知道了')),
        ),
      ],
    ),
  );
}

void confirmDeleteAsset(BuildContext context, Asset asset) {
  showDestructiveActionSheet(
    context,
    title: tl('删除资产'),
    message: tlf('确认删除「{name}」吗？', {'name': asset.name}),
    impactSummary: destructiveImpactText(
      context.store.assetDeleteImpact(asset.id),
    ),
    actionLabel: tr('common.delete'),
  ).then((confirmed) async {
    if (confirmed != true || !context.mounted) return;
    final deleted = await context.store.deleteAssetWithUndo(asset.id);
    if (!context.mounted || !deleted) return;
    showUndoSnack(context, tr('delete.assetUndo'));
    Navigator.pop(context);
  });
}

class DetailMini extends StatelessWidget {
  final String label;
  final String value;
  final VoidCallback? onTap;
  const DetailMini({
    super.key,
    required this.label,
    required this.value,
    this.onTap,
  });

  IconData get _icon {
    if (label.contains(tr('time.perDay')) ||
        label.contains(tl('日均')) ||
        label.toLowerCase().contains('daily'))
      return Icons.speed_rounded;
    if (label.contains(tl('时长')) ||
        label.contains(tr('AssetStatus.serving')) ||
        label.contains(tl('持有')) ||
        label.toLowerCase().contains('time') ||
        label.toLowerCase().contains('active') ||
        label.toLowerCase().contains('holding'))
      return Icons.timeline_rounded;
    return Icons.insights_rounded;
  }

  Color get _color {
    if (label.contains(tl('日均')) || label.toLowerCase().contains('daily'))
      return const Color(0xFFFFB15C);
    if (label.contains(tl('时长')) ||
        label.contains(tr('AssetStatus.serving')) ||
        label.contains(tl('持有')) ||
        label.toLowerCase().contains('time') ||
        label.toLowerCase().contains('active') ||
        label.toLowerCase().contains('holding'))
      return const Color(0xFF7CC6F2);
    return kBrandStrong;
  }

  @override
  Widget build(BuildContext context) {
    final dark = context.isDark;
    final content = Container(
      margin: const EdgeInsets.symmetric(horizontal: 4),
      padding: const EdgeInsets.fromLTRB(10, 9, 10, 9),
      decoration: BoxDecoration(
        color: dark
            ? Colors.white.withOpacity(.052)
            : Colors.white.withOpacity(.78),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _color.withOpacity(dark ? .30 : .20)),
        boxShadow: [
          BoxShadow(
            color: _color.withOpacity(dark ? .10 : .08),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 5,
            height: 46,
            decoration: BoxDecoration(
              color: _color,
              borderRadius: BorderRadius.circular(999),
            ),
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(_icon, size: 15, color: _color),
                    const SizedBox(width: 5),
                    Expanded(
                      child: Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: kMuted,
                          fontSize: 11.5,
                          height: 1.0,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 5),
                Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontWeight: FontWeight.normal,
                    fontSize: 15.5,
                    height: 1.0,
                    letterSpacing: -.15,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
    if (onTap == null) return content;
    return InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: onTap,
      child: content,
    );
  }
}

class GridWrap extends StatelessWidget {
  final List<Widget> children;
  const GridWrap({super.key, required this.children});
  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) {
        const spacing = 8.0;
        final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
        final minWidth = 144 * scale;
        final columns = ((c.maxWidth + spacing) / (minWidth + spacing))
            .floor()
            .clamp(1, 4);
        final width = (c.maxWidth - spacing * (columns - 1)) / columns;
        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: children
              .map((e) => SizedBox(width: width, child: e))
              .toList(),
        );
      },
    );
  }
}

class DetailCell extends StatelessWidget {
  final String label;
  final String value;
  const DetailCell({super.key, required this.label, required this.value});

  IconData get _icon {
    final lower = label.toLowerCase();
    if (label.contains(tl('日期')) ||
        label.contains(tl('达成')) ||
        lower.contains('date') ||
        lower.contains('target'))
      return Icons.event_rounded;
    if (label.contains(tl('价')) ||
        label.contains(tl('成本')) ||
        label.contains(tl('日耗')) ||
        lower.contains('cost') ||
        lower.contains('price') ||
        lower.contains('value'))
      return Icons.payments_rounded;
    if (label.contains(tl('天')) || lower.contains('day'))
      return Icons.schedule_rounded;
    return Icons.radio_button_checked_rounded;
  }

  @override
  Widget build(BuildContext context) {
    final lower = label.toLowerCase();
    final accent = label.contains(tl('日耗')) || lower.contains('daily')
        ? const Color(0xFFFFB15C)
        : label.contains(tl('日期')) ||
              label.contains(tl('达成')) ||
              lower.contains('date') ||
              lower.contains('target')
        ? const Color(0xFF7CC6F2)
        : kBrandStrong;
    return Semantics(
      container: true,
      excludeSemantics: true,
      label: '$label: $value',
      child: Container(
        padding: const EdgeInsets.fromLTRB(10, 9, 10, 9),
        decoration: BoxDecoration(
          color: context.isDark
              ? Colors.white.withOpacity(.048)
              : const Color(0xFFF7FAFC),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: accent.withOpacity(context.isDark ? .18 : .12),
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 28,
              height: 28,
              decoration: BoxDecoration(
                color: accent.withOpacity(.14),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(_icon, size: 15, color: accent),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: const TextStyle(
                      color: kMuted,
                      fontSize: 11.2,
                      height: 1,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    value,
                    style: const TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 15,
                      height: 1.05,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class ChartPanel extends StatelessWidget {
  final String title;
  final String subtitle;
  final Widget child;
  final ValueChanged<BuildContext>? onTap;
  final String? semanticLabel;
  const ChartPanel({
    super.key,
    required this.title,
    required this.subtitle,
    required this.child,
    this.onTap,
    this.semanticLabel,
  });
  @override
  Widget build(BuildContext context) {
    final chart = semanticLabel == null
        ? child
        : Semantics(container: true, label: semanticLabel, child: child);
    final content = AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontWeight: FontWeight.normal,
                    fontSize: 18,
                  ),
                ),
              ),
              if (onTap != null)
                const Icon(Icons.chevron_right_rounded, color: kMuted),
            ],
          ),
          const SizedBox(height: 4),
          Text(subtitle, style: const TextStyle(color: kMuted)),
          const SizedBox(height: 14),
          chart,
        ],
      ),
    );
    if (onTap == null) return content;
    final tag = ValoraMotionTag('chart', title);
    return ValoraMotionSource(
      tag: tag,
      child: Builder(
        builder: (motionContext) => ValoraSharedSurface(
          tag: tag,
          child: InkWell(
            borderRadius: BorderRadius.circular(kRadiusLg),
            onTap: () {
              tapHaptic();
              onTap!.call(motionContext);
            },
            child: content,
          ),
        ),
      ),
    );
  }
}

class TrendExplainRow extends StatelessWidget {
  final Asset asset;
  const TrendExplainRow({super.key, required this.asset});
  @override
  Widget build(BuildContext context) {
    final store = context.store;
    final startDaily = asset.dailyCostAt(
      asset.purchaseDate,
      recovered: store.getAssetRecoveryIncomeAt(asset.id, asset.purchaseDate),
    );
    final now = DateTime.now();
    final nowDaily = asset.dailyCostAt(
      now,
      recovered: store.getAssetRecoveryIncomeAt(asset.id, now),
    );
    final targetDays = asset.targetDays;
    final targetText = targetDays == null
        ? tl('未设目标')
        : tlf('预测 {days} 天', {'days': '$targetDays'});
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: context.isDark
            ? Colors.white.withOpacity(.045)
            : const Color(0xFFF5FAFF),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              tlf('第 1 天 {value}/天', {
                'value': money(startDaily, context.store.settings),
              }),
              style: const TextStyle(fontSize: 12, color: kMuted),
            ),
          ),
          Expanded(
            child: Text(
              tlf('现在 {value}/天', {
                'value': money(nowDaily, context.store.settings),
              }),
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 12, color: kMuted),
            ),
          ),
          Expanded(
            child: Text(
              targetText,
              textAlign: TextAlign.right,
              style: const TextStyle(fontSize: 12, color: kMuted),
            ),
          ),
        ],
      ),
    );
  }
}

void showAssetTrendGuide(BuildContext context, Asset asset, AppStore store) {
  appSheet(
    context,
    title: tl('怎么看日均成本趋势'),
    subtitle: tl('这张图不是涨跌行情，而是“买入成本被使用天数摊薄”的过程。'),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        DetailCell(
          label: tl('第 1 天日耗'),
          value:
              '${money(asset.dailyCostAt(asset.purchaseDate, recovered: store.getAssetRecoveryIncomeAt(asset.id, asset.purchaseDate)), store.settings)} ${tr('time.perDay')}',
        ),
        const SizedBox(height: 8),
        DetailCell(
          label: tl('当前日耗'),
          value:
              '${money(asset.dailyCostAt(DateTime.now(), recovered: store.getAssetRecoveryIncomeAt(asset.id, DateTime.now())), store.settings)} ${tr('time.perDay')}',
        ),
        const SizedBox(height: 8),
        DetailCell(
          label: tr('detail.holdingTime'),
          value: durationWithCalendarText(
            asset.serviceDays,
            store.settings.durationMode,
          ),
        ),
        const SizedBox(height: 12),
        Text(
          tl(
            '理解方式：实线表示已经发生的摊薄，虚线会按目标日耗/目标天数推算未来趋势。横向绿色虚线是目标日耗，蓝线到达它时说明这件物品已经达到你设定的心理成本。',
          ),
          style: const TextStyle(color: kMuted, height: 1.45),
        ),
      ],
    ),
  );
}

class DailyCostTrendChart extends StatelessWidget {
  final Asset asset;
  const DailyCostTrendChart({super.key, required this.asset});

  double? _targetDailyValue() {
    if (asset.targetMode == TargetMode.daily &&
        (asset.targetDailyCost ?? 0) > 0)
      return asset.targetDailyCost;
    final days = asset.targetDays;
    if (days != null && days > 0) return asset.netCost / days;
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final store = context.store;
    final now = dateOnly(DateTime.now());
    final nowDays = math.max(asset.serviceDaysAt(now), 1);
    final targetDays = asset.targetDays;
    final chartTargetDays = asset.estimatedTargetDate == null
        ? null
        : targetDays;
    final lifecycleEnded =
        asset.status != AssetStatus.serving &&
        asset.serviceEndDateAt(now).isBefore(now);
    final endDays = lifecycleEnded
        ? nowDays
        : math.max(nowDays, chartTargetDays ?? nowDays);
    final sampleCount = chartTargetDays != null && chartTargetDays > nowDays
        ? 34
        : 24;
    final values = <double>[];
    int actualCount = 0;
    for (var i = 0; i < sampleCount; i++) {
      final ratio = sampleCount == 1 ? 1.0 : i / (sampleCount - 1);
      final day = math.max(1, (1 + (endDays - 1) * ratio).round());
      final cursor = _calendarDateOffset(asset.purchaseDate, day - 1)!;
      values.add(
        asset.dailyCostAt(
          cursor,
          recovered: store.getAssetRecoveryIncomeAt(asset.id, cursor),
        ),
      );
      if (day <= nowDays) actualCount = i + 1;
    }
    actualCount = actualCount.clamp(1, values.length).toInt();
    final targetValue = _targetDailyValue();
    if (!_chartValuesRepresentable([
      ...values,
      if (targetValue != null) targetValue,
    ])) {
      return Center(child: Text(tr('common.valueOutOfRange')));
    }
    return CustomPaint(
      painter: LineChartPainter(
        points: values,
        actualCount: actualCount,
        currentIndex: actualCount - 1,
        currentLabel: tl('当前'),
        targetValue: targetValue,
        targetLabel: targetDays == null
            ? null
            : tlf('目标 {days}天', {'days': '$targetDays'}),
      ),
      size: Size.infinite,
    );
  }
}

class LineChartPainter extends CustomPainter {
  final List<double> points;
  final int actualCount;
  final int? currentIndex;
  final String? currentLabel;
  final double? targetValue;
  final String? targetLabel;
  LineChartPainter({
    required this.points,
    this.actualCount = 0,
    this.currentIndex,
    this.currentLabel,
    this.targetValue,
    this.targetLabel,
  });

  Offset _pointForValue(
    int i,
    double value,
    Size size,
    double minV,
    double range,
  ) {
    const topPadding = 8.0;
    const bottomPadding = 10.0;
    final chartHeight = math.max(1.0, size.height - topPadding - bottomPadding);
    final x = size.width * i / math.max(points.length - 1, 1);
    final y = topPadding + chartHeight - ((value - minV) / range) * chartHeight;
    return Offset(x, y);
  }

  Path _pathForRange(int start, int end, Size size, double minV, double range) {
    final path = Path();
    if (points.isEmpty || start > end) return path;
    final first = _pointForValue(start, points[start], size, minV, range);
    path.moveTo(first.dx, first.dy);
    for (var i = start + 1; i <= end; i++) {
      final p = _pointForValue(i, points[i], size, minV, range);
      path.lineTo(p.dx, p.dy);
    }
    return path;
  }

  void _drawDashedLine(
    Canvas canvas,
    Offset start,
    Offset end,
    Paint paint, {
    double dash = 5,
    double gap = 4,
  }) {
    final total = (end - start).distance;
    if (!total.isFinite || total <= 0) return;
    final direction = (end - start) / total;
    double travelled = 0;
    while (travelled < total) {
      final from = start + direction * travelled;
      final to = start + direction * math.min(travelled + dash, total);
      canvas.drawLine(from, to, paint);
      travelled += dash + gap;
    }
  }

  void _drawLabel(
    Canvas canvas,
    Size size,
    Offset point,
    String text,
    Color color, {
    bool above = true,
  }) {
    final textPainter = TextPainter(
      text: TextSpan(
        text: text,
        style: const TextStyle(
          fontSize: 10.5,
          color: Colors.white,
          fontWeight: FontWeight.normal,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    final labelWidth = textPainter.width + 14;
    final labelHeight = textPainter.height + 7;
    final left = (point.dx - labelWidth / 2)
        .clamp(2.0, size.width - labelWidth - 2.0)
        .toDouble();
    final desiredTop = above ? point.dy - labelHeight - 12 : point.dy + 8;
    final top = desiredTop
        .clamp(2.0, size.height - labelHeight - 2.0)
        .toDouble();
    final rrect = RRect.fromRectAndRadius(
      Rect.fromLTWH(left, top, labelWidth, labelHeight),
      const Radius.circular(999),
    );
    canvas.drawRRect(rrect, Paint()..color = color.withOpacity(.90));
    textPainter.paint(canvas, Offset(left + 7, top + 3.5));
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (points.isEmpty || size.width <= 0 || size.height <= 0) return;
    final scaleValues = [...points, if (targetValue != null) targetValue!];
    if (!_chartValuesRepresentable(scaleValues)) return;
    final maxV = math.max(scaleValues.reduce(math.max), 1.0);
    final minV = math.max(0.0, scaleValues.reduce(math.min) * .92);
    final range = math.max(maxV - minV, 1.0);
    final grid = Paint()
      ..color = kMuted.withOpacity(0.12)
      ..strokeWidth = 1;
    for (var i = 0; i < 4; i++) {
      final y = size.height * i / 3;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), grid);
    }

    final actualEnd = math.max(0, math.min(actualCount, points.length) - 1);
    final actualPath = _pathForRange(0, actualEnd, size, minV, range);
    final fill = Path.from(actualPath)
      ..lineTo(
        _pointForValue(actualEnd, points[actualEnd], size, minV, range).dx,
        size.height,
      )
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(
      fill,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            kBrand.withOpacity(.34),
            kBrand.withOpacity(.14),
            kBrand.withOpacity(0),
          ],
          stops: const [0, .52, 1],
        ).createShader(Rect.fromLTWH(0, 0, size.width, size.height))
        ..style = PaintingStyle.fill,
    );

    final actualPaint = Paint()
      ..color = kBrand
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(actualPath, actualPaint);

    if (actualEnd < points.length - 1) {
      final forecastPaint = Paint()
        ..color = kBrandStrong.withOpacity(.72)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2
        ..strokeCap = StrokeCap.round;
      for (var i = actualEnd; i < points.length - 1; i++) {
        _drawDashedLine(
          canvas,
          _pointForValue(i, points[i], size, minV, range),
          _pointForValue(i + 1, points[i + 1], size, minV, range),
          forecastPaint,
          dash: 7,
          gap: 5,
        );
      }
    }

    if (targetValue != null && targetValue! > 0) {
      final y = _pointForValue(
        0,
        targetValue!,
        size,
        minV,
        range,
      ).dy.clamp(7.0, size.height - 7.0).toDouble();
      _drawDashedLine(
        canvas,
        Offset(0, y),
        Offset(size.width, y),
        Paint()
          ..color = const Color(0xFF22C55E).withOpacity(.70)
          ..strokeWidth = 1.4,
        dash: 6,
        gap: 5,
      );
      if (targetLabel != null)
        _drawLabel(
          canvas,
          size,
          Offset(size.width - 42, y),
          targetLabel!,
          const Color(0xFF22C55E),
          above: y > size.height * .35,
        );
    }

    final idx = currentIndex == null
        ? null
        : currentIndex!.clamp(0, points.length - 1).toInt();
    if (idx != null) {
      final rawPoint = _pointForValue(idx, points[idx], size, minV, range);
      final point = Offset(
        rawPoint.dx.clamp(7.0, size.width - 7.0).toDouble(),
        rawPoint.dy.clamp(7.0, size.height - 22.0).toDouble(),
      );
      final guidePaint = Paint()
        ..color = kBrandStrong.withOpacity(.55)
        ..strokeWidth = 1.4
        ..strokeCap = StrokeCap.round;
      _drawDashedLine(
        canvas,
        Offset(point.dx, 0),
        Offset(point.dx, size.height),
        guidePaint,
        dash: 5,
        gap: 4,
      );
      canvas.drawCircle(
        point,
        7.5,
        Paint()..color = Colors.white.withOpacity(.95),
      );
      canvas.drawCircle(point, 4.7, Paint()..color = kBrandStrong);
      canvas.drawCircle(
        point,
        10.5,
        Paint()
          ..color = kBrandStrong.withOpacity(.14)
          ..style = PaintingStyle.fill,
      );
      if (currentLabel != null && currentLabel!.isNotEmpty)
        _drawLabel(canvas, size, point, currentLabel!, kBrandStrong);
    }
  }

  @override
  bool shouldRepaint(covariant LineChartPainter oldDelegate) =>
      oldDelegate.points != points ||
      oldDelegate.actualCount != actualCount ||
      oldDelegate.currentIndex != currentIndex ||
      oldDelegate.currentLabel != currentLabel ||
      oldDelegate.targetValue != targetValue ||
      oldDelegate.targetLabel != targetLabel;
}
