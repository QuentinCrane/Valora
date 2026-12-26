part of '../main.dart';

enum _SettingsPage {
  appearance(
    'settings.appearanceInteraction',
    Icons.palette_rounded,
    Color(0xFF8998F4),
  ),
  assets('settings.group.assets', Icons.inventory_2_rounded, Color(0xFFBDEB7E)),
  data('settings.dataBackup', Icons.storage_rounded, Color(0xFFC8EBFF)),
  system(
    'settings.group.system',
    Icons.settings_applications_rounded,
    Color(0xFFFFE2D6),
  ),
  format(
    'settings.group.format',
    Icons.format_list_numbered_rounded,
    Color(0xFFBCE9FF),
  ),
  stickers(
    'settings.group.stickers',
    Icons.auto_awesome_rounded,
    Color(0xFFAEE6FF),
  ),
  backup('settings.backupRestore', Icons.backup_rounded, Color(0xFF8FD0F6)),
  cloud('settings.cloudSync', Icons.cloud_sync_rounded, Color(0xFFC8EBFF)),
  export(
    'settings.group.export',
    Icons.file_download_rounded,
    Color(0xFFD8E7FF),
  ),
  reminders(
    'settings.group.reminders',
    Icons.notifications_active_rounded,
    Color(0xFFBDEB7E),
  ),
  devices('settings.group.devices', Icons.widgets_rounded, Color(0xFF98E0FF)),
  diagnostics(
    'settings.group.diagnostics',
    Icons.monitor_heart_rounded,
    Color(0xFFFFE6B8),
  );

  const _SettingsPage(this.titleKey, this.icon, this.iconBg);

  final String titleKey;
  final IconData icon;
  final Color iconBg;
  String get title => tr(titleKey);

  static const roots = [appearance, assets, data, system];

  String? get subtitle => switch (this) {
    appearance => [
      tr('settings.themeMode'),
      tr('settings.language'),
      tr('settings.group.glass'),
    ].join(' · '),
    assets => [
      tr('settings.homeStyle'),
      tr('settings.categoryTags'),
      tr('settings.group.stickers'),
    ].join(' · '),
    data => [
      tr('settings.backupRestore'),
      tr('settings.cloudSync'),
    ].join(' · '),
    system => tr('settings.tab.system.subtitle'),
    _ => null,
  };

  _SettingsPage get root => switch (this) {
    format || stickers => assets,
    backup || cloud || export => data,
    reminders || devices || diagnostics => system,
    _ => this,
  };
}

class _SettingsEntry {
  const _SettingsEntry(
    this.id,
    this.label,
    this.build, {
    this.aliases = const [],
  });

  final String id;
  final String label;
  final WidgetBuilder build;
  final List<String> aliases;
}

class _SettingsGroup {
  const _SettingsGroup(this.rows, {this.title});
  final String? title;
  final List<_SettingsEntry> rows;
}

typedef _RunCloudTask = Future<void> Function(
  Future<CloudSyncResult> Function(),
);

void _pushSettings(
  BuildContext context,
  _SettingsPage page, {
  String? highlight,
}) {
  if (ModalRoute.of(context)?.isCurrent != true) return;
  Navigator.of(context).push(
    _valoraFocusedRoute<void>(
      SettingsHomePage(page: page, highlight: highlight),
      'settings/' + page.name,
    ),
  );
}

class SettingsHomePage extends StatefulWidget {
  final _SettingsPage? page;
  final String? highlight;
  const SettingsHomePage({super.key, this.page, this.highlight});

  bool get asSubPage => page != null;

  @override
  State<SettingsHomePage> createState() => _SettingsHomePageState();
}

class _SettingsHomePageState extends State<SettingsHomePage> {
  final _highlightKey = GlobalKey();
  Timer? _highlightTimer;
  bool _highlightVisible = true;
  bool _cloudBusy = false;

  @override
  void initState() {
    super.initState();
    if (widget.highlight == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final row = _highlightKey.currentContext;
      if (row != null) {
        unawaited(Scrollable.ensureVisible(row, alignment: .25));
        _highlightTimer = Timer(const Duration(milliseconds: 1600), () {
          if (mounted) setState(() => _highlightVisible = false);
        });
      }
    });
  }

  @override
  void dispose() {
    _highlightTimer?.cancel();
    super.dispose();
  }

  Future<void> _runCloud(Future<CloudSyncResult> Function() action) async {
    if (_cloudBusy) return;
    setState(() => _cloudBusy = true);
    try {
      final result = await action();
      if (!mounted) return;
      showNativeSnack(context, result.message);
      if (result.conflict) await showCloudConflictDialog(context);
    } finally {
      if (mounted) setState(() => _cloudBusy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final page = widget.page;
    if (page == null) {
      final localMode = !context.store.settings.cloudSync.enabled;
      return _SettingsScroll(
        key: const PageStorageKey('settings.home'),
        padding: EdgeInsets.fromLTRB(
          10,
          16,
          10,
          valoraPageBottomInset(context),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 12,
              runSpacing: 6,
              children: [
                ValoraPageTitle(tr('settings.title')),
                if (localMode) const _SettingsLocalModeBadge(),
              ],
            ),
            const SizedBox(height: 18),
            TutorialTargetAnchor(
              id: 'settings.search',
              child: Material(
                color: context.isDark
                    ? kCardDark
                    : Colors.white.withValues(alpha: .72),
                shape: StadiumBorder(
                  side: BorderSide(
                    color: Colors.white.withValues(
                      alpha: context.isDark ? .12 : .72,
                    ),
                  ),
                ),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: () {
                    if (ModalRoute.of(context)?.isCurrent != true) return;
                    lightHaptic();
                    Navigator.of(context).push(
                      _valoraFocusedRoute<void>(
                        const _SettingsSearch(),
                        'settings/search',
                      ),
                    );
                  },
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 17,
                      vertical: 15,
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.search_rounded,
                          size: 22,
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            tr('settings.search'),
                            style: Theme.of(context).textTheme.bodyLarge,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 14),
            TutorialTargetAnchor(
              id: 'settings.menu',
              child: Column(
                children: [
                  for (final group in _SettingsPage.roots)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: AppCard(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        child: Material(
                          type: MaterialType.transparency,
                          child: SettingRow(
                            key: ValueKey('settings.' + group.name),
                            label: group.title,
                            icon: group.icon,
                            iconBg: group.iconBg,
                            description: group.subtitle,
                            prominent: true,
                            onTap: () => _pushSettings(context, group),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    final groups = _settingsGroups(
      page,
      context.store,
      cloudBusy: _cloudBusy,
      runCloud: _runCloud,
    );
    return _ValoraSubpage(
      child: _SettingsScroll(
        key: PageStorageKey('settings.page.' + page.name),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _SettingsRouteHeading(page.title, subtitle: page.subtitle),
            page == _SettingsPage.backup
                ? const BackupManager()
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (page == _SettingsPage.data) ...[
                        const _SettingsLocalDataCard(),
                        const SizedBox(height: 14),
                      ],
                      for (final group in groups)
                        SettingsSection(
                          title: group.title ?? '',
                          children: [
                            for (final item in group.rows)
                              Material(
                                key: item.id == widget.highlight
                                    ? _highlightKey
                                    : ValueKey(item.id),
                                color:
                                    _highlightVisible &&
                                        item.id == widget.highlight
                                    ? Theme.of(context)
                                          .colorScheme
                                          .secondaryContainer
                                    : Colors.transparent,
                                borderRadius: BorderRadius.circular(18),
                                child: Builder(builder: item.build),
                              ),
                          ],
                        ),
                    ],
                  ),
          ],
        ),
      ),
    );
  }
}

class _SettingsLocalModeBadge extends StatelessWidget {
  const _SettingsLocalModeBadge();

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
    decoration: BoxDecoration(
      color: kBrand.withValues(alpha: .17),
      borderRadius: BorderRadius.circular(999),
      border: Border.all(color: kBrand.withValues(alpha: .16)),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const SizedBox.square(
          dimension: 7,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: kBrandStrong,
              shape: BoxShape.circle,
            ),
          ),
        ),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            tr('settings.localMode'),
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.normal,
              color: context.isDark
                  ? Colors.white.withValues(alpha: .82)
                  : const Color(0xFF17638F),
            ),
          ),
        ),
      ],
    ),
  );
}

class _ValoraSubpage extends StatelessWidget {
  const _ValoraSubpage({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => GradientScaffold(
    child: Stack(
      fit: StackFit.expand,
      children: [
        const Positioned(
          left: 0,
          top: 0,
          right: 0,
          height: 320,
          child: HomeTopGradientWash(),
        ),
        Padding(
          padding: EdgeInsets.only(top: 70 + MediaQuery.paddingOf(context).top),
          child: SafeArea(top: false, child: child),
        ),
        GlobalBackButton(onTap: () => Navigator.maybePop(context)),
      ],
    ),
  );
}

class _SettingsRouteHeading extends StatelessWidget {
  const _SettingsRouteHeading(this.title, {this.subtitle});

  final String title;
  final String? subtitle;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      ValoraPageTitle(title),
      if (subtitle case final summary?) ...[
        const SizedBox(height: 8),
        Text(
          summary,
          style: const TextStyle(color: kMuted, fontSize: 13, height: 1.45),
        ),
      ],
      const SizedBox(height: 14),
    ],
  );
}

class _SettingsScroll extends StatelessWidget {
  const _SettingsScroll({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.fromLTRB(12, 0, 12, 24),
  });

  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    key: key,
    padding: padding,
    physics: const BouncingScrollPhysics(
      parent: AlwaysScrollableScrollPhysics(),
    ),
    keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
    child: ValoraAdaptiveContent(child: child),
  );
}

class _SettingsSearch extends StatefulWidget {
  const _SettingsSearch();

  @override
  State<_SettingsSearch> createState() => _SettingsSearchState();
}

class _SettingsSearchState extends State<_SettingsSearch> {
  final _query = TextEditingController();

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final store = context.store;
    final tokens = _query.text
        .toLowerCase()
        .trim()
        .split(RegExp(r'\s+'))
        .where((word) => word.isNotEmpty)
        .toList();
    final results = <(_SettingsPage, _SettingsEntry?, String, String)>[];
    bool matches(String haystack) =>
        tokens.every((token) => haystack.toLowerCase().contains(token));
    if (tokens.isNotEmpty) {
      for (final page in _SettingsPage.values) {
        if (_SettingsPage.roots.contains(page) && matches(page.title)) {
          results.add((page, null, page.title, ''));
        }
        final pagePath = page.root == page
            ? page.title
            : [page.root.title, page.title].join(' › ');
        for (final group in _settingsGroups(page, store)) {
          final path = [
            pagePath,
            if (group.title case final title?) title,
          ].join(' › ');
          for (final row in group.rows) {
            if (matches([row.label, path, ...row.aliases].join(' '))) {
              results.add((page, row, row.label, path));
            }
          }
        }
      }
    }
    return _ValoraSubpage(
      child: _SettingsScroll(
        key: const PageStorageKey('settings.search.results'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _SettingsRouteHeading(tr('settings.search')),
            TextField(
              controller: _query,
              autofocus: true,
              textInputAction: TextInputAction.search,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                labelText: tr('settings.searchHint'),
                prefixIcon: const Icon(Icons.search_rounded),
                suffixIcon: _query.text.isEmpty
                    ? null
                    : IconButton(
                        tooltip: tr('common.clear'),
                        onPressed: () => setState(_query.clear),
                        icon: const Icon(Icons.clear_rounded),
                      ),
              ),
            ),
            const SizedBox(height: 12),
            if (tokens.isNotEmpty && results.isEmpty)
              Padding(
                padding: const EdgeInsets.all(24),
                child: Text(tr('settings.searchEmpty')),
              ),
            SettingsSection(
              children: [
                for (final (page, row, label, path) in results)
                  SettingRow(
                    key: ValueKey('search.' + (row?.id ?? page.name)),
                    label: label,
                    description: path.isEmpty ? null : path,
                    icon: page.icon,
                    iconBg: page.iconBg,
                    onTap: () {
                      FocusScope.of(context).unfocus();
                      _pushSettings(context, page, highlight: row?.id);
                    },
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

_SettingsEntry _settingPage(
  _SettingsPage page, {
  String? value,
  String? description,
  List<String> aliases = const [],
}) => _SettingsEntry(
  'open.' + page.name,
  page.title,
  (context) => SettingRow(
    label: page.title,
    icon: page.icon,
    iconBg: page.iconBg,
    description: description,
    value: value,
    onTap: () => _pushSettings(context, page),
  ),
  aliases: aliases,
);

_SettingsEntry _settingAction(
  String id,
  String key,
  IconData icon,
  FutureOr<void> Function(BuildContext)? action, {
  bool navigation = false,
  bool danger = false,
  Color iconBg = kBrand,
  String? value,
  List<String> aliases = const [],
}) => _SettingsEntry(
  id,
  tr(key),
  (context) => SettingRow(
    label: tr(key),
    icon: icon,
    iconBg: iconBg,
    value: value,
    showChevron: navigation,
    danger: danger,
    onTap: action == null ? null : () => action(context),
  ),
  aliases: aliases,
);

_SettingsEntry _settingSwitch(
  String id,
  String key,
  IconData icon,
  bool value,
  ValueChanged<bool> change, {
  Color iconBg = kBrand,
  String? hint,
  bool enabled = true,
}) => _SettingsEntry(
  id,
  tr(key),
  (context) => SettingSwitchRow(
    icon: icon,
    iconBg: iconBg,
    label: tr(key),
    description: hint,
    value: value,
    onChanged: enabled ? change : null,
  ),
);

_SettingsEntry _settingChoice<T>(
  String id,
  String key,
  IconData icon,
  T current,
  List<T> values,
  String Function(T) label,
  ValueChanged<T> change, {
  Color iconBg = kBrand,
  String? description,
  List<String> aliases = const [],
}) => _SettingsEntry(
  id,
  tr(key),
  (_) => Builder(
    builder: (anchor) => SettingRow(
      label: tr(key),
      icon: icon,
      iconBg: iconBg,
      description: description,
      value: label(current),
      valueStyle: SettingRowValueStyle.choice,
      onTap: () async {
        if (ModalRoute.of(anchor)?.isCurrent != true) return;
        final result = await _showValoraChoice<T>(
          anchor,
          title: tr(key),
          current: current,
          values: values,
          label: label,
          preferMenu: true,
        );
        if (anchor.mounted && result != null && result != current) {
          change(result);
        }
      },
    ),
  ),
  aliases: aliases,
);

Future<T?> _showValoraChoice<T>(
  BuildContext context, {
  required String title,
  required T current,
  required List<T> values,
  required String Function(T) label,
  String Function(T)? description,
  bool preferMenu = false,
}) async {
  final labels = values.map(label).toList(growable: false);
  if (preferMenu && description == null) {
    final menuPosition = _valoraChoiceMenuPosition(context, labels);
    if (menuPosition != null) {
      final dark = context.isDark;
      final choice = await showMenu<T>(
        context: context,
        positionBuilder: menuPosition,
        semanticLabel: title,
        constraints: const BoxConstraints.tightFor(
          width: _valoraChoiceMenuWidth,
        ),
        menuPadding: const EdgeInsets.symmetric(
          vertical: _valoraChoiceMenuPadding,
        ),
        color: dark ? kCardDark : kCard,
        surfaceTintColor: Colors.transparent,
        elevation: 4,
        shadowColor: kBrandInk.withValues(alpha: .25),
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        popUpAnimationStyle: _valoraAnimationStyle(
          context,
          enter: _ValoraMotion.control,
          exit: _ValoraMotion.press,
          reduced: _ValoraMotion.reducedMenu,
        ),
        items: [
          for (var index = 0; index < values.length; index++) ...[
            PopupMenuItem<T>(
              value: values[index],
              height: kValoraMinimumTouchTarget,
              padding: EdgeInsets.zero,
              child: Semantics(
                selected: values[index] == current,
                child: Container(
                  margin: const EdgeInsets.symmetric(horizontal: 5),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 7,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: values[index] == current
                        ? kBrand.withValues(alpha: .2)
                        : null,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: _valoraChoiceLabel(
                    context,
                    labels[index],
                    selected: values[index] == current,
                  ),
                ),
              ),
            ),
          ],
        ],
      );
      if (choice != null) lightHaptic();
      return choice;
    }
  }
  return _showValoraBottomSheet<T>(
    context,
    title: title,
    builder: (sheet) => RadioGroup<T>(
      groupValue: current,
      onChanged: (choice) {
        lightHaptic();
        Navigator.pop(sheet, choice ?? current);
      },
      child: Column(
        children: [
          for (var index = 0; index < values.length; index++) ...[
            if (index > 0) const Divider(height: 1, indent: 12, endIndent: 12),
            _ValoraChoiceOption<T>(
              value: values[index],
              label: labels[index],
              description: description?.call(values[index]),
            ),
          ],
        ],
      ),
    ),
  );
}

const double _valoraChoiceMenuWidth = 188;
const double _valoraChoiceMenuPadding = 4;
const double _valoraChoiceLabelSize = 15;
const double _valoraChoiceCheckSize = 22;
const double _valoraChoiceItemGap = 12;
const _valoraChoiceItemPadding = EdgeInsets.symmetric(
  horizontal: 12,
  vertical: 8,
);

PopupMenuPositionBuilder? _valoraChoiceMenuPosition(
  BuildContext anchor,
  List<String> labels,
) {
  final media = MediaQuery.of(anchor);
  final direction = Directionality.of(anchor);
  final navigator = Navigator.of(anchor);
  final overlay = navigator.overlay?.context.findRenderObject();
  if (overlay is! RenderBox || !overlay.hasSize || labels.isEmpty) return null;

  const edge = 8.0;
  const gap = 4.0;
  final padding = media.padding;
  if (overlay.size.width - padding.horizontal <
          _valoraChoiceMenuWidth + 2 * edge ||
      media.textScaler.scale(_valoraChoiceLabelSize) > 21) {
    return null;
  }

  final painter = TextPainter(
    textDirection: direction,
    textScaler: media.textScaler,
  );
  final labelStyle = Theme.of(anchor).textTheme.bodyMedium
      ?.copyWith(fontSize: _valoraChoiceLabelSize, fontWeight: FontWeight.w600);
  final maxLabelWidth =
      _valoraChoiceMenuWidth -
      _valoraChoiceItemPadding.horizontal -
      _valoraChoiceItemGap -
      _valoraChoiceCheckSize;
  var height = 2 * _valoraChoiceMenuPadding + labels.length - 1;
  for (final label in labels) {
    painter.text = TextSpan(text: label, style: labelStyle);
    painter.layout(maxWidth: maxLabelWidth);
    height += math.max(
      kValoraMinimumTouchTarget,
      painter.height + _valoraChoiceItemPadding.vertical,
    );
  }
  painter.dispose();

  Rect? position(MediaQueryData media, Size overlaySize) {
    if (!anchor.mounted || !overlay.attached) return null;
    final box = anchor.findRenderObject();
    if (box is! RenderBox || !box.attached || !box.hasSize) return null;
    final bounds = MatrixUtils.transformRect(
      box.getTransformTo(overlay),
      Offset.zero & box.size,
    );
    final top = edge + media.padding.top;
    final bottom =
        overlaySize.height -
        edge -
        math.max(media.padding.bottom, media.viewInsets.bottom);
    if (bounds.bottom <= top || bounds.top >= bottom) return null;
    final below = bounds.bottom + gap;
    final above = bounds.top - gap - height;
    final y = below + height <= bottom ? below : (above >= top ? above : null);
    if (y == null) return null;
    final x = direction == TextDirection.ltr
        ? bounds.right - 8
        : bounds.left + 8;
    return Rect.fromLTWH(x, y, 0, 0);
  }

  final initial = position(media, overlay.size);
  if (initial == null) return null;
  var last = initial;
  return (context, constraints) {
    final size = constraints.biggest;
    last = position(MediaQuery.of(context), size) ?? last;
    return RelativeRect.fromRect(last, Offset.zero & size);
  };
}

Future<T?> _showValoraBottomSheet<T>(
  BuildContext context, {
  required String title,
  required WidgetBuilder builder,
}) {
  final colors = Theme.of(context).colorScheme;
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    constraints: const BoxConstraints(maxWidth: 560),
    backgroundColor: context.isDark ? kCardDark : kCard,
    barrierColor: Colors.black.withValues(alpha: .46),
    shape: RoundedRectangleBorder(
      borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
      side: BorderSide(color: colors.outlineVariant.withValues(alpha: .65)),
    ),
    sheetAnimationStyle: _valoraSheetAnimationStyle(context),
    builder: (sheet) => Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(sheet).bottom),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                child: Semantics(
                  header: true,
                  child: Text(
                    title,
                    style: Theme.of(sheet).textTheme.titleLarge
                        ?.copyWith(fontWeight: FontWeight.w600),
                  ),
                ),
              ),
              builder(sheet),
            ],
          ),
        ),
      ),
    ),
  );
}

