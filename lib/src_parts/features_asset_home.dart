part of '../main.dart';

double homeMetaFontSize(AppSettings settings, {double base = 12.0}) =>
    (base * settings.homeMetaFontScale).clamp(9.8, 13.2).toDouble();
String homeDurationDaysText(Asset asset) =>
    '${asset.serviceDays} ${tr('time.day')}';

void showHomeDurationPopover(BuildContext context, Asset asset) {
  final store = context.store;
  appSheet(
    context,
    title: tr('home.durationDetail'),
    subtitle: asset.name,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        DetailCell(
          label: tr('home.unifiedDisplay'),
          value: '${asset.serviceDays} ${tr('time.day')}',
        ),
        const SizedBox(height: 8),
        DetailCell(
          label: tr('home.yearMonthConversion'),
          value: durationWithCalendarText(
            asset.serviceDays,
            store.settings.durationMode,
          ),
        ),
        const SizedBox(height: 8),
        DetailCell(
          label: assetDateLabel(asset),
          value: dateText(asset.purchaseDate),
        ),
        const SizedBox(height: 8),
        DetailCell(
          label: tr('home.calcCutoff'),
          value: dateText(asset.serviceEndDate),
        ),
        const SizedBox(height: 12),
        Text(
          asset.isPriceless
              ? tr('home.durationHintPriceless')
              : tr('home.durationHintNormal'),
          style: TextStyle(color: kMuted, height: 1.45),
        ),
      ],
    ),
  );
}

class HomeAssetMetaLine extends StatelessWidget {
  final Asset asset;
  final AppStore store;
  final double baseFontSize;
  final bool spaced;
  const HomeAssetMetaLine({
    super.key,
    required this.asset,
    required this.store,
    this.baseFontSize = 12.0,
    this.spaced = false,
  });

  @override
  Widget build(BuildContext context) {
    final text = asset.isPriceless
        ? '${assetValueLabelText(asset, store.settings)}${spaced ? ' 丨 ' : '丨'}${tr('home.sinceLast')} ${homeDurationDaysText(asset)}'
        : '${money(asset.totalDisplayValue, store.settings)}${spaced ? ' 丨 ' : '丨'}${tr('home.usedFor')} ${homeDurationDaysText(asset)}';
    return LayoutBuilder(
      builder: (context, constraints) {
        final base = homeMetaFontSize(store.settings, base: baseFontSize);
        final narrow = constraints.maxWidth < 145 || text.length > 24;
        final fontSize = narrow
            ? (base - 1.1).clamp(9.6, base).toDouble()
            : base;
        return ValoraMotionTrigger(
          builder: (sourceContext) => InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: () => showHomeDurationPopover(sourceContext, asset),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Text(
                text,
                softWrap: true,
                style: TextStyle(
                  color: kMuted,
                  fontSize: fontSize,
                  fontWeight: FontWeight.normal,
                  height: 1.16,
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class AssetHomePage extends StatelessWidget {
  const AssetHomePage({super.key});

  @override
  Widget build(BuildContext context) {
    final store = context.readStore;
    return StoreSelector<int>(
      store: store,
      selector: (store) => store.homeRevision,
      builder: (context, _) => _buildHome(context, store),
    );
  }

  Widget _buildHome(BuildContext context, AppStore store) {
    final filtered = store.filteredAssets;
    final hasRecords = store.assets.isNotEmpty;
    final header = <Widget>[
      HomeHeroHeader(store: store, visibleCount: filtered.length),
      const SizedBox(height: 14),
      TutorialTargetAnchor(
        id: 'home.filters',
        child: StatusAndViewRow(store: store),
      ),
      const SizedBox(height: 12),
      if (store.hasPricelessAssets) ...[
        PricelessHomeCard(store: store),
        const SizedBox(height: 12),
      ],
    ];
    return CustomScrollView(
      key: const PageStorageKey<String>('valora.home'),
      physics: const BouncingScrollPhysics(
        parent: AlwaysScrollableScrollPhysics(),
      ),
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(10, 12, 10, 0),
          sliver: SliverList(
            delegate: SliverChildListDelegate(
              header,
              addAutomaticKeepAlives: false,
            ),
          ),
        ),
        if (filtered.isEmpty)
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            sliver: SliverToBoxAdapter(
              child: TutorialTargetAnchor(
                id: 'home.empty',
                child: EmptyStateCard(
                  icon: hasRecords ? '🔎' : '📦',
                  title: tr(hasRecords ? 'home.noMatches' : 'home.emptyTitle'),
                  subtitle: tr(
                    hasRecords ? 'home.noMatchesHint' : 'home.emptySubtitle',
                  ),
                  actionLabel: tr(
                    hasRecords ? 'home.resetFilters' : 'home.addAsset',
                  ),
                  onAction: hasRecords
                      ? store.resetFilters
                      : () => Navigator.of(context).push(
                          softRoute(
                            const ComposePage(initialTab: ComposeTab.asset),
                          ),
                        ),
                ),
              ),
            ),
          )
        else
          _HomeAssetLayout(
            mode: store.viewMode,
            sliverBuilder: (mode) => switch (mode) {
              HomeViewMode.grid => ResponsiveAssetGrid(
                assets: filtered,
                store: store,
              ),
              HomeViewMode.list => _AssetHomeList(
                assets: filtered,
                store: store,
              ),
              HomeViewMode.sticker => AssetStickerGrid(
                assets: filtered,
                store: store,
              ),
            },
          ),
        SliverToBoxAdapter(
          child: SizedBox(height: valoraPageBottomInset(context)),
        ),
      ],
    );
  }
}

// Add-ons belong to the parent even when expanded. Never introduce shadow
// assets into the sorted list, totals, or shared-element navigation.
class _AssetWithAddons extends StatelessWidget {
  const _AssetWithAddons({required this.asset, required this.child});
  final Asset asset;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (asset.addons.isEmpty) return child;
    final store = context.store;
    final query = store.query.trim().toLowerCase();
    final matches =
        query.isNotEmpty &&
        asset.addons.any((a) => a.name.toLowerCase().contains(query));
    return Stack(
      children: [
        child,
        Positioned(
          right: 0,
          bottom: 0,
          child: Builder(
            builder: (source) => IconButton(
              key: ValueKey('addon-folder-${asset.id}'),
              tooltip: '${tr('editor.addons')} · ${asset.addons.length}',
              onPressed: () {
                lightHaptic();
                _showHomePanel(
                  source,
                  title: '${asset.name} · ${asset.addons.length}',
                  folder: asset.addonFolderSize,
                  child: _AddonFolder(
                    assetId: asset.id,
                    size: asset.addonFolderSize,
                    mode: store.viewMode,
                  ),
                );
              },
              icon: Icon(
                Icons.expand_more_rounded,
                size: 22,
                color: matches ? kBrandStrong : kMuted,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _AddonFolder extends StatelessWidget {
  const _AddonFolder({
    required this.assetId,
    required this.size,
    required this.mode,
  });
  final String assetId;
  final AddonFolderSize size;
  final HomeViewMode mode;

  @override
  Widget build(BuildContext context) {
    final store = context.store;
    final parent = store.assets.where((a) => a.id == assetId).firstOrNull;
    if (parent == null) return Text(tr('detail.assetNotFound'));
    final query = store.query.trim().toLowerCase();
    final items = parent.addons;
    bool match(AddonItem item) => item.name.toLowerCase().contains(query);
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = mode == HomeViewMode.list
            ? 1
            : size == AddonFolderSize.standard
            ? 2
            : 3;
        final width = (constraints.maxWidth + 8) / columns - 8;
        return Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final item
                in query.isEmpty
                    ? items
                    : [...items.where(match), ...items.where((i) => !match(i))])
              SizedBox(
                width: width,
                child: InkWell(
                  key: ValueKey('addon-item-${item.id}'),
                  borderRadius: BorderRadius.circular(14),
                  onTap: () {
                    if (ModalRoute.isCurrentOf(context) != true) return;
                    lightHaptic();
                    Navigator.of(context).push(
                      softRoute(
                        AssetDetailPage(assetId: assetId, addonId: item.id),
                      ),
                    );
                  },
                  child: _AddonMiniature(item: item, mode: mode, size: size),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _AddonMiniature extends StatelessWidget {
  const _AddonMiniature({
    required this.item,
    required this.mode,
    required this.size,
  });
  final AddonItem item;
  final HomeViewMode mode;
  final AddonFolderSize size;

  @override
  Widget build(BuildContext context) {
    final list = mode == HomeViewMode.list;
    final sticker = mode == HomeViewMode.sticker;
    final detailed = size != AddonFolderSize.compact;
    final icon = _AddonIcon(
      item,
      size: switch (size) {
        AddonFolderSize.compact => 26,
        AddonFolderSize.standard => list ? 32 : 38,
        AddonFolderSize.large => list ? 46 : 54,
      },
    );
    final name = Text(
      item.name,
      maxLines: detailed ? 2 : 1,
      overflow: TextOverflow.ellipsis,
      textAlign: list ? TextAlign.start : TextAlign.center,
      style: TextStyle(fontSize: list ? 13 : 12, height: 1.25),
    );
    final price = detailed
        ? FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              money(item.price, context.store.settings),
              style: TextStyle(
                fontSize: 11,
                color: context.isDark ? Colors.white70 : kMuted,
              ),
            ),
          )
        : null;
    final tile = DecoratedBox(
      decoration: BoxDecoration(
        color: context.isDark ? kDarkBlue : const Color(0xffedf7ff),
        borderRadius: BorderRadius.circular(sticker ? 16 : 13),
        boxShadow: sticker
            ? const [
                BoxShadow(
                  color: Color(0x22062642),
                  blurRadius: 5,
                  offset: Offset(0, 2),
                ),
              ]
            : null,
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
        child: list
            ? Row(
                children: [
                  icon,
                  const SizedBox(width: 8),
                  Expanded(flex: 2, child: name),
                  if (price != null) ...[
                    const SizedBox(width: 6),
                    Flexible(child: price),
                  ],
                ],
              )
            : Column(
                children: [
                  icon,
                  const SizedBox(height: 3),
                  name,
                  if (price != null) ...[const SizedBox(height: 3), price],
                ],
              ),
      ),
    );
    return sticker
        ? Transform.rotate(
            angle: item.id.hashCode.isEven ? -.045 : .045,
            child: tile,
          )
        : tile;
  }
}

class _AssetHomeList extends StatelessWidget {
  final List<Asset> assets;
  final AppStore store;

  const _AssetHomeList({required this.assets, required this.store});

  @override
  Widget build(BuildContext context) => SliverPadding(
    padding: const EdgeInsets.symmetric(horizontal: 10),
    sliver: SliverList(
      delegate: SliverChildBuilderDelegate(
        (context, index) {
          final asset = assets[index];
          final card = _AssetWithAddons(
            asset: asset,
            child: AssetListTileCard(asset: asset, store: store),
          );
          return Padding(
            key: ValueKey(asset.id),
            padding: const EdgeInsets.only(bottom: 10),
            child: index == 0
                ? TutorialTargetAnchor(id: 'home.assetCard', child: card)
                : card,
          );
        },
        childCount: assets.length,
        addAutomaticKeepAlives: false,
      ),
    ),
  );
}

class ResponsiveAssetGrid extends StatelessWidget {
  final List<Asset> assets;
  final AppStore store;
  const ResponsiveAssetGrid({
    super.key,
    required this.assets,
    required this.store,
  });

  int _columnCount(double width) {
    if (width >= 1180) return 5;
    if (width >= 920) return 4;
    if (width >= 620) return 3;
    return width >= 342 ? 2 : 1;
  }

  @override
  Widget build(BuildContext context) {
    final scale = math.max(
      1.0,
      MediaQuery.textScalerOf(context).scale(16) / 16,
    );
    return SliverLayoutBuilder(
      builder: (context, constraints) {
        final columns = _columnCount(constraints.crossAxisExtent / scale);
        final height = (columns >= 3 ? 180.0 : 188.0) + 80 * (scale - 1);
        return _assetGrid(
          assets,
          columns,
          height,
          (asset) => AssetGridCard(
            key: ValueKey(asset.id),
            asset: asset,
            store: store,
          ),
        );
      },
    );
  }
}

Widget _assetGrid(
  List<Asset> assets,
  int columns,
  double height,
  Widget Function(Asset asset) buildCard,
) {
  Widget item(int index) {
    final card = _AssetWithAddons(
      asset: assets[index],
      child: buildCard(assets[index]),
    );
    return index == 0
        ? TutorialTargetAnchor(id: 'home.assetCard', child: card)
        : card;
  }

  return SliverPadding(
    padding: const EdgeInsets.symmetric(horizontal: 10),
    sliver: SliverGrid(
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: columns,
        mainAxisExtent: height,
        crossAxisSpacing: 10,
        mainAxisSpacing: 10,
      ),
      delegate: SliverChildBuilderDelegate(
        (context, index) => item(index),
        childCount: assets.length,
        addAutomaticKeepAlives: false,
      ),
    ),
  );
}

double _assetStickerCardHeight(TextScaler textScaler) =>
    176 + 5 * math.max(0, textScaler.scale(16) - 16);

class AssetStickerGrid extends StatelessWidget {
  final List<Asset> assets;
  final AppStore store;

  const AssetStickerGrid({
    super.key,
    required this.assets,
    required this.store,
  });

  @override
  Widget build(BuildContext context) {
    final textScaler = MediaQuery.textScalerOf(context);
    final scale = math.max(1.0, textScaler.scale(16) / 16);
    return SliverLayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.crossAxisExtent / scale >= 342 ? 2 : 1;
        return _assetGrid(
          assets,
          columns,
          _assetStickerCardHeight(textScaler),
          (asset) => AssetStickerChip(
            key: ValueKey(asset.id),
            asset: asset,
            store: store,
          ),
        );
      },
    );
  }
}

class HomeHeroHeader extends StatelessWidget {
  final AppStore store;
  final int visibleCount;
  const HomeHeroHeader({
    super.key,
    required this.store,
    required this.visibleCount,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: ValoraPageTitle(appDisplayName(context))),
              _HeaderGlassPill(
                onSearch: (sourceContext) {
                  lightHaptic();
                  showSearchSheet(sourceContext);
                },
                onFilter: (sourceContext) {
                  lightHaptic();
                  showFilterSheet(sourceContext);
                },
              ),
            ],
          ),
          const SizedBox(height: 18),
          TutorialTargetAnchor(
            id: 'home.overview',
            child: AssetOverviewCard(store: store, visibleCount: visibleCount),
          ),
        ],
      ),
    );
  }
}

class HomeTopGradientWash extends StatelessWidget {
  const HomeTopGradientWash({super.key});

  @override
  Widget build(BuildContext context) {
    if (context.isDark) {
      return const DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF07151C), Color(0xFF0A0D0E), Color(0x000A0D0E)],
            stops: [0, .58, 1],
          ),
        ),
      );
    }
    return Stack(
      children: [
        const Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Color(0xFFBFEAFF),
                  Color(0xFFD9F3FF),
                  Color(0xFFF6FCFF),
                  Color(0x00FFFFFF),
                ],
                stops: [0, .42, .74, 1],
              ),
            ),
          ),
        ),
        Positioned(
          right: -64,
          top: -52,
          width: 230,
          height: 230,
          child: DecoratedBox(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(
                colors: [
                  Colors.white.withOpacity(.62),
                  Colors.white.withOpacity(0),
                ],
              ),
            ),
          ),
        ),
        Positioned(
          left: -70,
          top: 78,
          width: 210,
          height: 210,
          child: DecoratedBox(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(
                colors: [kBrand.withOpacity(.22), kBrand.withOpacity(0)],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _HeaderGlassPill extends StatelessWidget {
  final ValueChanged<BuildContext> onSearch;
  final ValueChanged<BuildContext> onFilter;
  const _HeaderGlassPill({required this.onSearch, required this.onFilter});

  @override
  Widget build(BuildContext context) {
    final actions = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        ValoraMotionTrigger(
          builder: (source) => IconButton(
            tooltip: tr('home.searchTitle'),
            onPressed: () => onSearch(source),
            icon: const Icon(Icons.search_rounded),
          ),
        ),
        ValoraMotionTrigger(
          builder: (source) => IconButton(
            tooltip: tr('home.filterTitle'),
            onPressed: () => onFilter(source),
            icon: const Icon(Icons.tune_rounded),
          ),
        ),
      ],
    );
    if (valoraUseSceneLiquidGlass(context)) {
      return SizedBox(
        width: 96,
        height: 48,
        child: ValoraGlassMaterial(
          radius: 999,
          blur: 3,
          lite: Scrollable.maybeOf(context) != null,
          tint: context.isDark
              ? const Color(0x88253140)
              : const Color(0xA3FFFFFF),
          child: actions,
        ),
      );
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(999),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 28, sigmaY: 28),
        child: Container(
          height: 48,
          decoration: BoxDecoration(
            color: context.isDark
                ? Colors.white.withOpacity(.10)
                : Colors.white.withOpacity(.64),
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: Colors.white.withOpacity(context.isDark ? .12 : .76),
            ),
          ),
          child: actions,
        ),
      ),
    );
  }
}