Widget _valoraChoiceLabel(
  BuildContext context,
  String label, {
  required bool selected,
  String? description,
}) {
  final accent = _settingsControlAccent(context);
  final theme = Theme.of(context);
  return Row(
    spacing: _valoraChoiceItemGap,
    children: [
      Expanded(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: theme.textTheme.bodyMedium?.copyWith(
                fontSize: _valoraChoiceLabelSize,
                fontWeight: selected ? FontWeight.w600 : FontWeight.normal,
                color: selected ? accent : theme.colorScheme.onSurface,
              ),
            ),
            if (description != null) ...[
              const SizedBox(height: 4),
              Text(
                description,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ],
        ),
      ),
      SizedBox.square(
        dimension: _valoraChoiceCheckSize,
        child: selected
            ? Icon(Icons.check_rounded, color: accent, size: 19)
            : null,
      ),
    ],
  );
}

class _ValoraChoiceOption<T> extends StatefulWidget {
  const _ValoraChoiceOption({
    required this.value,
    required this.label,
    this.description,
  });

  final T value;
  final String label;
  final String? description;

  @override
  State<_ValoraChoiceOption<T>> createState() => _ValoraChoiceOptionState<T>();
}

class _ValoraChoiceOptionState<T> extends State<_ValoraChoiceOption<T>> {
  final _focus = FocusNode();

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RawRadio<T>(
    value: widget.value,
    mouseCursor: const WidgetStatePropertyAll(SystemMouseCursors.click),
    toggleable: true,
    focusNode: _focus,
    autofocus: false,
    enabled: true,
    groupRegistry: RadioGroup.maybeOf<T>(context),
    builder: (context, radio) => Container(
      constraints: const BoxConstraints(minHeight: kValoraMinimumTouchTarget),
      padding: _valoraChoiceItemPadding,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        color: radio.value == true ? kBrand.withValues(alpha: .18) : null,
        border: Border.all(
          color: _focus.hasFocus
              ? _settingsControlAccent(context)
              : Colors.transparent,
        ),
      ),
      child: _valoraChoiceLabel(
        context,
        widget.label,
        selected: radio.value == true,
        description: widget.description,
      ),
    ),
  );
}

String _homeMetaSizeLabel(double value) {
  if (value < .90) return tr('settings.size.compact');
  if (value < .98) return tr('settings.size.small');
  if (value > 1.04) return tr('settings.size.large');
  return tr('settings.size.standard');
}