class AssetOverviewCard extends StatelessWidget {
  final AppStore store;
  final int visibleCount;
  const AssetOverviewCard({
    super.key,
    required this.store,
    required this.visibleCount,
  });

  @override
  Widget build(BuildContext context) {
    final total = math.max(store.assets.length, 1);
    final serving = store.statusCount(AssetStatus.serving);
    final retired = store.statusCount(AssetStatus.retired);
    final sold = store.statusCount(AssetStatus.sold);
    final gifted = store.statusCount(AssetStatus.gifted);
    final dark = context.isDark;
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 17, 18, 16),
      decoration: BoxDecoration(
        color: dark
            ? kCardDark.withOpacity(.98)
            : Colors.white.withOpacity(.96),
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: Colors.white.withOpacity(dark ? .08 : .85)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(dark ? .28 : .055),
            blurRadius: 30,
            spreadRadius: -16,
            offset: const Offset(0, 18),
          ),
          BoxShadow(
            color: kBrand.withOpacity(dark ? .04 : .13),
            blurRadius: 24,
            spreadRadius: -16,
            offset: const Offset(0, -8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                tr('home.overviewTitle'),
                style: TextStyle(
                  fontWeight: FontWeight.normal,
                  fontSize: 16,
                  letterSpacing: .15,
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: dark
                      ? Colors.white.withOpacity(.07)
                      : const Color(0xFFF3F3F4),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  '$visibleCount/${store.assets.length}',
                  style: TextStyle(
                    fontWeight: FontWeight.normal,
                    fontSize: 12.5,
                    color: dark
                        ? Colors.white.withOpacity(.70)
                        : const Color(0xFF4F5056),
                    letterSpacing: -.1,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                flex: 11,
                child: _OverviewMoneyBlock(
                  label: tr('home.totalAssets'),
                  value: store.getTotalAssetValue(),
                  store: store,
                  emphasized: true,
                ),
              ),
              const SizedBox(width: 18),
              Expanded(
                flex: 10,
                child: _OverviewMoneyBlock(
                  label: tr('home.avgDailyCost'),
                  value: store.getAverageDailyCost(),
                  store: store,
                ),
              ),
            ],
          ),
          const SizedBox(height: 22),
          const DottedDivider(),
          const SizedBox(height: 17),
          Row(
            children: [
              Expanded(
                child: StatusProgress(
                  label: tr('home.statusServing'),
                  count: serving,
                  total: total,
                  color: kBrandStrong,
                  onTap: () => store.setStatusFilter('serving'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: StatusProgress(
                  label: tr('home.statusRetired'),
                  count: retired,
                  total: total,
                  color: const Color(0xFFFFC400),
                  onTap: () => store.setStatusFilter('retired'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: StatusProgress(
                  label: tr('home.statusSold'),
                  count: sold,
                  total: total,
                  color: const Color(0xFFA6A6AA),
                  onTap: () => store.setStatusFilter('sold'),
                ),
              ),
              if (gifted > 0) ...[
                const SizedBox(width: 10),
                Expanded(
                  child: StatusProgress(
                    label: tr('status.giftGroup'),
                    count: gifted,
                    total: total,
                    color: const Color(0xff9676d9),
                    onTap: () => store.setStatusFilter('gifted'),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class _OverviewMoneyBlock extends StatelessWidget {
  final String label;
  final double value;
  final AppStore store;
  final bool emphasized;
  const _OverviewMoneyBlock({
    required this.label,
    required this.value,
    required this.store,
    this.emphasized = false,
  });

  @override
  Widget build(BuildContext context) {
    final dark = context.isDark;
    final amountStyle = TextStyle(
      color: dark ? Colors.white.withOpacity(.94) : const Color(0xFF202124),
      fontWeight: FontWeight.w700,
      fontSize: emphasized ? 26 : 24,
      height: 1.04,
      letterSpacing: -1.05,
    );
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: () {
        lightHaptic();
        _showAmountHint(context, label, money(value, store.settings));
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: TextStyle(
                fontSize: 15,
                color: dark
                    ? Colors.white.withOpacity(.46)
                    : const Color(0xFF9DA0A6),
                fontWeight: FontWeight.w600,
                height: 1,
              ),
            ),
            const SizedBox(height: 10),
            RollingMoney(
              value: value,
              settings: store.settings,
              style: amountStyle,
            ),
          ],
        ),
      ),
    );
  }
}

void _showAmountHint(BuildContext context, String label, String amount) {
  final dark = context.isDark;
  final messenger = ScaffoldMessenger.of(context);
  final text = Text(
    '$label  $amount',
    textAlign: TextAlign.center,
    style: TextStyle(
      color: dark ? Colors.white : kText,
      fontWeight: FontWeight.w500,
      fontSize: 16,
    ),
  );
  final tint = (dark ? kCardDark : Colors.white).withValues(alpha: .8);
  final content = Padding(
    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 15),
    child: text,
  );
  messenger.removeCurrentSnackBar();
  messenger.showSnackBar(
    SnackBar(
      key: const ValueKey('home.amountHint'),
      duration: const Duration(seconds: 2),
      behavior: SnackBarBehavior.floating,
      backgroundColor: Colors.transparent,
      elevation: 0,
      padding: EdgeInsets.zero,
      margin: EdgeInsets.fromLTRB(20, 0, 20, valoraPageBottomInset(context)),
      content: valoraUseSceneLiquidGlass(context)
          ? ValoraGlassMaterial(
              radius: 26,
              lite: true,
              blur: 18,
              tint: tint,
              child: content,
            )
          : ValoraGlassBackdrop(
              radius: 26,
              blur: 18,
              child: ColoredBox(color: tint, child: content),
            ),
    ),
    snackBarAnimationStyle: _valoraAnimationStyle(
      context,
      enter: _ValoraMotion.control,
      exit: _ValoraMotion.press,
    ),
  );
}

class StatusProgress extends StatelessWidget {
  final String label;
  final int count;
  final int total;
  final Color color;
  final VoidCallback? onTap;
  const StatusProgress({
    super.key,
    required this.label,
    required this.count,
    required this.total,
    required this.color,
    this.onTap,
  });
  @override
  Widget build(BuildContext context) {
    final ratio = total <= 0 ? 0.0 : (count / total).clamp(0.0, 1.0);
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: onTap == null
          ? null
          : () {
              lightHaptic();
              onTap!.call();
            },
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            RichText(
              text: TextSpan(
                style: DefaultTextStyle.of(context).style.copyWith(
                  fontSize: 13,
                  color: kMuted,
                  fontWeight: FontWeight.normal,
                ),
                children: [
                  TextSpan(text: label),
                  const TextSpan(text: '  '),
                  TextSpan(
                    text: '$count',
                    style: TextStyle(
                      color: context.isDark
                          ? Colors.white.withOpacity(.82)
                          : kText,
                      fontWeight: FontWeight.normal,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: Stack(
                children: [
                  Container(
                    height: 7,
                    color: context.isDark
                        ? Colors.white.withOpacity(.08)
                        : const Color(0xFFEDEEEF),
                  ),
                  AnimatedFractionallySizedBox(
                    alignment: Alignment.centerLeft,
                    widthFactor: ratio,
                    duration: _ValoraMotion.spatial(
                      context,
                      _ValoraMotion.metric,
                    ),
                    curve: _ValoraMotion.ease,
                    child: Container(height: 7, color: color),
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

class DottedDivider extends StatelessWidget {
  const DottedDivider({super.key});
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final count = math.max(1, (constraints.maxWidth / 9).floor());
      return Row(
        children: List.generate(
          count,
          (i) => Expanded(
            child: Container(
              height: 1.2,
              margin: const EdgeInsets.symmetric(horizontal: 2),
              decoration: BoxDecoration(
                color: kMuted.withOpacity(.13),
                borderRadius: BorderRadius.circular(999),
              ),
            ),
          ),
        ),
      );
    },
  );
}

class RollingMoney extends StatefulWidget {
  final double value;
  final AppSettings settings;
  final TextStyle style;
  const RollingMoney({
    super.key,
    required this.value,
    required this.settings,
    required this.style,
  });
  @override
  State<RollingMoney> createState() => _RollingMoneyState();
}

class _RollingMoneyState extends State<RollingMoney>
    with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(
    vsync: this,
    duration: _ValoraMotion.metric,
    value: 1,
  );
  late double _from;
  late double _to;

  double get _displayed {
    if (!_from.isFinite || !_to.isFinite || !(_to - _from).isFinite) return _to;
    return lerpDouble(
      _from,
      _to,
      _ValoraMotion.ease.transform(_controller.value),
    )!;
  }

  @override
  void initState() {
    super.initState();
    _from = _to = widget.value;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (valoraMotionTier(context) != ValoraMotionTier.full) {
      _controller.value = 1;
    }
  }

  @override
  void didUpdateWidget(covariant RollingMoney oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.value != widget.value) {
      _from = _displayed;
      _to = widget.value;
      if (!_from.isFinite || !_to.isFinite || !(_to - _from).isFinite) {
        _from = _to;
        _controller.value = 1;
      } else if (valoraMotionTier(context) == ValoraMotionTier.full) {
        _controller.forward(from: 0);
      } else {
        _controller.value = 1;
      }
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: money(widget.value, widget.settings),
      excludeSemantics: true,
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) => Text(
          money(_displayed, widget.settings),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: widget.style,
        ),
      ),
    );
  }
}

class LifecycleDashboardCard extends StatelessWidget {
  final AppStore store;
  const LifecycleDashboardCard({super.key, required this.store});

  @override
  Widget build(BuildContext context) {
    final analytics = store.analyticsSnapshot;
    final totalCost = analytics.totalPurchaseCost;
    final totalValue = analytics.totalAssetValue;
    final recovered = analytics.lifecycleRecoveredValue;
    final consumed = analytics.lifecycleNetConsumption;
    final maxValue = math.max(math.max(totalCost, totalValue + recovered), 1.0);
    final chartRatios = [
      math.max(totalValue, 0) / maxValue,
      math.max(recovered, 0) / maxValue,
      math.max(consumed, 0) / maxValue,
    ];
    final canShowChart =
        [
          totalCost,
          totalValue,
          recovered,
          consumed,
          maxValue,
        ].every((value) => value.isFinite) &&
        chartRatios.every((value) => value.isFinite);
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: kBrand.withOpacity(.18),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(
                  Icons.account_balance_wallet_rounded,
                  color: kBrandStrong,
                  size: 21,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      tr('home.lifecycleLedger'),
                      style: const TextStyle(
                        fontWeight: FontWeight.normal,
                        fontSize: 17,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      tr('home.lifecycleLedgerDesc'),
                      style: const TextStyle(color: kMuted, fontSize: 12),
                    ),
                  ],
                ),
              ),
              ValoraMotionTrigger(
                builder: (sourceContext) => TextButton.icon(
                  onPressed: () =>
                      showRecoveryRecordSheet(sourceContext, store),
                  icon: const Icon(Icons.add_rounded, size: 17),
                  label: Text(tr('home.recordRecovery')),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          if (canShowChart)
            ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: Row(
                children: [
                  Flexible(
                    flex: math.max(
                      (chartRatios[0].clamp(0.0, 1.0) * 1000).round(),
                      1,
                    ),
                    child: Container(height: 10, color: kBrandStrong),
                  ),
                  Flexible(
                    flex: math.max(
                      (chartRatios[1].clamp(0.0, 1.0) * 1000).round(),
                      1,
                    ),
                    child: Container(
                      height: 10,
                      color: const Color(0xFF4ADE80),
                    ),
                  ),
                  Flexible(
                    flex: math.max(
                      (chartRatios[2].clamp(0.0, 1.0) * 1000).round(),
                      1,
                    ),
                    child: Container(
                      height: 10,
                      color: const Color(0xFFFFB020),
                    ),
                  ),
                ],
              ),
            )
          else
            Text(
              tr('common.valueOutOfRange'),
              style: const TextStyle(color: kMuted, fontSize: 12),
            ),
          const SizedBox(height: 12),
          GridWrap(
            children: [
              DetailCell(
                label: tr('home.totalInvested'),
                value: money(totalCost, store.settings),
              ),
              DetailCell(
                label: tr('home.currentNetValue'),
                value: money(totalValue, store.settings),
              ),
              DetailCell(
                label: tr('home.valueRecovery'),
                value: money(recovered, store.settings),
              ),
              DetailCell(
                label: tr('home.netConsumption'),
                value: money(consumed, store.settings),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class WalletLeakCard extends StatelessWidget {
  final AppStore store;
  const WalletLeakCard({super.key, required this.store});

  @override
  Widget build(BuildContext context) {
    final leaks = store.walletLeaks(limit: 3);
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.warning_amber_rounded, color: kDanger),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  tr('home.walletLeakTitle'),
                  style: TextStyle(fontWeight: FontWeight.normal, fontSize: 18),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            tr('home.walletLeakDesc'),
            style: TextStyle(color: kMuted, fontSize: 12),
          ),
          const SizedBox(height: 12),
          ...leaks.map(
            (item) => ValoraSharedSurface(
              tag: ValoraMotionTag('home-leak', item.asset.id),
              child: InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: () => Navigator.of(context).push(
                  valoraSharedRoute(
                    context,
                    AssetDetailPage(
                      assetId: item.asset.id,
                      motionTag: ValoraMotionTag('home-leak', item.asset.id),
                    ),
                  ),
                ),
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Row(
                    children: [
                      AssetIcon(asset: item.asset, store: store, size: 42),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              item.asset.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontWeight: FontWeight.normal,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${item.reason} · ${money(item.asset.dailyCost, store.settings)} ${tr('home.perDay')}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: kMuted,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Icon(Icons.chevron_right_rounded, color: kMuted),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class StatusAndViewRow extends StatelessWidget {
  final AppStore store;
  const StatusAndViewRow({super.key, required this.store});

  @override
  Widget build(BuildContext context) {
    final status = [
      (tr('common.all'), 'all'),
      (tr('AssetStatus.serving'), 'serving'),
      (tr('AssetStatus.retired'), 'retired'),
      (tr('AssetStatus.sold'), 'sold'),
      if (store.assets.any((a) => a.status == AssetStatus.gifted) ||
          store.statusFilter == 'gifted')
        (tr('status.giftGroup'), 'gifted'),
      for (final name in {
        for (final a in store.assets)
          if (a.customStatus.isNotEmpty) a.customStatus,
      })
        (name, 'custom:$name'),
    ];
    return Row(
      children: [
        Expanded(
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: status
                  .map(
                    (item) => Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        chipAnimationStyle: _ValoraMotion.chipStyle(context),
                        label: Text(item.$1),
                        selected: store.statusFilter == item.$2,
                        onSelected: (_) {
                          tapHaptic();
                          store.setStatusFilter(item.$2);
                        },
                      ),
                    ),
                  )
                  .toList(),
            ),
          ),
        ),
        ValoraMotionTrigger(
          builder: (sourceContext) => Tooltip(
            message: tr('home.sortAndDisplayStyle'),
            child: HeaderIcon(
              icon: Icons.sort_rounded,
              size: kValoraMinimumTouchTarget,
              onTap: () => showSortSheet(sourceContext),
            ),
          ),
        ),
      ],
    );
  }
}

class FilterPill extends StatelessWidget {
  final String label;
  final bool active;
  final VoidCallback onTap;
  const FilterPill({
    super.key,
    required this.label,
    required this.active,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: Semantics(
        button: true,
        label: label,
        selected: active,
        onTap: onTap,
        child: InkWell(
          borderRadius: BorderRadius.circular(999),
          onTap: () {
            tapHaptic();
            onTap();
          },
          child: ValoraMinimumTouchTarget(
            child: AnimatedContainer(
              duration: valoraMotionDuration(context, _ValoraMotion.control),
              curve: _ValoraMotion.ease,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
              decoration: BoxDecoration(
                color: active ? kBrand : (context.isDark ? kSoftDark : kSoft),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                label,
                style: TextStyle(
                  color: active
                      ? kBrandInk
                      : (context.isDark
                            ? Colors.white.withOpacity(.86)
                            : kText),
                  fontWeight: FontWeight.normal,
                  fontSize: 13,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class PricelessHomeCard extends StatelessWidget {
  final AppStore store;
  const PricelessHomeCard({super.key, required this.store});

  @override
  Widget build(BuildContext context) {
    final rows = store.pricelessAssets(limit: 3);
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
                  tr('home.pricelessTitle'),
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
            tr('home.pricelessDesc'),
            style: TextStyle(color: kMuted, fontSize: 12, height: 1.35),
          ),
          const SizedBox(height: 10),
          ...rows.map(
            (asset) => ValoraSharedSurface(
              tag: ValoraMotionTag('home-priceless', asset.id),
              child: InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: () => Navigator.of(context).push(
                  valoraSharedRoute(
                    context,
                    AssetDetailPage(
                      assetId: asset.id,
                      motionTag: ValoraMotionTag('home-priceless', asset.id),
                    ),
                  ),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(
                    children: [
                      AssetIcon(asset: asset, store: store, size: 42),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              asset.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontWeight: FontWeight.normal,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${tr('asset.recordDate')} ${dateText(asset.purchaseDate)}',
                              style: const TextStyle(
                                color: kMuted,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Text(
                        '${asset.serviceDays} ${tr('time.day')}',
                        style: const TextStyle(fontWeight: FontWeight.normal),
                      ),
                      const SizedBox(width: 4),
                      const Icon(Icons.chevron_right_rounded, color: kMuted),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class HeaderIcon extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;
  final double size;
  const HeaderIcon({
    super.key,
    required this.icon,
    required this.onTap,
    this.size = 44,
  });

  @override
  Widget build(BuildContext context) {
    return ValoraGlassIconButton(icon: icon, onTap: onTap, size: size);
  }
}

void _openAssetFromHome(BuildContext context, String assetId) {
  final navigator = Navigator.of(context);
  if (ModalRoute.of(context)?.isCurrent != true ||
      navigator.userGestureInProgress) {
    return;
  }
  lightHaptic();
  final detail = AssetDetailPage(assetId: assetId, sharedFromHome: true);
  navigator.push(
    _valoraFocusedRoute<void>(
      valoraMotionTier(context) == ValoraMotionTier.full
          ? _ValoraBackFocusGuard(child: detail)
          : detail,
      'valora:detail:AssetDetailPage',
      style: ValoraRouteStyle.detail,
      stagedContent: true,
    ),
  );
}

class AssetGridCard extends StatelessWidget {
  final Asset asset;
  final AppStore store;
  const AssetGridCard({super.key, required this.asset, required this.store});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(24),
      onTap: () => _openAssetFromHome(context, asset.id),
      child: AppCard(
        assetMotionId: asset.id,
        padding: const EdgeInsets.fromLTRB(13, 13, 13, 12),
        child: SizedBox.expand(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _AssetCoverHero(asset: asset, size: 58),
                  Expanded(
                    child: Align(
                      alignment: AlignmentDirectional.topEnd,
                      child: _AssetLayoutText(
                        child: StatusBadge(
                          status: asset.status,
                          name: asset.statusLabel,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const Spacer(),
              _AssetLayoutText(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      asset.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 15.2,
                        fontWeight: FontWeight.normal,
                        height: 1.14,
                        letterSpacing: -.08,
                      ),
                    ),
                    const SizedBox(height: 4),
                    HomeAssetMetaLine(
                      asset: asset,
                      store: store,
                      baseFontSize: 12.0,
                    ),
                    const SizedBox(height: 12),
                    Padding(
                      padding: EdgeInsets.only(
                        right: asset.addons.isEmpty ? 0 : 26,
                      ),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: RichText(
                          text: TextSpan(
                            style: DefaultTextStyle.of(context).style,
                            children: [
                              TextSpan(
                                text: assetMetricCompactValue(
                                  asset,
                                  store.settings,
                                ),
                                style: TextStyle(
                                  fontWeight: FontWeight.normal,
                                  fontSize: 18.2,
                                  height: 1,
                                  letterSpacing: -.45,
                                  color: context.isDark
                                      ? Colors.white.withOpacity(.92)
                                      : kText,
                                ),
                              ),
                              TextSpan(
                                text: assetMetricCompactSuffix(asset),
                                style: TextStyle(
                                  color: kMuted,
                                  fontWeight: FontWeight.normal,
                                  fontSize: 12.8,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class AssetListTileCard extends StatelessWidget {
  final Asset asset;
  final AppStore store;
  const AssetListTileCard({
    super.key,
    required this.asset,
    required this.store,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(22),
      onTap: () => _openAssetFromHome(context, asset.id),
      child: AppCard(
        assetMotionId: asset.id,
        padding: const EdgeInsets.all(12),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 70),
          child: Row(
            children: [
              _AssetCoverHero(asset: asset, size: 52),
              const SizedBox(width: 12),
              Expanded(
                child: _AssetLayoutText(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              asset.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontWeight: FontWeight.normal,
                                fontSize: 15.5,
                              ),
                            ),
                          ),
                          Flexible(
                            child: StatusBadge(
                              status: asset.status,
                              name: asset.statusLabel,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 5),
                      HomeAssetMetaLine(
                        asset: asset,
                        store: store,
                        baseFontSize: 12.2,
                        spaced: true,
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 10),
              _AssetLayoutText(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      assetMetricCompactValue(asset, store.settings),
                      style: const TextStyle(
                        fontWeight: FontWeight.normal,
                        fontSize: 16,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Padding(
                      padding: EdgeInsets.only(
                        right: asset.addons.isEmpty ? 0 : 25,
                      ),
                      child: Text(
                        asset.isPriceless
                            ? tr('home.sinceLast')
                            : tr('home.perDay'),
                        style: TextStyle(color: kMuted, fontSize: 12),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class AssetStickerChip extends StatelessWidget {
  final Asset asset;
  final AppStore store;
  const AssetStickerChip({super.key, required this.asset, required this.store});

  @override
  Widget build(BuildContext context) {
    final dark = context.isDark;
    final hash = asset.id.hashCode.abs();
    const tilts = [-0.062, 0.052, -0.044, 0.058, -0.050];
    final bg = dark ? kCardDark.withOpacity(.96) : Colors.white;
    final borderColor = (dark ? Colors.white : Colors.black).withOpacity(
      dark ? .07 : .045,
    );
    final titleColor = dark ? Colors.white.withOpacity(.92) : kText;
    final metaColor = dark ? Colors.white.withOpacity(.58) : kMuted;
    return LayoutBuilder(
      builder: (context, constraints) {
        const size = 58.0;
        const padding = 12.0;
        final height = constraints.constrainHeight(
          _assetStickerCardHeight(MediaQuery.textScalerOf(context)),
        );
        final tilt =
            tilts[hash % tilts.length] *
            math.min(1.0, 180 / constraints.maxWidth);
        final center = Offset(constraints.maxWidth / 2, height / 2);
        const iconInset = padding + size / 2;
        final iconX = Directionality.of(context) == TextDirection.rtl
            ? constraints.maxWidth - iconInset
            : iconInset;
        final offset = Offset(iconX, iconInset) - center;
        final anchor =
            center +
            Offset(
              offset.dx * math.cos(tilt) - offset.dy * math.sin(tilt),
              offset.dx * math.sin(tilt) + offset.dy * math.cos(tilt),
            );
        final decoration = BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(26),
          border: Border.all(color: borderColor),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(dark ? .28 : .135),
              blurRadius: 34,
              spreadRadius: -9,
              offset: const Offset(0, 24),
            ),
            BoxShadow(
              color: Colors.black.withOpacity(dark ? .14 : .060),
              blurRadius: 12,
              spreadRadius: -6,
              offset: const Offset(0, 8),
            ),
          ],
        );
        return InkWell(
          borderRadius: BorderRadius.circular(26),
          onTap: () => _openAssetFromHome(context, asset.id),
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned.fill(
                child: _AssetCardSurface(
                  assetId: asset.id,
                  decoration: decoration,
                  tilt: tilt,
                ),
              ),
              _AssetLayoutText(
                child: Transform.rotate(
                  angle: tilt,
                  child: SizedBox(
                    width: double.infinity,
                    height: height,
                    child: Padding(
                      padding: const EdgeInsets.all(padding)
                          .add(decoration.padding),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const SizedBox.square(dimension: size),
                              Expanded(
                                child: Align(
                                  alignment: AlignmentDirectional.topEnd,
                                  child: StatusBadge(
                                    status: asset.status,
                                    name: asset.statusLabel,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          Expanded(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.end,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Flexible(
                                  child: Text(
                                    asset.name,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: titleColor,
                                      fontSize: 16,
                                      height: 1.18,
                                      letterSpacing: -.2,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Padding(
                                  padding: EdgeInsets.only(
                                    right: asset.addons.isEmpty ? 0 : 28,
                                  ),
                                  child: Text.rich(
                                    TextSpan(
                                      style: TextStyle(color: titleColor),
                                      children: [
                                        TextSpan(
                                          text: assetMetricCompactValue(
                                            asset,
                                            store.settings,
                                          ),
                                          style: const TextStyle(
                                            fontSize: 19,
                                            letterSpacing: -.55,
                                          ),
                                        ),
                                        TextSpan(
                                          text: assetMetricCompactSuffix(asset),
                                          style: TextStyle(
                                            color: metaColor,
                                            fontSize: 13,
                                          ),
                                        ),
                                      ],
                                    ),
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              Positioned(
                left: anchor.dx - size / 2,
                top: anchor.dy - size / 2,
                child: IgnorePointer(
                  child: _AssetCoverHero(asset: asset, size: size),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class AppCard extends StatelessWidget {
  final Widget child;
  final EdgeInsets padding;
  final String? assetMotionId;
  final bool assetMotionDestination;
  const AppCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(12),
    this.assetMotionId,
    this.assetMotionDestination = false,
  });

  @override
  Widget build(BuildContext context) {
    final decoration = BoxDecoration(
      color: context.isDark ? kCardDark.withOpacity(.96) : Colors.white,
      borderRadius: BorderRadius.circular(22),
      boxShadow: [softShadow(context)],
      border: Border.all(
        color: (context.isDark ? Colors.white : Colors.black).withOpacity(
          context.isDark ? 0.065 : 0.04,
        ),
      ),
    );
    final assetId = assetMotionId;
    if (assetId == null) {
      return Container(padding: padding, decoration: decoration, child: child);
    }
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned.fill(
          child: _AssetCardSurface(
            assetId: assetId,
            decoration: decoration,
            destination: assetMotionDestination,
          ),
        ),
        Padding(padding: padding.add(decoration.padding), child: child),
      ],
    );
  }
}

BoxShadow softShadow(BuildContext context) => BoxShadow(
  color: Colors.black.withOpacity(context.isDark ? 0.18 : 0.06),
  blurRadius: 12,
  offset: const Offset(0, 4),
);

class AssetIcon extends StatelessWidget {
  final Asset asset;
  final AppStore? store;
  final double size;
  const AssetIcon({super.key, required this.asset, this.store, this.size = 54});

  @override
  Widget build(BuildContext context) {
    final spec = kThreeDIconSpecs[asset.iconValue.trim()];
    if (spec?.sticker != null) {
      return RepaintBoundary(child: spec!.stickerImage(size));
    }
    final c = parseColor(
      (store ?? context.store).categoryById(asset.categoryId)?.color ??
          '#7cc6f2',
    );
    final isImage = isValoraImageIcon(asset.iconValue);
    final isSticker = isImage && isValoraStickerImage(asset.iconValue);
    // 图片封面/裁切贴纸按“方形圆角”稳定显示，避免保存或导入后又被首页圆形容器二次裁掉。
    // Emoji/3D 图标仍保留圆形底，保证不同尺寸设备上的视觉中心一致。
    return RepaintBoundary(
      child: SizedBox.square(
        dimension: size,
        child: AnimatedContainer(
          key: ValueKey(isImage),
          duration: valoraMotionDuration(context, _ValoraMotion.control),
          curve: _ValoraMotion.ease,
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: isImage
                ? (context.isDark
                      ? Colors.white.withOpacity(.045)
                      : const Color(0xFFF6FAFD))
                : c.withOpacity(0.20),
            shape: isImage ? BoxShape.rectangle : BoxShape.circle,
            borderRadius: isImage ? BorderRadius.circular(size * .28) : null,
            border: isImage
                ? Border.all(
                    color: (context.isDark ? Colors.white : Colors.black)
                        .withOpacity(.045),
                  )
                : null,
          ),
          child: Padding(
            padding: EdgeInsets.all(
              isImage ? (isSticker ? size * .045 : 0) : size * .075,
            ),
            child: valoraIconVisual(
              context,
              asset.iconValue,
              emojiSize: size * .52,
              borderRadius: isImage ? size * .28 : size,
            ),
          ),
        ),
      ),
    );
  }
}

class StatusBadge extends StatelessWidget {
  final AssetStatus status;
  final String? name;
  const StatusBadge({super.key, required this.status, this.name});

  @override
  Widget build(BuildContext context) {
    final dot = status == AssetStatus.serving
        ? kBrandStrong
        : status == AssetStatus.retired
        ? const Color(0xFFFFC400)
        : status == AssetStatus.gifted
        ? const Color(0xff9676d9)
        : const Color(0xFFA6A6AA);
    final label = name ?? status.localizedLabel;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: context.isDark
            ? Colors.white.withOpacity(.055)
            : const Color(0xFFF7F7F7),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: (context.isDark ? Colors.white : Colors.black).withOpacity(
            .035,
          ),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(color: dot, shape: BoxShape.circle),
          ),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: context.isDark
                    ? Colors.white.withOpacity(.82)
                    : kText.withOpacity(.80),
                fontSize: 11.5,
                fontWeight: FontWeight.normal,
                height: 1,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class TargetProgressBar extends StatelessWidget {
  final double ratio;
  final String label;
  const TargetProgressBar({
    super.key,
    required this.ratio,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    final safeRatio = ratio.isFinite ? ratio.clamp(0.0, 1.0).toDouble() : null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: const TextStyle(color: kMuted, fontSize: 12),
              ),
            ),
            Text(
              safeRatio == null
                  ? tr('common.valueOutOfRange')
                  : '${(safeRatio * 100).round()}%',
              style: const TextStyle(
                fontWeight: FontWeight.normal,
                fontSize: 12,
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(999),
          child: LinearProgressIndicator(
            value: safeRatio ?? 0,
            minHeight: 8,
            backgroundColor: context.isDark
                ? Colors.white12
                : const Color(0xFFE7EDF2),
            color: kBrandStrong,
          ),
        ),
      ],
    );
  }
}

class TinyTag extends StatelessWidget {
  final String label;
  final Color color;
  const TinyTag({super.key, required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withOpacity(0.16),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: context.isDark
              ? Colors.white.withOpacity(.86)
              : (color.computeLuminance() > 0.55 ? kText : color),
          fontSize: 11,
          fontWeight: FontWeight.normal,
        ),
      ),
    );
  }
}

class EmptyStateCard extends StatelessWidget {
  final String icon;
  final String title;
  final String subtitle;
  final String? actionLabel;
  final VoidCallback? onAction;
  const EmptyStateCard({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    this.actionLabel,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Column(
        children: [
          Text(icon, style: const TextStyle(fontSize: 31)),
          const SizedBox(height: 10),
          Text(
            title,
            style: const TextStyle(fontWeight: FontWeight.normal, fontSize: 18),
          ),
          const SizedBox(height: 6),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: const TextStyle(color: kMuted),
          ),
          if (actionLabel != null && onAction != null) ...[
            const SizedBox(height: 14),
            FilledButton(onPressed: onAction, child: Text(actionLabel!)),
          ],
        ],
      ),
    );
  }
}

class _HomePanelReveal extends CustomClipper<RRect> {
  _HomePanelReveal(this.origin, this.progress, this.upward)
    : super(reclip: progress);
  final Rect origin;
  final bool upward;
  final Animation<double> progress;

  @override
  RRect getClip(Size size) {
    final bounds = Rect.lerp(
      upward ? origin.translate(0, size.height) : origin,
      Offset.zero & size,
      progress.value,
    )!;
    return RRect.fromRectAndRadius(bounds, const Radius.circular(26));
  }

  @override
  bool shouldReclip(_HomePanelReveal old) =>
      upward != old.upward || origin != old.origin || progress != old.progress;
}

Future<void> _showHomePanel(
  BuildContext context, {
  required String title,
  required Widget child,
  bool search = false,
  AddonFolderSize? folder,
}) {
  final overlay =
      Navigator.of(
            context,
            rootNavigator: true,
          ).overlay!.context.findRenderObject()!
          as RenderBox;
  final source = context.findRenderObject()! as RenderBox;
  final anchor = MatrixUtils.transformRect(
    source.getTransformTo(overlay),
    Offset.zero & source.size,
  );
  final dark = context.isDark;
  final glass = valoraUseSceneLiquidGlass(context);
  final motion = valoraMotionTier(context);
  final tint = (dark ? kCardDark : Colors.white).withValues(
    alpha: MediaQuery.highContrastOf(context)
        ? 1
        : dark
        ? .88
        : .82,
  );
  return showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
    barrierColor: kBrandInk.withValues(alpha: dark ? .32 : .14),
    transitionDuration: valoraMotionDuration(context, _ValoraMotion.sheetEnter),
    transitionBuilder: (_, animation, secondary, panel) =>
        motion == ValoraMotionTier.reduced
        ? FadeTransition(opacity: animation, child: panel)
        : panel,
    pageBuilder: (panel, animation, secondary) {
      final padding = MediaQuery.viewPaddingOf(panel);
      final screen = MediaQuery.sizeOf(panel);
      final preferred = switch (folder) {
        AddonFolderSize.compact => 236.0,
        AddonFolderSize.standard => 288.0,
        _ => 368.0,
      };
      final width = math.min(preferred, screen.width - padding.horizontal - 20);
      final left =
          (folder != null
                  ? anchor.center.dx - width / 2
                  : anchor.right + (search ? 48 : 0) - width)
              .clamp(
                padding.left + 10,
                math.max(
                  padding.left + 10,
                  screen.width - padding.right - width - 10,
                ),
              )
              .toDouble();
      final upward = folder != null && anchor.center.dy > screen.height / 2;
      final top = math.max(padding.top + 6, upward ? 0.0 : anchor.top);
      final bottom = math.max(
        math.max(MediaQuery.viewInsetsOf(panel).bottom, padding.bottom) + 10,
        upward ? screen.height - anchor.bottom : 0.0,
      );
      final progress = animation.drive(CurveTween(curve: _ValoraMotion.spring));
      final content = Material(
        type: MaterialType.transparency,
        child: SingleChildScrollView(
          padding: EdgeInsets.all(search ? 10 : 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (!search)
                Row(
                  children: [
                    Icon(
                      folder == null
                          ? Icons.tune_rounded
                          : Icons.folder_rounded,
                      size: 20,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(panel).textTheme.titleMedium,
                      ),
                    ),
                    IconButton(
                      tooltip: MaterialLocalizations.of(panel)
                          .closeButtonTooltip,
                      onPressed: () => Navigator.pop(panel),
                      icon: const Icon(Icons.close_rounded, size: 21),
                    ),
                  ],
                ),
              child,
            ],
          ),
        ),
      );
      final surface = glass
          ? ValoraGlassMaterial(
              radius: 26,
              lite: true,
              blur: 18,
              tint: tint,
              child: content,
            )
          : ClipRRect(
              borderRadius: BorderRadius.circular(26),
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
                child: ColoredBox(color: tint, child: content),
              ),
            );
      return Stack(
        children: [
          Positioned(
            left: left,
            top: upward ? null : top,
            bottom: upward ? bottom : null,
            width: width,
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: math.max(0, screen.height - top - bottom),
              ),
              child: Semantics(
                namesRoute: true,
                label: title,
                child: ClipRRect(
                  key: const ValueKey('home.floatingPanel'),
                  clipper: motion == ValoraMotionTier.full
                      ? _HomePanelReveal(
                          anchor.shift(
                            -Offset(
                              left,
                              upward ? screen.height - bottom : top,
                            ),
                          ),
                          progress,
                          upward,
                        )
                      : null,
                  borderRadius: BorderRadius.circular(26),
                  child: surface,
                ),
              ),
            ),
          ),
        ],
      );
    },
  );
}

void showSearchSheet(BuildContext context) {
  _showHomePanel(
    context,
    search: true,
    title: tr('home.searchTitle'),
    child: _SearchSheetContent(store: context.readStore),
  );
}

class _SearchSheetContent extends StatefulWidget {
  final AppStore store;

  const _SearchSheetContent({required this.store});

  @override
  State<_SearchSheetContent> createState() => _SearchSheetContentState();
}

class _SearchSheetContentState extends State<_SearchSheetContent> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.store.query);
  }

  void _commit() => widget.store.setQuery(_controller.text);

  void _commitAndClose() {
    _commit();
    Navigator.of(context).pop();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        TextField(
          controller: _controller,
          autofocus: true,
          decoration: InputDecoration(
            prefixIcon: const Icon(Icons.search_rounded),
            hintText: tr('home.searchHint'),
          ),
          onSubmitted: (_) => _commitAndClose(),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: OutlinedButton(
                onPressed: () {
                  _controller.clear();
                  widget.store.setQuery('');
                },
                child: Text(tr('home.clearSearch')),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: FilledButton(
                onPressed: _commitAndClose,
                child: Text(tr('common.done')),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

void showFilterSheet(BuildContext context) {
  final store = context.readStore;
  _showHomePanel(
    context,
    title: tr('home.filterTitle'),
    child: StatefulBuilder(
      builder: (context, setLocal) {
        return Column(
          children: [
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: store.taggedOnly,
              onChanged: (v) {
                tapHaptic();
                setLocal(() => store.setAdvancedFilters(taggedOnlyValue: v));
              },
              title: Text(
                tr('home.filterTaggedOnly'),
                style: TextStyle(fontWeight: FontWeight.normal),
              ),
              subtitle: Text(tr('home.filterTaggedOnlyDesc')),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: store.targetedOnly,
              onChanged: (v) {
                tapHaptic();
                setLocal(() => store.setAdvancedFilters(targetedOnlyValue: v));
              },
              title: Text(
                tr('home.filterTargetedOnly'),
                style: TextStyle(fontWeight: FontWeight.normal),
              ),
              subtitle: Text(tr('home.filterTargetedOnlyDesc')),
            ),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () {
                      store.resetFilters();
                      Navigator.pop(context);
                    },
                    child: Text(tr('home.resetFilters')),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton(
                    onPressed: () => Navigator.pop(context),
                    child: Text(tr('common.done')),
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

void showSortSheet(BuildContext context) {
  final store = context.store;
  appSheet(
    context,
    title: tr('home.sortAndDisplayStyle'),
    subtitle: tr('home.sortAndDisplayDesc'),
    child: StatefulBuilder(
      builder: (context, setLocal) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SectionLabel(tr('home.sort')),
            Wrap(
              spacing: 8,
              children: SortMode.values
                  .map(
                    (mode) => ChoiceChip(
                      chipAnimationStyle: _ValoraMotion.chipStyle(context),
                      label: Text(mode.localizedLabel),
                      selected: store.sortMode == mode,
                      onSelected: (_) {
                        tapHaptic();
                        setLocal(() => store.setSortMode(mode));
                      },
                    ),
                  )
                  .toList(),
            ),
            const SizedBox(height: 16),
            SectionLabel(tr('home.homeStyle')),
            Wrap(
              spacing: 8,
              children: HomeViewMode.values
                  .map(
                    (mode) => ChoiceChip(
                      chipAnimationStyle: _ValoraMotion.chipStyle(context),
                      label: Text(mode.localizedLabel),
                      selected: store.viewMode == mode,
                      onSelected: (_) {
                        tapHaptic();
                        setLocal(() => store.setViewMode(mode));
                      },
                    ),
                  )
                  .toList(),
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: () => Navigator.pop(context),
              child: Text(tr('common.done')),
            ),
          ],
        );
      },
    ),
  );
}

Future<void> appSheet(
  BuildContext context, {
  required String title,
  required String subtitle,
  required Widget child,
}) async {
  mediumHaptic();
  final motionTag = ValoraMotionSource.maybeOf(context);
  final page = _AppSheetRoutePage(
    title: title,
    subtitle: subtitle,
    motionTag: motionTag,
    child: child,
  );
  await Navigator.of(context).push(
    motionTag == null
        ? softRoute(page, style: ValoraRouteStyle.sheet)
        : valoraSharedRoute(context, page, style: ValoraRouteStyle.sheet),
  );
}

class _AppSheetRoutePage extends StatelessWidget {
  final String title;
  final String subtitle;
  final Widget child;
  final Object? motionTag;
  const _AppSheetRoutePage({
    required this.title,
    required this.subtitle,
    required this.child,
    this.motionTag,
  });

  @override
  Widget build(BuildContext context) {
    final animation = ModalRoute.of(context)?.animation;
    final sheetContents = Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(fontWeight: FontWeight.normal, fontSize: 19),
          ),
          const SizedBox(height: 5),
          Text(
            subtitle,
            style: const TextStyle(color: kMuted, fontSize: 13, height: 1.45),
          ),
          const SizedBox(height: 16),
          child,
        ],
      ),
    );
    final animateContents =
        motionTag != null &&
        animation != null &&
        valoraMotionTier(context) == ValoraMotionTier.full;
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: Stack(
        children: [
          PageFrame(
            padding: EdgeInsets.fromLTRB(
              14,
              70 + MediaQuery.paddingOf(context).top,
              14,
              116 + MediaQuery.viewInsetsOf(context).bottom,
            ),
            children: [
              Stack(
                children: [
                  // Keep the background separate from the content so an asset row
                  // inside the sheet can own its own Hero without nesting Heroes.
                  Positioned.fill(
                    child: ValoraSharedSurface(
                      tag: motionTag ?? const ValoraMotionTag('sheet', ''),
                      enabled: motionTag != null,
                      destination: true,
                      child: valoraUseSceneLiquidGlass(context)
                          ? ValoraGlassMaterial(
                              radius: 30,
                              lite: true,
                              blur: 4,
                              tint: context.isDark
                                  ? kCardDark.withOpacity(.88)
                                  : Colors.white.withOpacity(.88),
                              child: const SizedBox.expand(),
                            )
                          : DecoratedBox(
                              decoration: BoxDecoration(
                                color: context.isDark
                                    ? kCardDark.withOpacity(.88)
                                    : Colors.white.withOpacity(.92),
                                borderRadius: BorderRadius.circular(30),
                                border: Border.all(
                                  color: Colors.white.withOpacity(
                                    context.isDark ? .12 : .72,
                                  ),
                                ),
                                boxShadow: [softShadow(context)],
                              ),
                            ),
                    ),
                  ),
                  if (animateContents)
                    AnimatedBuilder(
                      animation: animation,
                      child: sheetContents,
                      builder: (context, child) {
                        final opacity = _ValoraMotion.detailReveal.transform(
                          animation.value.clamp(0.0, 1.0).toDouble(),
                        );
                        return IgnorePointer(
                          ignoring: opacity < 1,
                          child: ExcludeSemantics(
                            excluding: opacity < 1,
                            child: Opacity(opacity: opacity, child: child),
                          ),
                        );
                      },
                    )
                  else
                    sheetContents,
                ],
              ),
            ],
          ),
          GlobalBackButton(onTap: () => Navigator.pop(context)),
        ],
      ),
    );
  }
}

class SectionLabel extends StatelessWidget {
  final String text;
  const SectionLabel(this.text, {super.key});
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Text(
      text,
      style: const TextStyle(fontWeight: FontWeight.normal, fontSize: 14),
    ),
  );
}