List<_SettingsGroup> _settingsGroups(
  _SettingsPage page,
  AppStore store, {
  bool cloudBusy = false,
  _RunCloudTask? runCloud,
}) {
  final s = store.settings;
  final cloud = s.cloudSync;
  switch (page) {
    case _SettingsPage.appearance:
      return [
        _SettingsGroup([
          _settingChoice(
            'theme',
            'settings.themeMode',
            Icons.palette_rounded,
            s.theme,
            ThemeSetting.values,
            themeSettingLabel,
            (v) => store.updateSettings(store.settings.copyWith(theme: v)),
            iconBg: _SettingsPage.appearance.iconBg,
          ),
          _settingChoice(
            'language',
            'settings.language',
            Icons.language_rounded,
            s.language,
            AppLanguageSetting.values,
            (v) => v.label,
            (v) => store.updateSettings(store.settings.copyWith(language: v)),
            iconBg: const Color(0xFFD8E7FF),
          ),
          _settingChoice(
            'motion',
            'settings.motionMode',
            Icons.animation_rounded,
            s.motionMode,
            MotionMode.values,
            (v) => v.localizedLabel,
            (v) => store.updateSettings(store.settings.copyWith(motionMode: v)),
            iconBg: const Color(0xFFD8E7FF),
            description: s.motionMode.localizedDescription,
            aliases: [tr('settings.search.motionAliases')],
          ),
        ]),
        _SettingsGroup([
          _settingChoice(
            'glassMode',
            'settings.glassEffect',
            Icons.blur_on_rounded,
            s.glassEffectMode,
            GlassEffectMode.values,
            (v) => v.localizedLabel,
            (v) => store.updateSettings(
              store.settings.copyWith(glassEffectMode: v),
            ),
            iconBg: const Color(0xFFE8F7FE),
            description: s.glassEffectMode.localizedDescription,
            aliases: [tr('settings.group.glass')],
          ),
          if (s.glassEffectMode == GlassEffectMode.liquid)
            _settingSwitch(
              'touchLight',
              'settings.touchLight',
              Icons.light_mode_outlined,
              s.touchLightEnabled,
              (v) => store.updateSettings(
                store.settings.copyWith(touchLightEnabled: v),
              ),
              iconBg: const Color(0xFFCFEAFF),
              hint: tr('settings.touchLight.desc'),
            ),
          if (s.glassEffectMode == GlassEffectMode.liquid)
            _SettingsEntry(
              'glassSoftness',
              tr('settings.glassSoftness'),
              (_) => SettingSliderRow(
                icon: Icons.water_drop_outlined,
                iconBg: const Color(0xFFCFEAFF),
                label: tr('settings.glassSoftness'),
                description: tr('settings.glassSoftness.desc'),
                value: s.liquidGlassSoftness,
                onChangeEnd: (v) => store.updateSettings(
                  store.settings.copyWith(liquidGlassSoftness: v),
                ),
              ),
              aliases: [tr('settings.group.glass')],
            ),
        ]),
        _SettingsGroup([
          _settingSwitch(
            'haptics',
            'settings.haptics',
            Icons.vibration_rounded,
            s.hapticsEnabled,
            (v) => store.updateSettings(
              store.settings.copyWith(hapticsEnabled: v),
            ),
            iconBg: const Color(0xFFE6D7FF),
          ),
          _settingSwitch(
            'nativeHaptics',
            'settings.nativeHaptics',
            Icons.phone_android_rounded,
            s.nativeHapticsEnabled,
            (v) => store.updateSettings(
              store.settings.copyWith(nativeHapticsEnabled: v),
            ),
            iconBg: const Color(0xFFD8F5FF),
            enabled: s.hapticsEnabled,
            hint: s.hapticsEnabled ? null : tr('settings.hapticsRequired'),
          ),
          _settingSwitch(
            'compactSnackbars',
            'settings.compactSnackbars',
            Icons.notifications_none_rounded,
            s.compactSnackbars,
            (v) => store.updateSettings(
              store.settings.copyWith(compactSnackbars: v),
            ),
            iconBg: const Color(0xFFFFE6B8),
          ),
        ], title: tr('settings.group.feedback')),
      ];
    case _SettingsPage.assets:
      return [
        _SettingsGroup([
          _settingChoice(
            'homeLayout',
            'settings.homeStyle',
            Icons.view_carousel_rounded,
            s.defaultHomeViewMode,
            HomeViewMode.values,
            (v) => v.localizedLabel,
            store.setViewMode,
            iconBg: const Color(0xFFC8EBFF),
          ),
          _settingChoice(
            'homeFont',
            'settings.homeMetaScale',
            Icons.text_fields_rounded,
            s.homeMetaFontScale,
            const [.84, .92, 1.0, 1.08],
            _homeMetaSizeLabel,
            (v) => store.updateSettings(
              store.settings.copyWith(homeMetaFontScale: v),
            ),
            iconBg: const Color(0xFFE8F7FE),
          ),
          _settingAction(
            'categories',
            'settings.categoryManage',
            Icons.category_rounded,
            showCategoryManager,
            navigation: true,
            iconBg: const Color(0xFFC8EBFF),
            value: tlf('{count} 类', {
              'count': store.categories.length.toString(),
            }),
          ),
          _settingAction(
            'tags',
            'settings.tagsManage',
            Icons.sell_outlined,
            showTagManager,
            navigation: true,
            iconBg: const Color(0xFF9FD8F8),
            value: tlf('{count} 个', {'count': store.tags.length.toString()}),
          ),
          _settingPage(_SettingsPage.format),
          _settingPage(_SettingsPage.stickers),
        ]),
      ];
    case _SettingsPage.data:
      return [
        _SettingsGroup([
          _settingPage(
            _SettingsPage.backup,
            description: tr('settings.backupRestore.desc'),
            value: tlf('{count} 份', {
              'count': store.snapshots.length.toString(),
            }),
            aliases: ['ZIP', 'JSON', tr('settings.search.backupAliases')],
          ),
          _settingPage(
            _SettingsPage.cloud,
            value: cloud.providerLabel,
            aliases: ['WebDAV', 'Nextcloud', '坚果云'],
          ),
          _settingPage(_SettingsPage.export, aliases: ['CSV', 'Markdown']),
          _settingAction(
            'clipboard',
            'clipboard.title',
            Icons.content_paste_rounded,
            showClipboardImportSheet,
            navigation: true,
          ),
        ]),
        _SettingsGroup([
          _settingAction(
            'reset',
            'settings.clearLocalData',
            Icons.restore_rounded,
            confirmReset,
            danger: true,
            iconBg: const Color(0xFFFF9F89),
          ),
        ], title: tr('settings.danger')),
      ];
    case _SettingsPage.system:
      return [
        _SettingsGroup([
          _settingPage(_SettingsPage.reminders),
          _settingAction(
            'appPermissions',
            'system.openAppSettings',
            Icons.security_outlined,
            (context) => _settingsNativeAction(
              context,
              NativeBridge.openAppSettingsResult,
            ),
            aliases: [tr('settings.search.permissionAliases')],
          ),
          _settingPage(_SettingsPage.devices),
          _settingPage(_SettingsPage.diagnostics),
          _settingAction(
            'tutorial',
            'settings.onboarding',
            Icons.help_outline,
            (context) {
              Navigator.of(context).popUntil((route) => route.isFirst);
              return showOnboardingTutorial(context, markSeen: false);
            },
            iconBg: const Color(0xFFBDEB7E),
          ),
        ]),
      ];
    case _SettingsPage.format:
      return [
        _SettingsGroup([
          _settingSwitch(
            'includeRetired',
            'settings.includeRetired',
            Icons.pie_chart_rounded,
            s.includeRetiredInTotal,
            (v) => store.updateSettings(
              store.settings.copyWith(includeRetiredInTotal: v),
            ),
            iconBg: const Color(0xFF7DB5FF),
            hint: tr('settings.includeRetired.desc'),
          ),
        ]),
        _SettingsGroup([
          _settingAction(
            'currency',
            'settings.currencySymbol',
            Icons.wallet_rounded,
            _editSettingsCurrency,
            navigation: true,
            iconBg: const Color(0xFFFFDC65),
            value: s.currencyUnit,
          ),
          _settingChoice(
            'decimalPlaces',
            'settings.decimalPlaces',
            Icons.numbers_rounded,
            s.decimalPlaces,
            const [0, 1, 2, 3],
            (value) => tlf('{count} 位', {'count': '$value'}),
            (value) => store.updateSettings(
              store.settings.copyWith(decimalPlaces: value),
            ),
            iconBg: const Color(0xFF98E0FF),
          ),
          _settingSwitch(
            'thousands',
            'settings.thousands',
            Icons.format_list_numbered_rounded,
            s.useThousandsSeparator,
            (v) => store.updateSettings(
              store.settings.copyWith(useThousandsSeparator: v),
            ),
            iconBg: _SettingsPage.format.iconBg,
          ),
          _settingChoice(
            'duration',
            'settings.durationDisplay',
            Icons.timelapse_rounded,
            s.durationMode,
            DurationMode.values,
            durationModeLabel,
            (v) =>
                store.updateSettings(store.settings.copyWith(durationMode: v)),
          ),
        ], title: tr('settings.displayFormat')),
        _SettingsGroup([
          _SettingsEntry(
            'formatPreview',
            tr('settings.formatPreview'),
            (_) => const _SettingsFormatPreview(),
          ),
        ]),
      ];
    case _SettingsPage.stickers:
      return [
        _SettingsGroup([
          _settingChoice(
            'stickerMode',
            'settings.stickerMode',
            Icons.auto_fix_high_rounded,
            s.stickerEngineMode,
            StickerEngineMode.values,
            (v) => v.localizedLabel,
            (v) {
              final next = store.settings.copyWith(stickerEngineMode: v);
              store.updateSettings(next);
              unawaited(
                NativeBridge.setStickerEngineConfig(
                  mode: v.name,
                  keepCandidates: next.keepStickerCandidates,
                ),
              );
            },
            iconBg: _SettingsPage.stickers.iconBg,
            aliases: ['AI', 'ML Kit'],
          ),
          _settingSwitch(
            'keepCandidates',
            'settings.keepCandidates',
            Icons.collections_outlined,
            s.keepStickerCandidates,
            (v) {
              final next = store.settings.copyWith(keepStickerCandidates: v);
              store.updateSettings(next);
              unawaited(
                NativeBridge.setStickerEngineConfig(
                  mode: next.stickerEngineMode.name,
                  keepCandidates: v,
                ),
              );
            },
            iconBg: const Color(0xFFBDEB7E),
          ),
          _SettingsEntry(
            'subjectStatus',
            tr('settings.subjectStatus'),
            (_) => const SubjectSegmentationStatusRow(),
          ),
        ]),
      ];
    case _SettingsPage.backup:
      return const [];
    case _SettingsPage.cloud:
      return [
        _SettingsGroup([
          _settingAction(
            'cloudProvider',
            'settings.cloudProvider',
            Icons.cloud_outlined,
            showCloudSyncEditor,
            navigation: true,
            value: cloud.providerLabel,
          ),
          if (cloud.enabled) ...[
            _settingSwitch(
              'cloudAutoUpload',
              'settings.cloudAutoUpload',
              Icons.upload_outlined,
              cloud.autoUploadOnSave,
              store.setCloudAutoUpload,
              enabled: !store.cloudCredentialsUnavailable,
              hint: store.cloudCredentialsUnavailable
                  ? tr('store.credentialsReadFailed')
                  : null,
            ),
            if (cloud.autoUploadOnSave)
              _SettingsEntry(
                'cloudAutoStatus',
                tr('settings.cloudAutoStatus'),
                (_) => CloudBackupStatusRow(
                  cloud: cloud,
                  onReview: cloudBusy || runCloud == null
                      ? null
                      : () => unawaited(runCloud(store.uploadCloudBackup)),
                ),
              ),
            _settingSwitch(
              'cloudOnLaunch',
              'settings.cloudOnLaunch',
              Icons.download_done_rounded,
              cloud.syncOnLaunch,
              store.setCloudSyncOnLaunch,
              enabled: !store.cloudCredentialsUnavailable,
              hint: store.cloudCredentialsUnavailable
                  ? tr('store.credentialsReadFailed')
                  : null,
            ),
          ],
        ]),
        if (cloud.enabled)
          _SettingsGroup([
            _settingAction(
              'cloudTest',
              'settings.cloudTest',
              Icons.wifi_tethering_rounded,
              cloudBusy
                  ? null
                  : (_) async {
                      await runCloud?.call(store.testCloudConnection);
                    },
            ),
            _settingAction(
              'cloudUpload',
              'settings.cloudUpload',
              Icons.cloud_upload_outlined,
              cloudBusy
                  ? null
                  : (_) async {
                      await runCloud?.call(store.uploadCloudBackup);
                    },
            ),
            _settingAction(
              'cloudRestore',
              'settings.cloudRestore',
              Icons.cloud_download_outlined,
              cloudBusy
                  ? null
                  : (context) async {
                      final confirmed = await showConfirmDialog(
                        context,
                        title: tr('settings.cloudRestore'),
                        message: tr('settings.cloudRestoreWarning'),
                      );
                      if (confirmed == true && context.mounted)
                        await runCloud?.call(store.downloadCloudBackup);
                    },
            ),
            if (store.cloudConflict != null)
              _settingAction(
                'cloudConflict',
                'settings.cloudConflict',
                Icons.warning_amber_rounded,
                showCloudConflictDialog,
              ),
          ]),
      ];
    case _SettingsPage.export:
      return [
        _SettingsGroup([
          _settingAction(
            'reportCsv',
            'native.exportCsv',
            Icons.table_chart_outlined,
            (context) => _settingsNativeAction(
              context,
              () => NativeBridge.exportTextFileResult(
                fileName: 'valora_assets_' + dateStamp() + '.csv',
                text: buildAssetsCsv(store),
                mimeType: 'text/csv',
              ),
              success: tr('common.csvExported'),
            ),
          ),
          _settingAction(
            'reportMarkdown',
            'native.exportMd',
            Icons.description_outlined,
            showReportExportSheet,
            navigation: true,
          ),
        ]),
      ];
    case _SettingsPage.reminders:
      return [
        _SettingsGroup([
          _settingSwitch(
            'remindersEnabled',
            'settings.remindersEnabled',
            Icons.notifications_outlined,
            s.reminderEnabled,
            (v) => store.updateSettings(
              store.settings.copyWith(reminderEnabled: v),
            ),
            iconBg: _SettingsPage.reminders.iconBg,
          ),
          _SettingsEntry(
            'reminderStatus',
            tr('settings.reminderStatus'),
            (_) => ReminderStatusRow(
              refreshKey: [
                s.reminderEnabled,
                store.persistenceRevision,
              ].join(':'),
            ),
          ),
          _settingAction(
            'notificationPermission',
            'auto.requestPerm',
            Icons.verified_outlined,
            (context) => _settingsNativeAction(
              context,
              NativeBridge.requestNotificationPermissionResult,
            ),
          ),
          _settingAction(
            'notificationSettings',
            'auto.openNotifSettings',
            Icons.settings_outlined,
            (context) => _settingsNativeAction(
              context,
              NativeBridge.openNotificationSettingsResult,
            ),
          ),
        ]),
      ];
    case _SettingsPage.devices:
      return [
        _SettingsGroup([
          _settingAction(
            'refreshWidgets',
            'native.widgetRefresh',
            Icons.widgets_outlined,
            (context) => _settingsNativeAction(context, () {
              final averageDailyCost = store.getAverageDailyCost();
              return NativeBridge.updateHomeWidgetResult(
                assetCount: store.assets.length,
                wishCount: store.wishes.where((item) => !item.archived).length,
                totalAssetValue: store.getTotalAssetValue(),
                averageDailyCost: averageDailyCost,
                currency: s.currencyUnit,
                servingCount: store.statusCount(AssetStatus.serving),
                retiredCount: store.statusCount(AssetStatus.retired),
                soldCount: store.statusCount(AssetStatus.sold),
                dueSoonCount: store.dueSoonAssetCount(),
                leakCount: store.walletLeakCount(
                  limit: 99,
                  averageDailyCost: averageDailyCost,
                ),
                snapshotCount: store.snapshots.length,
                targets: kAllWidgetRefreshTargets,
              );
            }, success: tr('native.widgetRefreshed')),
          ),
          _settingAction(
            'shortcuts',
            'auto.createShortcut',
            Icons.add_to_home_screen_rounded,
            (context) => _settingsNativeAction(
              context,
              NativeBridge.createShortcutsResult,
              success: tr('auto.shortcutCreated'),
              failure: tr('auto.shortcutFailed'),
            ),
          ),
        ]),
      ];
    case _SettingsPage.diagnostics:
      return [
        _SettingsGroup([
          _settingAction(
            'hapticTest',
            'native.hapticTest',
            Icons.touch_app_outlined,
            (context) {
              successHaptic();
              showNativeSnack(context, tr('native.hapticTriggered'));
            },
          ),
          _settingAction(
            'reminderTest',
            'auto.testReminder',
            Icons.alarm_rounded,
            (context) => _settingsNativeAction(
              context,
              () => NativeBridge.scheduleNotificationResult(
                title: tr('auto.notifTitle'),
                text: tr('auto.notifBody'),
                delayMillis: 60000,
              ),
              success: tr('auto.testScheduled'),
              failure: tr('auto.testFailed'),
            ),
          ),
          _settingAction(
            'sharedIntent',
            'system.readIntent',
            Icons.call_received_rounded,
            (context) async {
              final result = await NativeBridge.getInitialIntentInfoResult();
              if (!context.mounted || showNativeBridgeFailure(context, result))
                return;
              final info = result.value;
              showNativeSnack(
                context,
                info == null || info.isEmpty ? tr('system.noShareData') : info,
              );
            },
          ),
        ]),
      ];
  }
}

Future<void> _settingsNativeAction<T>(
  BuildContext context,
  Future<NativeBridgeResult<T>> Function() operation, {
  String? success,
  String? failure,
}) async {
  final result = await operation();
  if (!context.mounted || showNativeBridgeFailure(context, result)) return;
  if (result.isCancelled) return;
  final message = result.value == false ? failure : success;
  if (message != null) showNativeSnack(context, message);
}

Future<void> _openSettingsContent(
  BuildContext context,
  String name,
  String title,
  Widget child,
) async {
  final route = _valoraFocusedRoute<void>(
    _ValoraSubpage(
      child: _SettingsScroll(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [_SettingsRouteHeading(title), child],
        ),
      ),
    ),
    'settings/' + name,
  );
  await Navigator.of(context).push(route);
  await route.completed;
}

Future<void> showCloudConflictDialog(BuildContext context) async {
  final store = context.store;
  final conflict = store.cloudConflict;
  if (conflict == null) return;
  final local = conflict.localSummary;
  final remote = conflict.remoteResult.remoteSummary;
  final action = await showDialog<String>(
    context: context,
    animationStyle: _valoraDialogAnimationStyle(context),
    builder: (dialogContext) => AlertDialog(
      title: Text(tl('云端版本冲突')),
      content: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(tl('为避免静默覆盖，上传已停止。请明确选择保留本机或从云端恢复。')),
            const SizedBox(height: 14),
            Text(
              '${tl('本机摘要')}：${local.assets} ${tl('项资产')} · ${local.wishes} ${tl('个心愿')}',
            ),
            if (remote != null)
              Text(
                '${tl('云端摘要')}：${remote.assets} ${tl('项资产')} · ${remote.wishes} ${tl('个心愿')}',
              ),
            if (conflict.remoteResult.etag != null)
              Text('${tl('云端 ETag')}：${conflict.remoteResult.etag}'),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext, 'keep'),
          child: Text(tl('保留本机')),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(dialogContext, 'download'),
          child: Text(tl('确认从云端恢复')),
        ),
      ],
    ),
  );
  if (!context.mounted) return;
  if (action == 'keep') {
    store.clearCloudConflict();
  } else if (action == 'download') {
    final result = await store.downloadCloudBackup();
    if (context.mounted) showNativeSnack(context, result.message);
  }
}

Future<bool?> showConfirmDialog(
  BuildContext context, {
  required String title,
  required String message,
}) {
  return showDialog<bool>(
    context: context,
    animationStyle: _valoraDialogAnimationStyle(context),
    builder: (context) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: Text(tr('common.cancel')),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, true),
          child: Text(tl('继续')),
        ),
      ],
    ),
  );
}

Future<void> showCloudSyncEditor(BuildContext context) async {
  final store = context.store;
  final current = store.settings.cloudSync;
  var provider = current.provider;
  final urlCtl = TextEditingController(
    text: current.serverUrl.isEmpty
        ? defaultCloudServerUrl(provider)
        : current.serverUrl,
  );
  final userCtl = TextEditingController();
  final passCtl = TextEditingController();
  final pathCtl = TextEditingController(text: current.remotePath);
  try {
    await _openSettingsContent(
      context,
      'cloud-provider',
      tr('settings.cloudProvider'),
      StatefulBuilder(
        builder: (context, setLocal) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              RoundedSelectField<CloudSyncProvider>(
                label: tl('同步方案'),
                value: provider,
                options: CloudSyncProvider.values
                    .map(
                      (e) => SelectOption(
                        value: e,
                        label: cloudSyncProviderLabel(e),
                      ),
                    )
                    .toList(),
                onChanged: (v) {
                  provider = v;
                  final preset = defaultCloudServerUrl(v);
                  if (preset.isNotEmpty &&
                      (urlCtl.text.trim().isEmpty ||
                          urlCtl.text.contains('example.com') ||
                          urlCtl.text.contains('your-nextcloud')))
                    urlCtl.text = preset;
                  setLocal(() {});
                },
              ),
              const SizedBox(height: 10),
              TextField(
                controller: urlCtl,
                keyboardType: TextInputType.url,
                decoration: InputDecoration(
                  labelText: tl('服务器地址'),
                  hintText: 'https://dav.example.com/dav/',
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: userCtl,
                decoration: InputDecoration(
                  labelText: tl('账号 / 用户名'),
                  hintText: current.hasCredentials ? tl('留空以保留已保存凭据') : null,
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: passCtl,
                obscureText: true,
                decoration: InputDecoration(
                  labelText: tl('密码 / 应用专用密码'),
                  hintText: current.hasCredentials ? tl('不会回显；重新输入以替换') : null,
                ),
              ),
              if (store.cloudCredentialsUnavailable) ...[
                const SizedBox(height: 8),
                Text(
                  store.cloudCredentialsUnavailableMessage,
                  style: TextStyle(
                    fontSize: 12,
                    height: 1.38,
                    color: kMuted.withValues(alpha: .95),
                  ),
                ),
              ] else if (current.hasCredentials) ...[
                const SizedBox(height: 8),
                Text(
                  tl('凭据已安全保存，不会回显密码；两项留空即可保留'),
                  style: TextStyle(
                    fontSize: 12,
                    height: 1.38,
                    color: kMuted.withOpacity(.95),
                  ),
                ),
              ],
              const SizedBox(height: 10),
              TextField(
                controller: pathCtl,
                decoration: InputDecoration(
                  labelText: tl('云端文件路径'),
                  hintText: 'zhipu/zhipu_backup.json',
                ),
              ),
              const SizedBox(height: 10),
              Text(
                tl(
                  '提示：坚果云通常要使用“应用密码”；Nextcloud 地址一般类似 /remote.php/dav/files/用户名/。账号和密码使用 Android Keystore 保护，不会进入 JSON、剪贴板或云端备份。',
                ),
                style: TextStyle(
                  fontSize: 12,
                  height: 1.38,
                  color: kMuted.withOpacity(.95),
                ),
              ),
              const SizedBox(height: 14),
              FilledButton.icon(
                onPressed: () async {
                  final next = current.copyWith(
                    provider: provider,
                    serverUrl: urlCtl.text.trim(),
                    username:
                        userCtl.text.trim().isEmpty && passCtl.text.isEmpty
                        ? current.username
                        : userCtl.text.trim(),
                    password:
                        userCtl.text.trim().isEmpty && passCtl.text.isEmpty
                        ? current.password
                        : passCtl.text,
                    remotePath: pathCtl.text.trim().isEmpty
                        ? 'zhipu/zhipu_backup.json'
                        : pathCtl.text.trim(),
                  );
                  try {
                    await store.updateCloudSyncSettings(next);
                  } catch (_) {
                    if (context.mounted) {
                      showNativeSnack(
                        context,
                        store.cloudCredentialsUnavailable
                            ? store.cloudCredentialsUnavailableMessage
                            : tr('store.credentialsSaveFailed'),
                      );
                    }
                    return;
                  }
                  if (context.mounted) {
                    Navigator.pop(context);
                    showNativeSnack(context, tl('云端同步设置已保存'));
                  }
                },
                icon: const Icon(Icons.check_rounded),
                label: Text(tl('保存云端设置')),
              ),
              if (current.hasCredentials ||
                  store.cloudCredentialsUnavailable) ...[
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: () async {
                    try {
                      await store.clearCloudCredentials();
                    } catch (_) {
                      if (context.mounted) {
                        showNativeSnack(
                          context,
                          tr('store.credentialsClearFailed'),
                        );
                      }
                      return;
                    }
                    if (!context.mounted) return;
                    Navigator.pop(context);
                    showNativeSnack(context, tl('已清除安全凭据'));
                  },
                  icon: const Icon(Icons.lock_reset_rounded),
                  label: Text(tl('清除已保存凭据')),
                ),
              ],
            ],
          );
        },
      ),
    );
  } finally {
    urlCtl.dispose();
    userCtl.dispose();
    passCtl.dispose();
    pathCtl.dispose();
  }
}

class _SettingsLocalDataCard extends StatelessWidget {
  const _SettingsLocalDataCard();

  @override
  Widget build(BuildContext context) {
    final store = context.store;
    final dark = context.isDark;
    final total = store.assets.length + store.wishes.length;
    final primaryText = dark ? Colors.white.withValues(alpha: .94) : kText;
    final secondaryText = dark
        ? Colors.white.withValues(alpha: .62)
        : const Color(0x99141518);
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: dark
              ? const [Color(0xFF0F3650), Color(0xFF0B2538), Color(0xFF071A28)]
              : const [Color(0xFF7CC6F2), Color(0xFFC8EBFF), Colors.white],
        ),
        border: Border.all(
          color: Colors.white.withValues(alpha: dark ? .08 : .46),
        ),
        boxShadow: [
          BoxShadow(
            color: kBrand.withValues(alpha: dark ? .055 : .22),
            blurRadius: 28,
            offset: const Offset(0, 14),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            tl('本机数据'),
            style: TextStyle(fontSize: 13, color: secondaryText),
          ),
          const SizedBox(height: 5),
          Text(
            '$total',
            style: TextStyle(
              fontSize: 23,
              height: 1,
              letterSpacing: -1.2,
              color: primaryText,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            tl('资产与心愿记录保存在当前设备，备份后可随时恢复。'),
            style: TextStyle(
              fontSize: 12.5,
              height: 1.38,
              color: secondaryText,
            ),
          ),
          const SizedBox(height: 14),
          LayoutBuilder(
            builder: (context, constraints) {
              final metrics = [
                _SettingsMetricPill('${store.categories.length}', tl('分类')),
                _SettingsMetricPill('${store.tags.length}', tl('标签')),
                _SettingsMetricPill('${store.snapshots.length}', tl('快照')),
              ];
              final pillWidth = 24 + MediaQuery.textScalerOf(context).scale(54);
              if (constraints.maxWidth < pillWidth * metrics.length + 16) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 8,
                  children: metrics,
                );
              }
              return Row(
                spacing: 8,
                children: [for (final pill in metrics) Expanded(child: pill)],
              );
            },
          ),
        ],
      ),
    );
  }
}

class _SettingsMetricPill extends StatelessWidget {
  const _SettingsMetricPill(this.value, this.label);

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final dark = context.isDark;
    return Container(
      constraints: const BoxConstraints(minHeight: 62),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: dark ? .055 : .54),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: Colors.white.withValues(alpha: dark ? .08 : .48),
        ),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            value,
            style: TextStyle(
              fontSize: 18,
              height: 1,
              color: dark ? Colors.white.withValues(alpha: .92) : kText,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              color: dark
                  ? Colors.white.withValues(alpha: .56)
                  : const Color(0x99141518),
            ),
          ),
        ],
      ),
    );
  }
}

class _SettingsFormatPreview extends StatelessWidget {
  const _SettingsFormatPreview();

  @override
  Widget build(BuildContext context) {
    final settings = context.store.settings;
    final duration = durationWithCalendarText(428, settings.durationMode);
    final separator = settings.useThousandsSeparator ? tl('千位分隔') : tl('无千位分隔');
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 12),
      child: Row(
        spacing: 12,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  tr('settings.formatPreview'),
                  style: const TextStyle(color: kMuted, fontSize: 12),
                ),
                const SizedBox(height: 6),
                Text(
                  money(12345.67, settings),
                  style: const TextStyle(fontSize: 19, letterSpacing: -.4),
                ),
                const SizedBox(height: 5),
                Text(
                  '$duration · $separator',
                  style: const TextStyle(color: kMuted, fontSize: 12),
                ),
              ],
            ),
          ),
          ExcludeSemantics(
            child: Container(
              width: 52,
              height: 52,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: kBrand.withValues(alpha: .18),
                borderRadius: BorderRadius.circular(18),
              ),
              child: const FittedBox(
                fit: BoxFit.scaleDown,
                child: Text('🏷️', style: TextStyle(fontSize: 26)),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class SettingsSection extends StatelessWidget {
  final String title;
  final List<Widget> children;
  const SettingsSection({super.key, this.title = '', required this.children});
  @override
  Widget build(BuildContext context) {
    if (children.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (title.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(left: 4, bottom: 7),
              child: Semantics(
                header: true,
                child: Text(
                  title,
                  style: TextStyle(
                    color: _settingsControlAccent(context),
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ),
          AppCard(
            padding: const EdgeInsets.symmetric(vertical: 5, horizontal: 12),
            child: Material(
              type: MaterialType.transparency,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var index = 0; index < children.length; index++) ...[
                    if (index > 0)
                      Divider(
                        height: 1,
                        indent: 50,
                        color: (context.isDark ? Colors.white : kMuted)
                            .withValues(alpha: .12),
                      ),
                    children[index],
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

enum SettingRowValueStyle { pill, choice, readout }

class SettingRow extends StatelessWidget {
  final bool prominent;
  final IconData icon;
  final Color iconBg;
  final String label;
  final String? description;
  final String? value;
  final bool? showChevron;
  final SettingRowValueStyle valueStyle;
  final bool danger;
  final Widget? trailing;
  final VoidCallback? onTap;
  final ValueChanged<BuildContext>? onMotionTap;
  const SettingRow({
    super.key,
    this.prominent = false,
    required this.icon,
    required this.iconBg,
    required this.label,
    this.description,
    this.value,
    this.showChevron,
    this.valueStyle = SettingRowValueStyle.pill,
    this.danger = false,
    this.trailing,
    this.onTap,
    this.onMotionTap,
  }) : assert(onTap == null || onMotionTap == null);
  @override
  Widget build(BuildContext context) {
    final motionTap = onMotionTap;
    if (motionTap != null) {
      return ValoraMotionTrigger(
        builder: (sourceContext) =>
            _buildRow(sourceContext, () => motionTap(sourceContext)),
      );
    }
    return _buildRow(context, onTap);
  }

  Widget _buildRow(BuildContext context, VoidCallback? callback) {
    final dark = context.isDark;
    final detail = description;
    final colors = Theme.of(context).colorScheme;
    final valueText = value;
    final badge = valueText == null
        ? null
        : switch (valueStyle) {
            SettingRowValueStyle.pill => ValuePill(valueText),
            SettingRowValueStyle.choice => ValuePill(valueText, choice: true),
            SettingRowValueStyle.readout => ValuePill(
              valueText,
              emphasized: true,
            ),
          };
    final end =
        trailing ??
        ((showChevron ?? (callback != null)) &&
                valueStyle != SettingRowValueStyle.choice
            ? const Icon(Icons.chevron_right_rounded, color: kMuted, size: 22)
            : null);
    return InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: callback == null
          ? null
          : () {
              lightHaptic();
              callback();
            },
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 9),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final stackBadge =
                badge != null &&
                (constraints.maxWidth < 260 ||
                    MediaQuery.textScalerOf(context).scale(12) > 16);
            final showBelow = badge != null && detail != null && !stackBadge;
            final row = Row(
              children: [
                Container(
                  width: prominent ? 50 : 36,
                  height: prominent ? 50 : 36,
                  decoration: BoxDecoration(
                    color:
                        (danger
                                ? colors.error
                                : Color.lerp(iconBg, kBrand, .86)!)
                            .withValues(alpha: dark ? .16 : .21),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    icon,
                    size: prominent ? 24 : 19,
                    color: danger
                        ? colors.error
                        : dark
                        ? kBrand
                        : kDarkBlueSoft,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        label,
                        style: TextStyle(
                          fontWeight: FontWeight.normal,
                          fontSize: prominent ? 16 : 15,
                          letterSpacing: -.08,
                          color: danger
                              ? Theme.of(context).colorScheme.error
                              : (dark
                                    ? Colors.white.withValues(alpha: .92)
                                    : kText),
                        ),
                      ),
                      if (detail != null && !showBelow) ...[
                        SizedBox(height: prominent ? 5 : 3),
                        Text(
                          detail,
                          style: TextStyle(
                            color: dark
                                ? Colors.white60
                                : const Color(0xFF71777F),
                            fontSize: prominent ? 13 : 12,
                            height: 1.38,
                          ),
                        ),
                      ],
                      if (badge != null && stackBadge) ...[
                        const SizedBox(height: 5),
                        badge,
                      ],
                    ],
                  ),
                ),
                if (badge != null && !stackBadge) ...[
                  const SizedBox(width: 8),
                  ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: constraints.maxWidth * .35,
                    ),
                    child: badge,
                  ),
                ],
                if (end != null) ...[const SizedBox(width: 8), end],
              ],
            );
            if (!showBelow) return row;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                row,
                Padding(
                  padding: const EdgeInsetsDirectional.only(start: 48, top: 2),
                  child: Text(
                    detail,
                    style: TextStyle(
                      color: dark ? Colors.white60 : const Color(0xFF71777F),
                      fontSize: 12,
                      height: 1.38,
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class SettingSwitchRow extends StatelessWidget {
  final IconData icon;
  final Color iconBg;
  final String label;
  final String? description;
  final bool value;
  final ValueChanged<bool>? onChanged;
  const SettingSwitchRow({
    super.key,
    required this.icon,
    required this.iconBg,
    required this.label,
    this.description,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final change = onChanged;
    void update(bool next) {
      tapHaptic();
      change?.call(next);
    }

    return MergeSemantics(
      child: SettingRow(
        icon: icon,
        iconBg: iconBg,
        label: label,
        description: description,
        onTap: change == null ? null : () => change(!value),
        trailing: AnimatedOpacity(
          duration: valoraMotionDuration(context, _ValoraMotion.control),
          opacity: change == null ? .4 : 1,
          child: Switch(
            value: value,
            onChanged: change == null ? null : update,
            materialTapTargetSize: MaterialTapTargetSize.padded,
          ),
        ),
      ),
    );
  }
}

class CloudBackupStatusRow extends StatefulWidget {
  final CloudSyncSettings cloud;
  final VoidCallback? onReview;

  const CloudBackupStatusRow({super.key, required this.cloud, this.onReview});

  @override
  State<CloudBackupStatusRow> createState() => _CloudBackupStatusRowState();
}

class _CloudBackupStatusRowState extends State<CloudBackupStatusRow> {
  late final StreamSubscription<void> _subscription;
  String? _status;
  int _request = 0;

  @override
  void initState() {
    super.initState();
    _subscription = NativeBridge.cloudBackupStatusChanges.listen(
      (_) => _refresh(),
    );
    unawaited(_refresh());
  }

  @override
  void didUpdateWidget(covariant CloudBackupStatusRow oldWidget) {
    super.didUpdateWidget(oldWidget);
    final before = oldWidget.cloud;
    final after = widget.cloud;
    if (before.provider != after.provider ||
        before.serverUrl != after.serverUrl ||
        before.remotePath != after.remotePath ||
        before.credentialBinding != after.credentialBinding) {
      unawaited(_refresh());
    }
  }

  Future<void> _refresh() async {
    final request = ++_request;
    final result = await const LocalSqliteStorage().loadCloudBackupStatus(
      widget.cloud,
    );
    if (!mounted || request != _request) return;
    final next = result == null
        ? 'unavailable'
        : (result['state']?.toString() ?? '');
    if (_status != next) setState(() => _status = next);
  }

  @override
  void dispose() {
    _subscription.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final status = _status;
    final description = switch (status) {
      null => tr('notification.statusPending'),
      'conflict' => tr('settings.cloudAutoStatusConflict'),
      'retrying' => tr('settings.cloudAutoStatusRetrying'),
      'failed' => tr('settings.cloudAutoStatusFailed'),
      'unavailable' => tr('settings.cloudAutoStatusUnavailable'),
      _ => tr('settings.cloudAutoStatusReady'),
    };
    final canReview = status == 'conflict' || status == 'failed';
    return Semantics(
      liveRegion: true,
      child: SettingRow(
        icon: canReview ? Icons.cloud_off_rounded : Icons.cloud_done_outlined,
        iconBg: canReview ? const Color(0xFFFFB49A) : const Color(0xFFC8EBFF),
        label: tr('settings.cloudAutoStatus'),
        description: description,
        danger: canReview,
        onTap: canReview ? widget.onReview : null,
      ),
    );
  }
}

class ReminderStatusRow extends StatefulWidget {
  final String refreshKey;

  const ReminderStatusRow({super.key, required this.refreshKey});

  @override
  State<ReminderStatusRow> createState() => _ReminderStatusRowState();
}

class _ReminderStatusRowState extends State<ReminderStatusRow> {
  late Future<NativeBridgeResult<Map<String, dynamic>>> _future;

  @override
  void initState() {
    super.initState();
    _future = NativeBridge.getReminderStatusResult();
  }

  @override
  void didUpdateWidget(covariant ReminderStatusRow oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.refreshKey != widget.refreshKey) {
      _future = NativeBridge.getReminderStatusResult();
    }
  }

  String _description(NativeBridgeResult<Map<String, dynamic>> result) {
    if (result.isFailure) return tr('notification.statusFailed');
    final payload = result.value ?? const <String, dynamic>{};
    switch (payload['result']?.toString()) {
      case 'scheduled':
        return tlf('notification.statusScheduled', {
          'n': '${payload['scheduledCount'] ?? 0}',
        });
      case 'permission_denied':
        return tr('notification.statusPermissionDenied');
      case 'disabled':
        return tr('notification.statusDisabled');
      case 'pending':
        return tr('notification.statusPending');
      case 'no_reminders':
        return tlf('notification.statusScheduled', {'n': '0'});
      default:
        return tr('notification.statusFailed');
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<NativeBridgeResult<Map<String, dynamic>>>(
      future: _future,
      builder: (context, snapshot) {
        final result = snapshot.data;
        return SettingRow(
          icon: Icons.event_available_rounded,
          iconBg: const Color(0xFFC8EBFF),
          label: tr('notification.title'),
          description: result == null
              ? tr('notification.statusPending')
              : _description(result),
          trailing: result == null
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: _ValoraBusyIndicator(strokeWidth: 2),
                )
              : null,
          value: result == null
              ? null
              : '${result.value?['scheduledCount'] ?? 0}',
        );
      },
    );
  }
}

class SubjectSegmentationStatusRow extends StatefulWidget {
  const SubjectSegmentationStatusRow({super.key});

  @override
  State<SubjectSegmentationStatusRow> createState() =>
      _SubjectSegmentationStatusRowState();
}

class _SubjectSegmentationStatusRowState
    extends State<SubjectSegmentationStatusRow> {
  late Future<NativeBridgeResult<Map<String, dynamic>>> _future;

  @override
  void initState() {
    super.initState();
    _future = NativeBridge.getSubjectSegmentationStatusResult();
  }

  String _statusLabel(NativeBridgeResult<Map<String, dynamic>> result) {
    if (result.isFailure) return tr('sticker.modelUnavailable');
    if (result.value?['detail'] == 'not_checked')
      return tr('settings.modelUnchecked');
    switch (result.value?['status']?.toString()) {
      case 'downloading':
        return tr('sticker.modelDownloading');
      case 'ready':
        return tr('sticker.modelReady');
      default:
        return tr('sticker.modelUnavailable');
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<NativeBridgeResult<Map<String, dynamic>>>(
      future: _future,
      builder: (context, snapshot) {
        final result = snapshot.data;
        return SettingRow(
          icon: Icons.auto_fix_high_rounded,
          iconBg: const Color(0xFFAEE6FF),
          label: tr('sticker.modelStatus'),
          description: result == null
              ? tr('sticker.modelDownloading')
              : _statusLabel(result),
          trailing: result == null
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: _ValoraBusyIndicator(strokeWidth: 2),
                )
              : null,
          value: result == null
              ? null
              : result.value?['status']?.toString() ?? 'unavailable',
        );
      },
    );
  }
}

class SettingSliderRow extends StatefulWidget {
  final IconData icon;
  final Color iconBg;
  final String label;
  final String description;
  final double value;
  final ValueChanged<double> onChangeEnd;

  const SettingSliderRow({
    super.key,
    required this.icon,
    required this.iconBg,
    required this.label,
    required this.description,
    required this.value,
    required this.onChangeEnd,
  });

  @override
  State<SettingSliderRow> createState() => _SettingSliderRowState();
}

class _SettingSliderRowState extends State<SettingSliderRow> {
  static const _steps = 100;

  late double _draftValue = widget.value;
  bool _adjusting = false;

  @override
  void didUpdateWidget(covariant SettingSliderRow oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_adjusting && oldWidget.value != widget.value) {
      _draftValue = widget.value;
    }
  }

  void _preview(double value) {
    if (_draftValue != value) setState(() => _draftValue = value);
  }

  void _commit(double value) {
    _adjusting = false;
    final next = (value * _steps).round() / _steps;
    _preview(next);
    if (next != widget.value) widget.onChangeEnd(next);
  }

  @override
  Widget build(BuildContext context) {
    final rangeStyle = Theme.of(context).textTheme.bodySmall
        ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SettingRow(
          icon: widget.icon,
          iconBg: widget.iconBg,
          label: widget.label,
          description: widget.description,
          value: '${(_draftValue * 100).round()}%',
          valueStyle: SettingRowValueStyle.readout,
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(0, 0, 0, 12),
          child: Column(
            children: [
              ValoraAdaptiveSlider(
                semanticLabel: widget.label,
                value: _draftValue,
                divisions: _steps,
                onChangeStart: (_) => _adjusting = true,
                onChanged: _preview,
                onChangeEnd: _commit,
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  spacing: 8,
                  children: [
                    Flexible(
                      child: Text(
                        tr('settings.glassSoftness.clear'),
                        style: rangeStyle,
                      ),
                    ),
                    Flexible(
                      child: Text(
                        tr('settings.glassSoftness.frosted'),
                        style: rangeStyle,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class ValuePill extends StatelessWidget {
  final String text;
  final bool choice, emphasized;
  const ValuePill(
    this.text, {
    super.key,
    this.choice = false,
    this.emphasized = false,
  });
  @override
  Widget build(BuildContext context) {
    final dark = context.isDark;
    final color = emphasized
        ? (dark ? kBrand : kDarkBlueSoft)
        : dark
        ? Colors.white70
        : kText;
    final label = Text(
      text,
      style: TextStyle(
        color: color,
        fontSize: 13,
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
    );
    return Container(
      padding: EdgeInsets.fromLTRB(11, 6, choice ? 6 : 11, 6),
      decoration: BoxDecoration(
        color: emphasized
            ? kBrand.withValues(alpha: .23)
            : dark
            ? Colors.white.withValues(alpha: .07)
            : kSoft,
        borderRadius: BorderRadius.circular(18),
      ),
      child: choice
          ? Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(child: label),
                const SizedBox(width: 3),
                Icon(Icons.keyboard_arrow_down_rounded, size: 17, color: color),
              ],
            )
          : label,
    );
  }
}

String themeSettingLabel(ThemeSetting value) {
  switch (value) {
    case ThemeSetting.light:
      return tr('theme.light');
    case ThemeSetting.dark:
      return tr('theme.dark');
    case ThemeSetting.system:
      return tr('theme.system');
  }
}

String durationModeLabel(DurationMode value) {
  switch (value) {
    case DurationMode.days:
      return tr('duration.days');
    case DurationMode.weeks:
      return tr('duration.weeks');
    case DurationMode.months:
      return tr('duration.months');
    case DurationMode.years:
      return tr('duration.years');
  }
}

Future<void> _editSettingsCurrency(BuildContext context) async {
  final store = context.store;
  var draft = store.settings.currencyUnit;
  final result = await _showValoraBottomSheet<String>(
    context,
    title: tr('settings.currencySymbol'),
    builder: (sheet) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextFormField(
          initialValue: draft,
          decoration: InputDecoration(labelText: tl('例如 ¥ / \$ / RMB')),
          textInputAction: TextInputAction.done,
          onChanged: (value) => draft = value,
          onFieldSubmitted: (value) => Navigator.pop(sheet, value),
        ),
        const SizedBox(height: 12),
        Wrap(
          alignment: WrapAlignment.end,
          spacing: 8,
          children: [
            TextButton(
              onPressed: () => Navigator.pop(sheet),
              child: Text(tr('common.cancel')),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(sheet, draft),
              child: Text(tr('common.save')),
            ),
          ],
        ),
      ],
    ),
  );
  if (result == null || !context.mounted) return;
  final value = result.trim();
  store.updateSettings(
    store.settings.copyWith(currencyUnit: value.isEmpty ? '¥' : value),
  );
}

const List<String> _smartCategoryIcons = [
  '📦',
  '📱',
  '💻',
  '⌨️',
  '🖱️',
  '🖥️',
  '⌚',
  '🎧',
  '🎙️',
  '🔊',
  '📷',
  '🎥',
  '🎮',
  '🕹️',
  '💾',
  '🔌',
  '🔋',
  '🧲',
  '📡',
  '🚗',
  '🏍️',
  '🚲',
  '🛴',
  '🚇',
  '✈️',
  '🧳',
  '🏠',
  '🛋️',
  '🛏️',
  '🪑',
  '💡',
  '🧹',
  '🍳',
  '☕',
  '🍽️',
  '👕',
  '👖',
  '👟',
  '🧥',
  '🎒',
  '👜',
  '👓',
  '💄',
  '⌛',
  '💍',
  '📚',
  '✏️',
  '🗂️',
  '🎹',
  '🎸',
  '🎧',
  '🎨',
  '🧸',
  '🎁',
  '🛠️',
  '🧰',
  '🔧',
  '🏃',
  '🏀',
  '🏸',
  '🏕️',
  '🐱',
  '🐶',
  '🌿',
  '💊',
  '💳',
  '🧾',
  '💰',
  '⭐',
  '❤️',
  '🔥',
  '✨',
];

const List<String> _smartColorPalette = [
  '#7cc6f2',
  '#60A5FA',
  '#38BDF8',
  '#34D399',
  '#4ADE80',
  '#A3E635',
  '#FACC15',
  '#FDBA74',
  '#FB7185',
  '#F472B6',
  '#A78BFA',
  '#818CF8',
  '#94A3B8',
  '#111827',
];

const Map<String, String> _categoryIconKeywords = {
  '电子数码': '💻',
  '数码': '💻',
  '电子': '💻',
  '手机': '💻',
  '平板': '💻',
  '电脑': '💻',
  '笔记本': '💻',
  '键盘': '💻',
  '鼠标': '💻',
  '显示器': '💻',
  '硬盘': '💻',
  '充电': '💻',
  '影音娱乐': '🎧',
  '影音': '🎧',
  '耳机': '🎧',
  '音箱': '🎧',
  '麦克风': '🎧',
  '电视': '🎧',
  '影像创作': '📷',
  '摄影': '📷',
  '相机': '📷',
  '镜头': '📷',
  '摄像': '📷',
  '创作': '📷',
  '游戏兴趣': '🎮',
  '游戏': '🎮',
  '主机': '🎮',
  '掌机': '🎮',
  '兴趣': '🎮',
  '娱乐': '🎮',
  '学习办公': '📚',
  '学习': '📚',
  '办公': '📚',
  '书': '📚',
  '文具': '📚',
  '文件': '📚',
  '穿搭配饰': '👕',
  '穿搭': '👕',
  '服饰': '👕',
  '衣服': '👕',
  '鞋': '👕',
  '包': '👕',
  '眼镜': '👕',
  '饰品': '👕',
  '家居生活': '🏠',
  '家居': '🏠',
  '家电': '🏠',
  '家具': '🏠',
  '厨房': '🏠',
  '生活': '🏠',
  '清洁': '🏠',
  '出行交通': '🚗',
  '出行': '🚗',
  '交通': '🚗',
  '车': '🚗',
  '自行车': '🚗',
  '旅行': '🚗',
  '通勤': '🚗',
  '健康运动': '🏃',
  '健康': '🏃',
  '运动': '🏃',
  '户外': '🏃',
  '篮球': '🏃',
  '羽毛球': '🏃',
  '药': '🏃',
  '工具维修': '🧰',
  '工具': '🧰',
  '维修': '🧰',
  '五金': '🧰',
  '收藏纪念': '⭐',
  '收藏': '⭐',
  '纪念': '⭐',
  '礼物': '⭐',
  '玩具': '⭐',
  '软件服务': '💳',
  '软件': '💳',
  '订阅': '💳',
  '服务': '💳',
  '会员': '💳',
  '卡': '💳',
};

String _suggestCategoryIcon(String raw) {
  final name = raw.trim();
  if (name.isEmpty) return '📦';
  for (final entry in _categoryIconKeywords.entries) {
    if (name.contains(entry.key)) return entry.value;
  }
  return _smartCategoryIcons[name.codeUnits.fold<int>(0, (a, b) => a + b) %
      _smartCategoryIcons.length];
}

String _suggestColor(String raw) {
  final name = raw.trim();
  if (name.isEmpty) return '#7cc6f2';
  return _smartColorPalette[name.codeUnits.fold<int>(0, (a, b) => a + b * 7) %
      _smartColorPalette.length];
}

Widget _smartColorPicker({
  required BuildContext context,
  required String value,
  required ValueChanged<String> onChanged,
}) {
  return Wrap(
    spacing: 10,
    runSpacing: 10,
    children: _smartColorPalette.map((hex) {
      final active = hex.toLowerCase() == value.toLowerCase();
      return InkWell(
        borderRadius: BorderRadius.circular(999),
        onTap: () {
          tapHaptic();
          onChanged(hex);
        },
        child: AnimatedContainer(
          duration: _ValoraMotion.spatial(context, _ValoraMotion.control),
          curve: _ValoraMotion.ease,
          width: active ? 42 : 36,
          height: active ? 42 : 36,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: parseColor(hex),
            border: Border.all(
              color: active
                  ? (context.isDark ? Colors.white : kText)
                  : Colors.white.withOpacity(.92),
              width: active ? 3 : 2,
            ),
            boxShadow: [
              BoxShadow(
                color: parseColor(hex).withOpacity(.28),
                blurRadius: 14,
                offset: const Offset(0, 7),
              ),
            ],
          ),
          child: active
              ? const Icon(Icons.check_rounded, color: Colors.white, size: 18)
              : null,
        ),
      );
    }).toList(),
  );
}

Widget _smartIconPicker({
  required String value,
  required ValueChanged<String> onChanged,
}) {
  return Builder(
    builder: (context) => Wrap(
      spacing: 8,
      runSpacing: 8,
      children: _smartCategoryIcons.map((item) {
        final active = item == value;
        return ChoiceChip(
          chipAnimationStyle: _ValoraMotion.chipStyle(context),
          label: Text(item, style: const TextStyle(fontSize: 19)),
          selected: active,
          onSelected: (_) {
            tapHaptic();
            onChanged(item);
          },
        );
      }).toList(),
    ),
  );
}

Widget _customIconInput({
  required String value,
  required ValueChanged<String> onChanged,
}) {
  final ctl = TextEditingController(text: value);
  return TextField(
    controller: ctl,
    decoration: InputDecoration(
      labelText: tl('自定义图标 / Emoji'),
      hintText: tl('可以输入任意 Emoji，例如 🧪 / 🏎️ / 🪴'),
      prefixIcon: const Icon(Icons.edit_rounded),
    ),
    onChanged: (v) {
      final icon = v.trim();
      if (icon.isNotEmpty) onChanged(String.fromCharCode(icon.runes.first));
    },
  );
}

Widget _presetChip({
  required String icon,
  required String label,
  required VoidCallback onTap,
}) {
  return Builder(
    builder: (context) => ActionChip(
      chipAnimationStyle: _ValoraMotion.chipStyle(context),
      avatar: Text(icon),
      label: Text(label),
      onPressed: onTap,
    ),
  );
}

void showSmartCategoryCreateSheet(
  BuildContext context, {
  String? initialName,
  ValueChanged<String>? onCreated,
}) {
  final store = context.store;
  final ctl = TextEditingController(text: initialName?.trim() ?? '');
  var iconValue = _suggestCategoryIcon(ctl.text);
  var colorValue = _suggestColor(ctl.text);
  var manualIcon = false;
  var manualColor = false;

  void applyName(String value, void Function(void Function()) setLocal) {
    setLocal(() {
      if (!manualIcon) iconValue = _suggestCategoryIcon(value);
      if (!manualColor) colorValue = _suggestColor(value);
    });
  }

  void applyPreset(String label, void Function(void Function()) setLocal) {
    ctl.text = tl(label);
    setLocal(() {
      iconValue = _suggestCategoryIcon(label);
      colorValue = _suggestColor(label);
      manualIcon = false;
      manualColor = false;
    });
  }

  appSheet(
    context,
    title: tl('新增分类'),
    subtitle: tl('不用手动输入颜色或图标，直接点选即可。'),
    child: StatefulBuilder(
      builder: (sheetContext, setLocal) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 50,
                  height: 50,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: parseColor(colorValue),
                    borderRadius: BorderRadius.circular(17),
                  ),
                  child: Text(iconValue, style: const TextStyle(fontSize: 24)),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextField(
                    controller: ctl,
                    autofocus: true,
                    decoration: InputDecoration(
                      labelText: tl('分类名称，例如 电子数码 / 学习办公 / 家居生活'),
                    ),
                    onChanged: (v) => applyName(v, setLocal),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _presetChip(
                  icon: '💻',
                  label: tl('电子数码'),
                  onTap: () => applyPreset('电子数码', setLocal),
                ),
                _presetChip(
                  icon: '🎧',
                  label: tl('影音娱乐'),
                  onTap: () => applyPreset('影音娱乐', setLocal),
                ),
                _presetChip(
                  icon: '📷',
                  label: tl('影像创作'),
                  onTap: () => applyPreset('影像创作', setLocal),
                ),
                _presetChip(
                  icon: '🎮',
                  label: tl('游戏兴趣'),
                  onTap: () => applyPreset('游戏兴趣', setLocal),
                ),
                _presetChip(
                  icon: '📚',
                  label: tl('学习办公'),
                  onTap: () => applyPreset('学习办公', setLocal),
                ),
                _presetChip(
                  icon: '👕',
                  label: tl('穿搭配饰'),
                  onTap: () => applyPreset('穿搭配饰', setLocal),
                ),
                _presetChip(
                  icon: '🏠',
                  label: tl('家居生活'),
                  onTap: () => applyPreset('家居生活', setLocal),
                ),
                _presetChip(
                  icon: '🚗',
                  label: tl('出行交通'),
                  onTap: () => applyPreset('出行交通', setLocal),
                ),
                _presetChip(
                  icon: '🏃',
                  label: tl('健康运动'),
                  onTap: () => applyPreset('健康运动', setLocal),
                ),
                _presetChip(
                  icon: '🧰',
                  label: tl('工具维修'),
                  onTap: () => applyPreset('工具维修', setLocal),
                ),
                _presetChip(
                  icon: '⭐',
                  label: tl('收藏纪念'),
                  onTap: () => applyPreset('收藏纪念', setLocal),
                ),
                _presetChip(
                  icon: '💳',
                  label: tl('软件服务'),
                  onTap: () => applyPreset('软件服务', setLocal),
                ),
              ],
            ),
            const SizedBox(height: 14),
            SectionLabel(tl('图标')),
            _smartIconPicker(
              value: iconValue,
              onChanged: (v) => setLocal(() {
                iconValue = v;
                manualIcon = true;
              }),
            ),
            const SizedBox(height: 10),
            _customIconInput(
              value: iconValue,
              onChanged: (v) => setLocal(() {
                iconValue = v;
                manualIcon = true;
              }),
            ),
            const SizedBox(height: 14),
            SectionLabel(tl('颜色')),
            _smartColorPicker(
              context: sheetContext,
              value: colorValue,
              onChanged: (v) => setLocal(() {
                colorValue = v;
                manualColor = true;
              }),
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: () async {
                  final label = ctl.text.trim().isEmpty
                      ? tl('新分类')
                      : ctl.text.trim();
                  final now = dateTimeStorageText(DateTime.now());
                  final id = newId('cat');
                  await store.upsertCategory(
                    Category(
                      id: id,
                      name: label,
                      icon: iconValue,
                      color: colorValue,
                      sortOrder: store.categories.length,
                      createdAt: now,
                      updatedAt: now,
                    ),
                  );
                  if (!sheetContext.mounted) return;
                  successHaptic();
                  Navigator.pop(sheetContext);
                  onCreated?.call(id);
                },
                icon: const Icon(Icons.check_rounded),
                label: Text(tl('创建并选中')),
              ),
            ),
          ],
        );
      },
    ),
  );
}

void showSmartTagCreateSheet(
  BuildContext context, {
  String? initialName,
  ValueChanged<String>? onCreated,
}) {
  final store = context.store;
  final ctl = TextEditingController(text: initialName?.trim() ?? '');
  var colorValue = _suggestColor(ctl.text);
  var manualColor = false;

  void applyPreset(String label, void Function(void Function()) setLocal) {
    ctl.text = tl(label);
    setLocal(() {
      colorValue = _suggestColor(label);
      manualColor = false;
    });
  }

  appSheet(
    context,
    title: tl('新增标签'),
    subtitle: tl('不用手动输入颜色，直接从色板选择。'),
    child: StatefulBuilder(
      builder: (sheetContext, setLocal) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  backgroundColor: parseColor(colorValue),
                  child: const Icon(
                    Icons.sell_rounded,
                    color: Colors.white,
                    size: 18,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextField(
                    controller: ctl,
                    autofocus: true,
                    decoration: InputDecoration(
                      labelText: tl('标签名称，例如 通勤 / 收藏 / 维修'),
                    ),
                    onChanged: (v) => setLocal(() {
                      if (!manualColor) colorValue = _suggestColor(v);
                    }),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _presetChip(
                  icon: '🚇',
                  label: tl('通勤'),
                  onTap: () => applyPreset('通勤', setLocal),
                ),
                _presetChip(
                  icon: '💼',
                  label: tl('办公'),
                  onTap: () => applyPreset('办公', setLocal),
                ),
                _presetChip(
                  icon: '📚',
                  label: tl('学习'),
                  onTap: () => applyPreset('学习', setLocal),
                ),
                _presetChip(
                  icon: '⭐',
                  label: tl('收藏'),
                  onTap: () => applyPreset('收藏', setLocal),
                ),
                _presetChip(
                  icon: '🧰',
                  label: tl('维修'),
                  onTap: () => applyPreset('维修', setLocal),
                ),
                _presetChip(
                  icon: '🕰️',
                  label: tl('长期持有'),
                  onTap: () => applyPreset('长期持有', setLocal),
                ),
              ],
            ),
            const SizedBox(height: 14),
            SectionLabel(tl('颜色')),
            _smartColorPicker(
              context: sheetContext,
              value: colorValue,
              onChanged: (v) => setLocal(() {
                colorValue = v;
                manualColor = true;
              }),
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: () async {
                  final label = ctl.text.trim().isEmpty
                      ? tl('新标签')
                      : ctl.text.trim();
                  final now = dateTimeStorageText(DateTime.now());
                  final id = newId('tag');
                  await store.upsertTag(
                    Tag(
                      id: id,
                      name: label,
                      color: colorValue,
                      sortOrder: store.tags.length,
                      createdAt: now,
                      updatedAt: now,
                    ),
                  );
                  if (!sheetContext.mounted) return;
                  successHaptic();
                  Navigator.pop(sheetContext);
                  onCreated?.call(label);
                },
                icon: const Icon(Icons.check_rounded),
                label: Text(tl('创建并加入')),
              ),
            ),
          ],
        );
      },
    ),
  );
}

Future<void> showCategoryManager(BuildContext context) => _openSettingsContent(
  context,
  'categories',
  tr('settings.categoryManage'),
  const CategoryManager(),
);

class CategoryManager extends StatefulWidget {
  const CategoryManager({super.key});
  @override
  State<CategoryManager> createState() => _CategoryManagerState();
}

class _CategoryManagerState extends State<CategoryManager> {
  final name = TextEditingController();
  String selectedIcon = '📦';
  String selectedColor = '#7cc6f2';
  bool manualIcon = false;
  bool manualColor = false;

  @override
  void dispose() {
    name.dispose();
    super.dispose();
  }

  void refreshAfterDestructiveAction() {
    if (mounted) setState(() {});
  }

  void applyNameSuggestion(String value) {
    if (!manualIcon) selectedIcon = _suggestCategoryIcon(value);
    if (!manualColor) selectedColor = _suggestColor(value);
  }

  void applyPreset(String label) {
    name.text = tl(label);
    selectedIcon = _suggestCategoryIcon(label);
    selectedColor = _suggestColor(label);
    manualIcon = false;
    manualColor = false;
    setState(() {});
  }

  Future<void> addCategory() async {
    final store = context.store;
    final now = dateTimeStorageText(DateTime.now());
    final label = name.text.trim().isEmpty ? tl('新分类') : name.text.trim();
    await store.upsertCategory(
      Category(
        id: newId('cat'),
        name: label,
        icon: selectedIcon,
        color: selectedColor,
        sortOrder: store.categories.length,
        createdAt: now,
        updatedAt: now,
      ),
    );
    name.clear();
    selectedIcon = '📦';
    selectedColor = '#7cc6f2';
    manualIcon = false;
    manualColor = false;
    successHaptic();
    setState(() {});
  }

  void editCategory(BuildContext sourceContext, Category category) {
    final ctl = TextEditingController(text: category.name);
    var iconValue = category.icon;
    var colorValue = category.color;
    appSheet(
      sourceContext,
      title: tl('编辑分类'),
      subtitle: tl('直接点选图标和颜色，不需要手动输入十六进制色值。'),
      child: StatefulBuilder(
        builder: (context, setLocal) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  CircleAvatar(
                    backgroundColor: parseColor(colorValue),
                    child: Text(
                      iconValue,
                      style: const TextStyle(fontSize: 20),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextField(
                      controller: ctl,
                      decoration: InputDecoration(labelText: tl('分类名称')),
                      onChanged: (v) => setLocal(() {
                        iconValue = _suggestCategoryIcon(v);
                        colorValue = _suggestColor(v);
                      }),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              SectionLabel(tl('图标')),
              _smartIconPicker(
                value: iconValue,
                onChanged: (v) => setLocal(() => iconValue = v),
              ),
              const SizedBox(height: 10),
              _customIconInput(
                value: iconValue,
                onChanged: (v) => setLocal(() => iconValue = v),
              ),
              const SizedBox(height: 14),
              SectionLabel(tl('颜色')),
              _smartColorPicker(
                context: context,
                value: colorValue,
                onChanged: (v) => setLocal(() => colorValue = v),
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: () async {
                    await context.store.upsertCategory(
                      category.copyWith(
                        name: ctl.text.trim().isEmpty
                            ? category.name
                            : ctl.text.trim(),
                        icon: iconValue,
                        color: colorValue,
                      ),
                    );
                    if (!context.mounted) return;
                    Navigator.pop(context);
                    setState(() {});
                  },
                  icon: const Icon(Icons.check_rounded),
                  label: Text(tl('保存分类')),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final store = context.store;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: context.isDark
                ? Colors.white.withOpacity(.05)
                : const Color(0xFFF6F9FC),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(
              color: context.isDark ? Colors.white10 : Colors.black12,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () async {
                    await context.store.applyRecommendedCategorySystem();
                    if (!context.mounted) return;
                    successHaptic();
                    setState(() {});
                    showNativeSnack(context, tl('已应用推荐大类，并迁移手机/电脑等旧小类'));
                  },
                  icon: const Icon(Icons.auto_awesome_rounded),
                  label: Text(tl('应用推荐分类体系')),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Container(
                    width: 50,
                    height: 50,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: parseColor(selectedColor),
                      borderRadius: BorderRadius.circular(17),
                    ),
                    child: Text(
                      selectedIcon,
                      style: const TextStyle(fontSize: 24),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextField(
                      controller: name,
                      decoration: InputDecoration(
                        labelText: tl('分类名称，例如 电子数码 / 学习办公 / 家居生活'),
                      ),
                      onChanged: (v) => setState(() => applyNameSuggestion(v)),
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    onPressed: addCategory,
                    child: Text(tr('common.add')),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _presetChip(
                    icon: '💻',
                    label: tl('电子数码'),
                    onTap: () => applyPreset('电子数码'),
                  ),
                  _presetChip(
                    icon: '🎧',
                    label: tl('影音娱乐'),
                    onTap: () => applyPreset('影音娱乐'),
                  ),
                  _presetChip(
                    icon: '📷',
                    label: tl('影像创作'),
                    onTap: () => applyPreset('影像创作'),
                  ),
                  _presetChip(
                    icon: '🎮',
                    label: tl('游戏兴趣'),
                    onTap: () => applyPreset('游戏兴趣'),
                  ),
                  _presetChip(
                    icon: '📚',
                    label: tl('学习办公'),
                    onTap: () => applyPreset('学习办公'),
                  ),
                  _presetChip(
                    icon: '👕',
                    label: tl('穿搭配饰'),
                    onTap: () => applyPreset('穿搭配饰'),
                  ),
                  _presetChip(
                    icon: '🏠',
                    label: tl('家居生活'),
                    onTap: () => applyPreset('家居生活'),
                  ),
                  _presetChip(
                    icon: '🚗',
                    label: tl('出行交通'),
                    onTap: () => applyPreset('出行交通'),
                  ),
                  _presetChip(
                    icon: '🏃',
                    label: tl('健康运动'),
                    onTap: () => applyPreset('健康运动'),
                  ),
                  _presetChip(
                    icon: '🧰',
                    label: tl('工具维修'),
                    onTap: () => applyPreset('工具维修'),
                  ),
                  _presetChip(
                    icon: '⭐',
                    label: tl('收藏纪念'),
                    onTap: () => applyPreset('收藏纪念'),
                  ),
                  _presetChip(
                    icon: '💳',
                    label: tl('软件服务'),
                    onTap: () => applyPreset('软件服务'),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              SectionLabel(tl('直接选图标')),
              _smartIconPicker(
                value: selectedIcon,
                onChanged: (v) => setState(() {
                  selectedIcon = v;
                  manualIcon = true;
                }),
              ),
              const SizedBox(height: 10),
              _customIconInput(
                value: selectedIcon,
                onChanged: (v) => setState(() {
                  selectedIcon = v;
                  manualIcon = true;
                }),
              ),
              const SizedBox(height: 14),
              SectionLabel(tl('直接选颜色')),
              _smartColorPicker(
                context: context,
                value: selectedColor,
                onChanged: (v) => setState(() {
                  selectedColor = v;
                  manualColor = true;
                }),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        SectionLabel(tl('已有分类')),
        if (store.categories.isEmpty)
          Text(tl('还没有分类。'), style: const TextStyle(color: kMuted)),
        ...store.categories.map(
          (c) => ValoraMotionTrigger(
            key: ValueKey('category-motion-${c.id}'),
            builder: (sourceContext) => ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Container(
                width: 44,
                height: 44,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: parseColor(c.color).withOpacity(.92),
                  borderRadius: BorderRadius.circular(15),
                ),
                child: Text(c.icon, style: const TextStyle(fontSize: 21)),
              ),
              title: Text(
                store.categoryName(c.id),
                style: const TextStyle(fontWeight: FontWeight.normal),
              ),
              subtitle: Text(c.color),
              onTap: () => editCategory(sourceContext, c),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ValoraGlassIconButton(
                    icon: Icons.edit_rounded,
                    size: 36,
                    tooltip: tl('编辑分类'),
                    onTap: () => editCategory(sourceContext, c),
                  ),
                  ValoraGlassIconButton(
                    icon: Icons.delete_outline_rounded,
                    size: 36,
                    tooltip: tl('删除分类'),
                    onTap: () => confirmDeleteCategory(context, c),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

Future<void> confirmDeleteCategory(
  BuildContext context,
  Category category,
) async {
  final store = context.store;
  final impact = store.categoryDeleteImpact(category.id);
  final confirmed = await showDestructiveActionSheet(
    context,
    title: tl('删除分类'),
    message: tlf('确认删除「{name}」吗？', {'name': store.categoryName(category.id)}),
    impactSummary: destructiveImpactText(impact),
    actionLabel: tr('common.delete'),
  );
  if (confirmed != true || !context.mounted) return;
  final deleted = await store.deleteCategoryWithUndo(category.id);
  if (!context.mounted || !deleted) return;
  final state = context.findAncestorStateOfType<_CategoryManagerState>();
  state?.refreshAfterDestructiveAction();
  showUndoSnack(context, tr('delete.categoryUndo'));
}

Future<void> showTagManager(BuildContext context) => _openSettingsContent(
  context,
  'tags',
  tr('settings.tagsManage'),
  const TagManager(),
);

class TagManager extends StatefulWidget {
  const TagManager({super.key});
  @override
  State<TagManager> createState() => _TagManagerState();
}

class _TagManagerState extends State<TagManager> {
  final name = TextEditingController();
  String selectedColor = '#7cc6f2';
  bool manualColor = false;

  @override
  void dispose() {
    name.dispose();
    super.dispose();
  }

  void refreshAfterDestructiveAction() {
    if (mounted) setState(() {});
  }

  void applyPreset(String label) {
    name.text = tl(label);
    selectedColor = _suggestColor(label);
    manualColor = false;
    setState(() {});
  }

  Future<void> addTag() async {
    final store = context.store;
    final label = name.text.trim().isEmpty ? tl('新标签') : name.text.trim();
    final now = dateTimeStorageText(DateTime.now());
    await store.upsertTag(
      Tag(
        id: newId('tag'),
        name: label,
        color: selectedColor,
        sortOrder: store.tags.length,
        createdAt: now,
        updatedAt: now,
      ),
    );
    name.clear();
    selectedColor = '#7cc6f2';
    manualColor = false;
    successHaptic();
    setState(() {});
  }

  void editTag(BuildContext sourceContext, Tag tag) {
    final ctl = TextEditingController(text: tag.name);
    var colorValue = tag.color;
    appSheet(
      sourceContext,
      title: tl('编辑标签'),
      subtitle: tl('直接选择颜色即可。'),
      child: StatefulBuilder(
        builder: (context, setLocal) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  CircleAvatar(
                    backgroundColor: parseColor(colorValue),
                    child: const Icon(
                      Icons.sell_rounded,
                      color: Colors.white,
                      size: 18,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextField(
                      controller: ctl,
                      decoration: InputDecoration(labelText: tl('标签名称')),
                      onChanged: (v) =>
                          setLocal(() => colorValue = _suggestColor(v)),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              SectionLabel(tl('颜色')),
              _smartColorPicker(
                context: context,
                value: colorValue,
                onChanged: (v) => setLocal(() => colorValue = v),
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: () async {
                    await context.store.upsertTag(
                      tag.copyWith(
                        name: ctl.text.trim().isEmpty
                            ? tag.name
                            : ctl.text.trim(),
                        color: colorValue,
                      ),
                    );
                    if (!context.mounted) return;
                    Navigator.pop(context);
                    setState(() {});
                  },
                  icon: const Icon(Icons.check_rounded),
                  label: Text(tl('保存标签')),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final store = context.store;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: context.isDark
                ? Colors.white.withOpacity(.05)
                : const Color(0xFFF6F9FC),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(
              color: context.isDark ? Colors.white10 : Colors.black12,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  CircleAvatar(
                    backgroundColor: parseColor(selectedColor),
                    child: const Icon(
                      Icons.sell_rounded,
                      color: Colors.white,
                      size: 18,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextField(
                      controller: name,
                      decoration: InputDecoration(
                        labelText: tl('标签名称，例如 通勤 / 收藏 / 办公'),
                      ),
                      onChanged: (v) => setState(() {
                        if (!manualColor) selectedColor = _suggestColor(v);
                      }),
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    onPressed: addTag,
                    child: Text(tr('common.add')),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _presetChip(
                    icon: '🚇',
                    label: tl('通勤'),
                    onTap: () => applyPreset('通勤'),
                  ),
                  _presetChip(
                    icon: '💼',
                    label: tl('办公'),
                    onTap: () => applyPreset('办公'),
                  ),
                  _presetChip(
                    icon: '📚',
                    label: tl('学习'),
                    onTap: () => applyPreset('学习'),
                  ),
                  _presetChip(
                    icon: '⭐',
                    label: tl('收藏'),
                    onTap: () => applyPreset('收藏'),
                  ),
                  _presetChip(
                    icon: '🧰',
                    label: tl('维修'),
                    onTap: () => applyPreset('维修'),
                  ),
                  _presetChip(
                    icon: '🕰️',
                    label: tl('长期持有'),
                    onTap: () => applyPreset('长期持有'),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              SectionLabel(tl('直接选颜色')),
              _smartColorPicker(
                context: context,
                value: selectedColor,
                onChanged: (v) => setState(() {
                  selectedColor = v;
                  manualColor = true;
                }),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        SectionLabel(tl('已有标签')),
        if (store.tags.isEmpty)
          Text(tl('还没有标签。'), style: const TextStyle(color: kMuted)),
        ...store.tags.map(
          (t) => ValoraMotionTrigger(
            key: ValueKey('tag-motion-${t.id}'),
            builder: (sourceContext) => ListTile(
              contentPadding: EdgeInsets.zero,
              leading: CircleAvatar(
                backgroundColor: parseColor(t.color),
                child: const Icon(
                  Icons.sell_rounded,
                  color: Colors.white,
                  size: 18,
                ),
              ),
              title: Text(
                store.tagName(t.id),
                style: const TextStyle(fontWeight: FontWeight.normal),
              ),
              subtitle: Text(t.color),
              onTap: () => editTag(sourceContext, t),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ValoraGlassIconButton(
                    icon: Icons.edit_rounded,
                    size: 36,
                    tooltip: tl('编辑标签'),
                    onTap: () => editTag(sourceContext, t),
                  ),
                  ValoraGlassIconButton(
                    icon: Icons.delete_outline_rounded,
                    size: 36,
                    tooltip: tl('删除标签'),
                    onTap: () => confirmDeleteTag(context, t),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

Future<void> confirmDeleteTag(BuildContext context, Tag tag) async {
  final store = context.store;
  final impact = store.tagDeleteImpact(tag.id);
  final confirmed = await showDestructiveActionSheet(
    context,
    title: tl('删除标签'),
    message: tlf('确认删除「{name}」吗？', {'name': store.tagName(tag.id)}),
    impactSummary: destructiveImpactText(impact),
    actionLabel: tr('common.delete'),
  );
  if (confirmed != true || !context.mounted) return;
  final deleted = await store.deleteTagWithUndo(tag.id);
  if (!context.mounted || !deleted) return;
  final state = context.findAncestorStateOfType<_TagManagerState>();
  state?.refreshAfterDestructiveAction();
  showUndoSnack(context, tr('delete.tagUndo'));
}

void showBackupManager(BuildContext context) =>
    _pushSettings(context, _SettingsPage.backup);

class BackupManager extends StatefulWidget {
  const BackupManager({super.key});
  @override
  State<BackupManager> createState() => _BackupManagerState();
}

class _BackupManagerState extends State<BackupManager> {
  final importCtl = TextEditingController();
  bool _showJson = false;

  @override
  void dispose() {
    importCtl.dispose();
    super.dispose();
  }

  void renameSnapshot(SnapshotRecord record) {
    final ctl = TextEditingController(text: record.label);
    showDialog(
      context: context,
      builder: (d) => AlertDialog(
        title: Text(tl('重命名快照')),
        content: TextField(
          controller: ctl,
          autofocus: true,
          decoration: InputDecoration(labelText: tl('快照名称')),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(d),
            child: Text(tr('common.cancel')),
          ),
          FilledButton(
            onPressed: () async {
              await context.store.renameSnapshot(record.id, ctl.text);
              if (!context.mounted) return;
              Navigator.pop(d);
              setState(() {});
            },
            child: Text(tr('common.save')),
          ),
        ],
      ),
    );
  }

  Future<void> confirmDeleteSnapshot(SnapshotRecord record) async {
    final store = context.store;
    final confirmed = await showDestructiveActionSheet(
      context,
      title: tl('删除快照'),
      message: tlf('确定删除「{label}」吗？这个操作不会影响当前资产数据。', {'label': record.label}),
      impactSummary: destructiveImpactText(
        store.snapshotDeleteImpact(record.id),
      ),
      actionLabel: tr('common.delete'),
    );
    if (confirmed != true || !mounted) return;
    final deleted = await store.deleteSnapshotWithUndo(record.id);
    if (!mounted || !deleted) return;
    setState(() {});
    showUndoSnack(context, tr('delete.snapshotUndo'));
  }

  Future<void> restoreSnapshot(SnapshotRecord record) async {
    final ok = await context.store.restoreSnapshot(record);
    if (!mounted) return;
    showNativeSnack(context, ok ? tl('已恢复快照') : tl('快照损坏'));
    if (ok) Navigator.pop(context);
  }

  Future<void> previewSnapshot(SnapshotRecord record) async {
    final store = context.store;
    final preview = store.snapshotPreview(record);
    final restore = await showModalBottomSheet<bool>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      backgroundColor: valoraUseSceneLiquidGlass(context)
          ? Colors.transparent
          : null,
      sheetAnimationStyle: _valoraSheetAnimationStyle(context),
      builder: (sheetContext) => ValoraGlassSheetSurface(
        radius: 28,
        child: Semantics(
          container: true,
          scopesRoute: true,
          label: tr('destructive.snapshotPreview'),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 20, 18, 18),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  tr('destructive.snapshotPreview'),
                  style: const TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.normal,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  record.label,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: kMuted),
                ),
                const SizedBox(height: 16),
                if (!preview.isValid)
                  Text(
                    tr('destructive.snapshotInvalid'),
                    style: const TextStyle(color: kMuted),
                  )
                else
                  Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      _previewPill(
                        context,
                        tr('compose.asset'),
                        preview.assets,
                      ),
                      _previewPill(context, tr('compose.wish'), preview.wishes),
                      _previewPill(
                        context,
                        tr('compose.category'),
                        preview.categories,
                      ),
                      _previewPill(context, tr('compose.tags'), preview.tags),
                      _previewPill(
                        context,
                        tr('home.valueRecovery'),
                        preview.recoveryRecords,
                      ),
                    ],
                  ),
                const SizedBox(height: 18),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => Navigator.pop(sheetContext, false),
                        child: Text(tr('common.cancel')),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: FilledButton(
                        onPressed: preview.isValid
                            ? () => Navigator.pop(sheetContext, true)
                            : null,
                        child: Text(tl('恢复快照')),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
    if (restore == true && mounted) await restoreSnapshot(record);
  }

  Widget _previewPill(BuildContext context, String label, int count) => Chip(
    chipAnimationStyle: _ValoraMotion.chipStyle(context),
    label: Text('$label $count'),
    visualDensity: VisualDensity.compact,
  );

  @override
  Widget build(BuildContext context) {
    final store = context.store;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SettingsSection(
          children: [
            SettingRow(
              icon: Icons.archive_rounded,
              iconBg: const Color(0xFF8FD0F6),
              label: tl('分享完整资料包 ZIP'),
              showChevron: false,
              onTap: () => shareCompleteDataArchive(context),
            ),
            SettingRow(
              icon: Icons.unarchive_rounded,
              iconBg: const Color(0xFFC8EBFF),
              label: tl('从完整资料包 ZIP 恢复'),
              showChevron: false,
              onTap: () => restoreDataArchiveFromPicker(context),
            ),
          ],
        ),
        SettingsSection(
          title: tl('本机快照'),
          children: [
            SettingRow(
              icon: Icons.add_rounded,
              iconBg: const Color(0xFFD8E7FF),
              label: tl('创建快照'),
              showChevron: false,
              onTap: () async {
                await store.createSnapshot(
                  tlf('本机快照 {date}', {'date': dateText(DateTime.now())}),
                );
                if (mounted) setState(() {});
              },
            ),
            if (store.snapshots.isEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 10, 4, 12),
                child: Text(
                  tl('还没有快照。创建后可以在这里恢复、重命名或删除。'),
                  style: const TextStyle(color: kMuted),
                ),
              ),
            ...store.snapshots.map(
              (s) => ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: kBrand.withOpacity(.16),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Icon(Icons.history_rounded, color: kBrandStrong),
                ),
                title: Text(
                  s.label,
                  style: const TextStyle(fontWeight: FontWeight.normal),
                ),
                subtitle: Text(
                  '${dateText(s.createdAt)} · ${s.createdAt.hour.toString().padLeft(2, '0')}:${s.createdAt.minute.toString().padLeft(2, '0')}',
                ),
                onTap: () => previewSnapshot(s),
                trailing: PopupMenuButton<String>(
                  onSelected: (value) {
                    if (value == 'rename') renameSnapshot(s);
                    if (value == 'delete') confirmDeleteSnapshot(s);
                  },
                  itemBuilder: (_) => [
                    PopupMenuItem(value: 'rename', child: Text(tl('重命名'))),
                    PopupMenuItem(
                      value: 'delete',
                      child: Text(tr('common.delete')),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        SettingsSection(
          children: [
            Semantics(
              expanded: _showJson,
              child: SettingRow(
                icon: Icons.data_object_rounded,
                iconBg: const Color(0xFFD8E7FF),
                label: 'JSON',
                trailing: Icon(
                  _showJson
                      ? Icons.expand_less_rounded
                      : Icons.expand_more_rounded,
                  color: kMuted,
                ),
                onTap: () => setState(() => _showJson = !_showJson),
              ),
            ),
            if (_showJson) _jsonTools(store),
          ],
        ),
      ],
    );
  }

  Widget _jsonTools(AppStore store) => Padding(
    padding: const EdgeInsets.fromLTRB(4, 8, 4, 12),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          tl('推荐使用完整资料包 ZIP 迁移；JSON 只包含文字数据，不包含封面/贴纸图片。'),
          style: const TextStyle(color: kMuted),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            OutlinedButton(
              onPressed: () async {
                final json = checkedBackupJson(context, store);
                if (json == null) return;
                final result = await NativeBridge.writeClipboardResult(json);
                if (!mounted || showNativeBridgeFailure(context, result))
                  return;
                showNativeSnack(context, tl('JSON 已复制到剪贴板'));
              },
              child: Text(tl('复制 JSON')),
            ),
            OutlinedButton(
              onPressed: () async {
                final json = checkedBackupJson(context, store);
                if (json == null) return;
                final result = await NativeBridge.exportTextFileResult(
                  fileName: 'zhipu_backup_${dateStamp()}.json',
                  text: json,
                  mimeType: 'application/json',
                );
                if (!mounted || showNativeBridgeFailure(context, result))
                  return;
                showNativeSnack(
                  context,
                  result.isCancelled || result.value == null
                      ? tr('common.exportCancelled')
                      : tl('已导出到系统文件'),
                );
              },
              child: Text(tl('保存 JSON')),
            ),
            OutlinedButton(
              onPressed: () {
                final json = checkedBackupJson(context, store);
                if (json == null) return;
                NativeBridge.shareText(
                  title: tlf('{app} JSON 备份', {'app': appDisplayName(context)}),
                  text: json,
                );
              },
              child: Text(tl('分享 JSON')),
            ),
          ],
        ),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: () async {
            final result = await NativeBridge.importTextFileResult(
              mimeType: 'application/json',
            );
            if (!mounted || showNativeBridgeFailure(context, result)) return;
            if (result.value case final text?) importCtl.text = text;
          },
          icon: const Icon(Icons.file_open_rounded),
          label: Text(tl('从系统文件选择 JSON（纯数据）')),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: importCtl,
          minLines: 3,
          maxLines: 5,
          decoration: InputDecoration(labelText: tl('粘贴 JSON 后覆盖恢复（不含图片）')),
        ),
        const SizedBox(height: 8),
        ValueListenableBuilder<TextEditingValue>(
          valueListenable: importCtl,
          builder: (context, value, _) => OutlinedButton(
            onPressed: value.text.trim().isEmpty
                ? null
                : () => restoreJsonFromText(context, value.text),
            child: Text(tl('覆盖恢复')),
          ),
        ),
      ],
    ),
  );
}

Future<void> confirmReset(BuildContext context) async {
  final store = context.store;
  final confirmed = await showDestructiveActionSheet(
    context,
    title: tr('settings.clearLocalData'),
    message: tl('会删除当前资产、心愿、分类、标签和快照，保留一个完全空白的 App。'),
    impactSummary: destructiveImpactText(store.resetImpact()),
    actionLabel: tr('common.clear'),
  );
  if (confirmed != true || !context.mounted) return;
  if (store.cloudCredentialsUnavailable) {
    showNativeSnack(context, tr('store.credentialsReadFailed'));
    return;
  }
  mediumHaptic();
  bool cleared;
  try {
    cleared = await store.clearAllAndSeedWithUndo();
  } on StateError catch (error) {
    if (context.mounted) showNativeSnack(context, error.message.toString());
    return;
  } catch (_) {
    if (context.mounted) showNativeSnack(context, tr('store.localWriteFailed'));
    return;
  }
  if (!context.mounted || !cleared) return;
  showUndoSnack(context, tr('delete.resetUndo'));
}

class TutorialTargetAnchor extends StatefulWidget {
  final String id;
  final Widget child;
  const TutorialTargetAnchor({
    super.key,
    required this.id,
    required this.child,
  });

  @override
  State<TutorialTargetAnchor> createState() => _TutorialTargetAnchorState();
}

class _TutorialTargetAnchorState extends State<TutorialTargetAnchor> {
  final Object _token = Object();

  @override
  void initState() {
    super.initState();
    _scheduleRegister();
  }

  @override
  void didUpdateWidget(covariant TutorialTargetAnchor oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.id != widget.id) {
      _TutorialTargetRegistry.unregister(oldWidget.id, _token);
    }
    _scheduleRegister();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _scheduleRegister();
  }

  void _scheduleRegister() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _TutorialTargetRegistry.register(widget.id, _token, context);
    });
  }

  @override
  void dispose() {
    _TutorialTargetRegistry.unregister(widget.id, _token);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    _scheduleRegister();
    return widget.child;
  }
}

class _TutorialTargetEntry {
  final Object token;
  final BuildContext context;
  final int seq;
  const _TutorialTargetEntry({
    required this.token,
    required this.context,
    required this.seq,
  });
}

class _TutorialTargetRegistry {
  static final Map<String, List<_TutorialTargetEntry>> _entries =
      <String, List<_TutorialTargetEntry>>{};
  static final ValueNotifier<int> revision = ValueNotifier<int>(0);
  static int _seq = 0;

  static void register(String id, Object token, BuildContext context) {
    final list = _entries.putIfAbsent(id, () => <_TutorialTargetEntry>[]);
    final existing = list.indexWhere((e) => identical(e.token, token));
    final entry = _TutorialTargetEntry(
      token: token,
      context: context,
      seq: ++_seq,
    );
    if (existing >= 0) {
      list[existing] = entry;
    } else {
      list.add(entry);
    }
    revision.value++;
  }

  static void unregister(String id, Object token) {
    final list = _entries[id];
    if (list == null) return;
    list.removeWhere((e) => identical(e.token, token));
    if (list.isEmpty) _entries.remove(id);
    revision.value++;
  }

  static _TutorialTargetEntry? _latestVisibleEntry(String id, Size screenSize) {
    final list = _entries[id];
    if (list == null || list.isEmpty) return null;
    final screen = Offset.zero & screenSize;
    final sorted = [...list]..sort((a, b) => b.seq.compareTo(a.seq));
    for (final entry in sorted) {
      final render = entry.context.findRenderObject();
      if (render is! RenderBox ||
          !render.attached ||
          !render.hasSize ||
          render.size.isEmpty)
        continue;
      final topLeft = render.localToGlobal(Offset.zero);
      final rect = topLeft & render.size;
      if (rect.overlaps(screen.inflate(80))) return entry;
    }
    for (final entry in sorted) {
      final render = entry.context.findRenderObject();
      if (render is RenderBox &&
          render.attached &&
          render.hasSize &&
          !render.size.isEmpty)
        return entry;
    }
    return null;
  }

  static Rect? rectFor(String id, Size screenSize) {
    final entry = _latestVisibleEntry(id, screenSize);
    if (entry == null) return null;
    final render = entry.context.findRenderObject();
    if (render is! RenderBox ||
        !render.attached ||
        !render.hasSize ||
        render.size.isEmpty)
      return null;
    return render.localToGlobal(Offset.zero) & render.size;
  }

  static Future<void> ensureVisible(String id, Size screenSize) async {
    final entry = _latestVisibleEntry(id, screenSize);
    if (entry == null) return;
    final render = entry.context.findRenderObject();
    if (render is! RenderBox || !render.attached) return;
    await Scrollable.ensureVisible(
      entry.context,
      duration: _ValoraMotion.spatial(entry.context, _ValoraMotion.layout),
      curve: _ValoraMotion.ease,
      alignment: .28,
      alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
    );
  }
}

class _TutorialStepData {
  final String title;
  final String subtitle;
  final String hint;
  final IconData icon;
  final Color color;
  final int tabIndex;
  final String targetId;
  const _TutorialStepData({
    required this.title,
    required this.subtitle,
    required this.hint,
    required this.icon,
    required this.color,
    required this.targetId,
    this.tabIndex = 0,
  });
}

class _OnboardingOverlayRequest {
  final bool markSeen;
  final Completer<void> completer;
  _OnboardingOverlayRequest({required this.markSeen, required this.completer});
}

final ValueNotifier<_OnboardingOverlayRequest?> _onboardingOverlayRequest =
    ValueNotifier<_OnboardingOverlayRequest?>(null);

Future<void> showOnboardingTutorial(
  BuildContext context, {
  bool markSeen = true,
}) {
  final completer = Completer<void>();
  _onboardingOverlayRequest.value = _OnboardingOverlayRequest(
    markSeen: markSeen,
    completer: completer,
  );
  return completer.future;
}

class _MeasuredTutorialOverlay extends StatelessWidget {
  final _TutorialStepData step;
  final int index;
  final int total;
  final VoidCallback? onPrevious;
  final VoidCallback onNext;
  final VoidCallback onSkip;
  const _MeasuredTutorialOverlay({
    required this.step,
    required this.index,
    required this.total,
    required this.onPrevious,
    required this.onNext,
    required this.onSkip,
  });

  Rect _fallbackRect(Size size, EdgeInsets safe) {
    final top = safe.top + 90;
    return Rect.fromLTWH(
      22,
      top,
      size.width - 44,
      math.min(170.0, size.height * .26),
    );
  }

  Rect _targetRect(Size size, EdgeInsets safe) {
    final screen = Offset.zero & size;
    final measured = _TutorialTargetRegistry.rectFor(step.targetId, size);
    if (measured == null || !measured.overlaps(screen.inflate(36))) {
      return _fallbackRect(size, safe);
    }
    final insetScreen = Rect.fromLTWH(
      8,
      safe.top + 6,
      math.max(1.0, size.width - 16),
      math.max(1.0, size.height - safe.top - safe.bottom - 12),
    );
    final clipped = measured.intersect(insetScreen);
    if (clipped.width < 12 || clipped.height < 12)
      return _fallbackRect(size, safe);
    return clipped.inflate(7);
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: _TutorialTargetRegistry.revision,
      builder: (context, _, __) {
        final size = MediaQuery.sizeOf(context);
        final safe = MediaQuery.paddingOf(context);
        final target = _targetRect(size, safe);
        final bubbleHeight = math.min(286.0, size.height * .40);
        final belowTop = target.bottom + 18;
        final canPlaceBelow =
            belowTop + bubbleHeight < size.height - safe.bottom - 12;
        final bubbleTop = canPlaceBelow
            ? belowTop
            : math
                  .max(safe.top + 16, target.top - bubbleHeight - 18)
                  .toDouble();
        final bubbleBottomMode =
            !canPlaceBelow && target.top - bubbleHeight - 18 < safe.top + 16;
        final finalBubbleTop = bubbleBottomMode
            ? size.height - safe.bottom - bubbleHeight - 14
            : bubbleTop;
        final geometry = (target: target, bubbleTop: finalBubbleTop);
        final duration = _ValoraMotion.spatial(context, _ValoraMotion.layout);
        return Positioned.fill(
          child: Material(
            color: Colors.transparent,
            child: TweenAnimationBuilder<_TutorialGeometry>(
              tween: _TutorialGeometryTween(geometry),
              duration: duration,
              curve: _ValoraMotion.ease,
              child: _TutorialBubble(
                step: step,
                index: index,
                total: total,
                onPrevious: onPrevious,
                onNext: onNext,
                onSkip: onSkip,
              ),
              builder: (context, interpolated, child) {
                final drawn = duration == Duration.zero
                    ? geometry
                    : interpolated;
                return Stack(
                  children: [
                    Positioned.fill(
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () {},
                        child: CustomPaint(
                          painter: _TutorialScrimPainter(
                            target: drawn.target,
                            bubbleTop: drawn.bubbleTop,
                            color: Colors.black.withOpacity(
                              context.isDark ? .60 : .52,
                            ),
                            borderColor: step.color,
                          ),
                        ),
                      ),
                    ),
                    Positioned.fromRect(
                      rect: drawn.target,
                      child: IgnorePointer(
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(24),
                            border: Border.all(
                              color: step.color.withOpacity(.96),
                              width: 2,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: step.color.withOpacity(.30),
                                blurRadius: 30,
                                spreadRadius: 4,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    Positioned(
                      left: 18,
                      right: 18,
                      top: drawn.bubbleTop,
                      child: child!,
                    ),
                  ],
                );
              },
            ),
          ),
        );
      },
    );
  }
}

typedef _TutorialGeometry = ({Rect target, double bubbleTop});

class _TutorialGeometryTween extends Tween<_TutorialGeometry> {
  _TutorialGeometryTween(_TutorialGeometry geometry) : super(end: geometry);

  @override
  _TutorialGeometry lerp(double t) => (
    target: Rect.lerp(begin!.target, end!.target, t)!,
    bubbleTop: lerpDouble(begin!.bubbleTop, end!.bubbleTop, t)!,
  );
}

class _TutorialScrimPainter extends CustomPainter {
  final Rect target;
  final double bubbleTop;
  final Color color;
  final Color borderColor;
  const _TutorialScrimPainter({
    required this.target,
    required this.bubbleTop,
    required this.color,
    required this.borderColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final full = Path()..addRect(Offset.zero & size);
    final hole = Path()
      ..addRRect(RRect.fromRectAndRadius(target, const Radius.circular(24)));
    final overlay = Path.combine(PathOperation.difference, full, hole);
    canvas.drawPath(overlay, Paint()..color = color);

    final targetCenter = target.center;
    final bubbleCenterY = bubbleTop + 18;
    final lineEnd = Offset(size.width / 2, bubbleCenterY);
    final paint = Paint()
      ..color = borderColor.withOpacity(.78)
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    final start = targetCenter.dy < bubbleTop
        ? Offset(targetCenter.dx, target.bottom + 3)
        : Offset(targetCenter.dx, target.top - 3);
    canvas.drawLine(start, lineEnd, paint);
    canvas.drawCircle(
      start,
      4.2,
      Paint()..color = borderColor.withOpacity(.95),
    );
  }

  @override
  bool shouldRepaint(covariant _TutorialScrimPainter oldDelegate) {
    return oldDelegate.target != target ||
        oldDelegate.color != color ||
        oldDelegate.borderColor != borderColor ||
        oldDelegate.bubbleTop != bubbleTop;
  }
}

class _TutorialBubble extends StatelessWidget {
  final _TutorialStepData step;
  final int index;
  final int total;
  final VoidCallback? onPrevious;
  final VoidCallback onNext;
  final VoidCallback onSkip;
  const _TutorialBubble({
    required this.step,
    required this.index,
    required this.total,
    required this.onPrevious,
    required this.onNext,
    required this.onSkip,
  });

  @override
  Widget build(BuildContext context) {
    final dark = context.isDark;
    final isLast = index >= total - 1;
    final glass = valoraUseSceneLiquidGlass(context);
    final media = MediaQuery.of(context);
    final maxBubbleHeight = math.min(
      372.0,
      media.size.height - media.padding.top - media.padding.bottom - 36,
    );
    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: math.max(220.0, maxBubbleHeight)),
      child: ValoraGlassBackdrop(
        radius: 28,
        blur: 18,
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          child: Container(
            padding: const EdgeInsets.fromLTRB(16, 15, 16, 14),
            decoration: BoxDecoration(
              color: dark
                  ? kCardDark.withOpacity(glass ? .78 : .92)
                  : Colors.white.withOpacity(glass ? .78 : .94),
              borderRadius: BorderRadius.circular(28),
              border: Border.all(
                color: dark
                    ? Colors.white.withOpacity(.10)
                    : Colors.white.withOpacity(.75),
              ),
              boxShadow: [softShadow(context)],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: step.color.withOpacity(dark ? .22 : .28),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Icon(
                        step.icon,
                        color: dark ? Colors.white.withOpacity(.92) : kBrandInk,
                        size: 23,
                      ),
                    ),
                    const SizedBox(width: 11),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            tlf('第 {index} / {total} 步', {
                              'index': '${index + 1}',
                              'total': '$total',
                            }),
                            style: const TextStyle(
                              color: kMuted,
                              fontSize: 12,
                              height: 1.1,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            tl(step.title),
                            style: TextStyle(
                              fontSize: 18,
                              height: 1.12,
                              fontWeight: FontWeight.normal,
                              letterSpacing: -.25,
                              color: dark
                                  ? Colors.white.withOpacity(.94)
                                  : kText,
                            ),
                          ),
                        ],
                      ),
                    ),
                    TextButton(onPressed: onSkip, child: Text(tl('跳过'))),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  tl(step.subtitle),
                  style: TextStyle(
                    color: dark
                        ? Colors.white.withOpacity(.79)
                        : kText.withOpacity(.77),
                    fontSize: 13.2,
                    height: 1.45,
                    fontWeight: FontWeight.normal,
                  ),
                ),
                const SizedBox(height: 8),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: step.color.withOpacity(dark ? .13 : .15),
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Text(
                    tl(step.hint),
                    style: TextStyle(
                      color: dark
                          ? Colors.white.withOpacity(.79)
                          : const Color(0xFF315168),
                      fontSize: 12.2,
                      height: 1.42,
                    ),
                  ),
                ),
                const SizedBox(height: 13),
                Row(
                  children: List.generate(total, (i) {
                    final active = i == index;
                    return Expanded(
                      child: AnimatedContainer(
                        duration: valoraMotionDuration(
                          context,
                          _ValoraMotion.control,
                        ),
                        curve: _ValoraMotion.ease,
                        height: 4,
                        margin: const EdgeInsets.symmetric(horizontal: 2),
                        decoration: BoxDecoration(
                          color: active
                              ? step.color
                              : (dark
                                    ? Colors.white12
                                    : const Color(0xFFE7EEF5)),
                          borderRadius: BorderRadius.circular(999),
                        ),
                      ),
                    );
                  }),
                ),
                const SizedBox(height: 13),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: onPrevious,
                        icon: const Icon(Icons.chevron_left_rounded),
                        label: Text(tl('上一步')),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: onNext,
                        icon: Icon(
                          isLast
                              ? Icons.check_rounded
                              : Icons.chevron_right_rounded,
                        ),
                        label: Text(isLast ? tl('完成教程') : tl('下一步')),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
