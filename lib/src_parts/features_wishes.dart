part of '../main.dart';

class _FormDisclosure extends StatefulWidget {
  final IconData icon;
  final String label, summary;
  final Widget child;
  const _FormDisclosure({
    required this.icon,
    required this.label,
    this.summary = '',
    required this.child,
  });
  @override
  State<_FormDisclosure> createState() => _FormDisclosureState();
}

class _FormDisclosureState extends State<_FormDisclosure> {
  bool open = false;
  @override
  Widget build(BuildContext context) {
    final duration = _ValoraMotion.spatial(context, _ValoraMotion.layout);
    return Column(
      children: [
        Semantics(
          expanded: open,
          child: FormLine(
            icon: widget.icon,
            label: widget.label,
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (widget.summary.isNotEmpty)
                  Flexible(
                    child: Text(
                      widget.summary,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: kMuted, fontSize: 13),
                    ),
                  ),
                AnimatedRotation(
                  turns: open ? .5 : 0,
                  duration: duration,
                  curve: _ValoraMotion.elastic,
                  child: const Icon(
                    Icons.expand_more_rounded,
                    color: kMuted,
                    size: 20,
                  ),
                ),
              ],
            ),
            onTap: () => setState(() => open = !open),
          ),
        ),
        if (duration == Duration.zero) ...[
          if (open) widget.child,
        ] else
          AnimatedSize(
            alignment: Alignment.topCenter,
            duration: duration,
            curve: _ValoraMotion.spring,
            child: open ? widget.child : const SizedBox(width: double.infinity),
          ),
      ],
    );
  }
}

class ComposePage extends StatefulWidget {
  final ComposeTab initialTab;
  final String? initialName;
  final String? initialIcon;
  final ValoraMotionTag? entryMotionTag;
  const ComposePage({
    super.key,
    required this.initialTab,
    this.initialName,
    this.initialIcon,
    this.entryMotionTag,
  });
  @override
  State<ComposePage> createState() => _ComposePageState();
}

class _ComposePageState extends State<ComposePage> {
  final formKey = GlobalKey<FormState>();
  late ComposeTab tab;
  late final TextEditingController name;
  late final TextEditingController icon;
  late final TextEditingController price;
  late final TextEditingController purchaseDate;
  Set<String> tagNames = {};
  late final TextEditingController targetDaily;
  late final TextEditingController targetDate;
  late final TextEditingController targetCustomDays;
  late final TextEditingController expiresAt;
  late final TextEditingController note;
  String? categoryId;
  AssetValueMode valueMode = AssetValueMode.priced;
  TargetMode targetMode = TargetMode.none;
  bool includeInTotal = true;
  bool includeInDailyCost = true;
  AssetStatus selectedStatus = AssetStatus.serving;
  String customStatus = '';
  bool reminder = false;
  bool _saving = false;
  final List<AddonItem> addons = [];
  AddonFolderSize folderSize = AddonFolderSize.standard;

  @override
  void initState() {
    super.initState();
    tab = widget.initialTab;
    name = TextEditingController(text: widget.initialName ?? '');
    icon = TextEditingController(text: widget.initialIcon?.trim() ?? '');
    price = TextEditingController();
    purchaseDate = TextEditingController(text: dateText(DateTime.now()));
    targetDaily = TextEditingController();
    targetDate = TextEditingController();
    targetCustomDays = TextEditingController();
    expiresAt = TextEditingController();
    note = TextEditingController();
  }

  @override
  void dispose() {
    for (final c in [
      name,
      icon,
      price,
      purchaseDate,
      targetDaily,
      targetDate,
      targetCustomDays,
      expiresAt,
      note,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final assetMode = tab == ComposeTab.asset;
    final priceless = assetMode && valueMode == AssetValueMode.priceless;
    final visibleStatus = priceless && selectedStatus == AssetStatus.sold
        ? AssetStatus.serving
        : selectedStatus;
    final visibleTarget = priceless && targetMode == TargetMode.daily
        ? TargetMode.none
        : targetMode;

    final pageBody = SafeArea(
      bottom: false,
      child: Form(
        key: formKey,
        child: ListView(
          physics: const BouncingScrollPhysics(
            parent: AlwaysScrollableScrollPhysics(),
          ),
          padding: const EdgeInsets.fromLTRB(kPagePad, 16, kPagePad, 16),
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 54),
              child: Center(
                child: ValoraSharedSurface(
                  tag: widget.entryMotionTag ?? _quickAddMotionTag,
                  enabled: widget.entryMotionTag != null,
                  destination: true,
                  child: ComposeSegmentedTabs(
                    value: tab,
                    onChanged: (v) {
                      if (_saving) return;
                      tapHaptic();
                      setState(() => tab = v);
                    },
                  ),
                ),
              ),
            ),
            const SizedBox(height: 14),
            SoftFormCard(
              child: Column(
                children: [
                  Row(
                    children: [
                      SizedBox(
                        width: 78,
                        height: 72,
                        child: FittedBox(
                          child: Center(
                            child: EditableIconPreview(
                              controller: icon,
                              fallbackIcon: assetMode ? '📦' : '✨',
                              onChanged: () => setState(() {}),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextFormField(
                          controller: name,
                          textAlign: TextAlign.start,
                          validator: (v) => v == null || v.trim().isEmpty
                              ? tr('compose.nameRequired')
                              : null,
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.normal,
                          ),
                          decoration: InputDecoration(
                            labelText: tr(
                              assetMode ? 'editor.assetName' : 'wish.name',
                            ),
                            hintText: assetMode
                                ? tr('compose.assetNameHint')
                                : tr('compose.wishNameHint'),
                            hintStyle: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.normal,
                              color: kMuted.withValues(alpha: .8),
                            ),
                            filled: false,
                            border: InputBorder.none,
                            enabledBorder: InputBorder.none,
                            focusedBorder: InputBorder.none,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const Divider(height: 18),
                  FormLine(
                    icon: priceless
                        ? Icons.all_inclusive_rounded
                        : Icons.currency_yen_rounded,
                    label: priceless
                        ? tr('compose.value')
                        : assetMode
                        ? tr('compose.price')
                        : tr('compose.expectedPrice'),
                    trailing: SizedBox(
                      width: priceless ? 72 : 140,
                      child: priceless
                          ? const Text(
                              '∞',
                              textAlign: TextAlign.right,
                              style: TextStyle(
                                fontSize: 25,
                                fontWeight: FontWeight.normal,
                              ),
                            )
                          : TextFormField(
                              controller: price,
                              textAlign: TextAlign.right,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                              validator: (v) => v == null || v.trim().isEmpty
                                  ? tr('compose.required')
                                  : (parseUserDouble(v)?.isFinite ?? false)
                                  ? null
                                  : tr('common.invalidNumber'),
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.normal,
                              ),
                              decoration: const InputDecoration(
                                hintText: '0',
                                border: InputBorder.none,
                                enabledBorder: InputBorder.none,
                                focusedBorder: InputBorder.none,
                                filled: false,
                              ),
                            ),
                    ),
                  ),
                  if (assetMode)
                    FormLine(
                      icon: Icons.calendar_month_rounded,
                      label: priceless
                          ? tr('compose.recordDate')
                          : tr('compose.purchaseDate'),
                      trailing: _PlainRightText(purchaseDate.text),
                      onTap: () => pickDate(purchaseDate),
                    ),
                  _ValoraContentSwitcher(
                    resize: true,
                    child: assetMode
                        ? SmartAssetImportBar(
                            key: const ValueKey('compose.import.active'),
                            onScanBarcode: scanBarcodeIntoForm,
                            onOcrReceipt: ocrReceiptIntoForm,
                          )
                        : const SizedBox.shrink(
                            key: ValueKey('compose.import.hidden'),
                          ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            SoftFormCard(
              child: Column(
                children: [
                  if (assetMode) ...[
                    _AssetValueModeField(
                      value: valueMode,
                      onChanged: (mode) {
                        if (mounted) setState(() => valueMode = mode);
                      },
                    ),
                  ],
                  _RecordCategoryField(
                    value: categoryId,
                    recordName: name,
                    onChanged: (id) {
                      if (mounted) setState(() => categoryId = id);
                    },
                  ),
                  _RecordTagsField(
                    names: tagNames,
                    onChanged: (next) {
                      if (mounted) setState(() => tagNames = next);
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            SoftFormCard(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              child: Column(
                children: [
                  if (assetMode)
                    _FormDisclosure(
                      icon: Icons.track_changes_rounded,
                      label: tr('editor.targetsAndReminders'),
                      summary: visibleTarget == TargetMode.none
                          ? expiresAt.text
                          : visibleTarget.localizedLabel,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _TargetModeSwitch(
                            value: visibleTarget,
                            modes: priceless
                                ? const [
                                    TargetMode.none,
                                    TargetMode.date,
                                    TargetMode.custom,
                                  ]
                                : TargetMode.values,
                            onChanged: (mode) {
                              selectionHaptic();
                              setState(() => targetMode = mode);
                            },
                          ),
                          _ValoraContentSwitcher(
                            resize: true,
                            child: KeyedSubtree(
                              key: ValueKey(visibleTarget.name),
                              child: _buildTargetModeFields(
                                visibleTarget,
                                priceless: priceless,
                              ),
                            ),
                          ),
                          FormLine(
                            icon: Icons.hourglass_empty_rounded,
                            label: tr('compose.expiryTime'),
                            trailing: _PlainRightText(
                              expiresAt.text.trim().isEmpty
                                  ? tr('common.unset')
                                  : expiresAt.text,
                            ),
                            onTap: () => pickDate(expiresAt),
                          ),
                          SwitchListTile(
                            dense: true,
                            visualDensity: VisualDensity.compact,
                            contentPadding: EdgeInsets.zero,
                            value: reminder,
                            onChanged: (v) {
                              tapHaptic();
                              setState(() => reminder = v);
                            },
                            title: Text(
                              tr('compose.expiryReminder'),
                              style: const TextStyle(
                                fontWeight: FontWeight.normal,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  if (!priceless)
                    _FormDisclosure(
                      icon: Icons.inventory_2_outlined,
                      label: tr('compose.addons'),
                      summary: addons.isEmpty ? '' : '${addons.length}',
                      child: Column(
                        children: [
                          if (assetMode && addons.isNotEmpty)
                            _FolderSelector(
                              value: folderSize,
                              onChanged: (v) => setState(() => folderSize = v),
                            ),
                          AddonListEditor(
                            addons: addons,
                            parentDate:
                                parseUserDateOrNull(purchaseDate.text) ??
                                DateTime.now(),
                            emptyText: tr('editor.addonHint'),
                            compact: true,
                            onAdd: addAddon,
                            onEdit: editAddonAt,
                            onDelete: (index) =>
                                setState(() => addons.removeAt(index)),
                            onReorder: (oldIndex, newIndex) {
                              setState(() {
                                if (newIndex > oldIndex) newIndex -= 1;
                                final item = addons.removeAt(oldIndex);
                                addons.insert(newIndex, item);
                              });
                            },
                          ),
                        ],
                      ),
                    ),
                  if (assetMode)
                    _FormDisclosure(
                      icon: Icons.tune_rounded,
                      label: tr('editor.status'),
                      summary: customStatus.isEmpty
                          ? visibleStatus.localizedLabel
                          : customStatus,
                      child: Column(
                        children: [
                          if (priceless)
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 8),
                              child: Text(
                                tr('compose.pricelessHint'),
                                style: const TextStyle(
                                  color: kMuted,
                                  height: 1.35,
                                ),
                              ),
                            )
                          else ...[
                            SwitchListTile(
                              dense: true,
                              visualDensity: VisualDensity.compact,
                              contentPadding: EdgeInsets.zero,
                              value: !includeInTotal,
                              onChanged: (v) {
                                tapHaptic();
                                setState(() => includeInTotal = !v);
                              },
                              title: Text(
                                tr('compose.excludeFromTotal'),
                                style: const TextStyle(
                                  fontWeight: FontWeight.normal,
                                ),
                              ),
                            ),
                            SwitchListTile(
                              dense: true,
                              visualDensity: VisualDensity.compact,
                              contentPadding: EdgeInsets.zero,
                              value: !includeInDailyCost,
                              onChanged: (v) {
                                tapHaptic();
                                setState(() => includeInDailyCost = !v);
                              },
                              title: Text(
                                tr('compose.excludeFromDaily'),
                                style: const TextStyle(
                                  fontWeight: FontWeight.normal,
                                ),
                              ),
                            ),
                          ],
                          _StatusPicker(
                            status: visibleStatus,
                            name: customStatus,
                            priceless: priceless,
                            onChanged: (choice) => setState(() {
                              selectedStatus = choice.status;
                              customStatus = choice.name;
                            }),
                          ),
                        ],
                      ),
                    ),
                  _FormDisclosure(
                    icon: Icons.sticky_note_2_outlined,
                    label: tr('compose.note'),
                    child: TextField(
                      controller: note,
                      minLines: 3,
                      maxLines: 5,
                      maxLength: 200,
                      decoration: InputDecoration(
                        hintText: tr('compose.noteHint'),
                        filled: false,
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );

    return _RecordFormScaffold(
      body: pageBody,
      saveLabel: tr('common.save'),
      onSave: save,
      quickEntry: true,
    );
  }

  Widget _buildTargetModeFields(TargetMode mode, {required bool priceless}) {
    switch (mode) {
      case TargetMode.none:
        return Padding(
          padding: const EdgeInsets.only(top: 10),
          child: Text(
            priceless
                ? tr('compose.noGoalHintPriceless')
                : tr('compose.noGoalHintNormal'),
            style: const TextStyle(color: kMuted, fontSize: 12.5, height: 1.35),
          ),
        );
      case TargetMode.daily:
        return Padding(
          padding: const EdgeInsets.only(top: 12),
          child: AppField(
            controller: targetDaily,
            label: tr('compose.targetDailyCost'),
            number: true,
          ),
        );
      case TargetMode.date:
        return Padding(
          padding: const EdgeInsets.only(top: 12),
          child: DateFormField(
            controller: targetDate,
            label: tr('compose.targetDate'),
            onChanged: () => setState(() {}),
          ),
        );
      case TargetMode.custom:
        return Padding(
          padding: const EdgeInsets.only(top: 12),
          child: AppField(
            controller: targetCustomDays,
            label: tr('compose.targetDays'),
            number: true,
          ),
        );
    }
  }

  Future<void> scanBarcodeIntoForm() async {
    final applied = await _importBarcode(
      context,
      name: name,
      note: note,
      tags: tagNames,
    );
    if (mounted && applied) setState(() {});
  }

  Future<void> ocrReceiptIntoForm() async {
    final applied = await _importReceipt(
      context,
      name: name,
      price: price,
      date: purchaseDate,
      note: note,
      tags: tagNames,
      suggestToday: true,
    );
    if (mounted && applied) setState(() {});
  }

  void pickDate(TextEditingController controller) async {
    await pickAndroidOfficialDate(
      context,
      controller,
      onChanged: () => setState(() {}),
    );
  }

  void addAddon() => editAddonAt(null);

  Future<void> editAddonAt(int? index) async {
    final existing = index == null ? null : addons[index];
    final result = await showAddonEditorDialog(
      context,
      existing: existing,
      parentDate: parseUserDateOrNull(purchaseDate.text) ?? DateTime.now(),
      enforceParentDate: tab == ComposeTab.asset,
    );
    if (!mounted || result == null) return;
    setState(() {
      if (result.kind == AddonEditorResultKind.deleted && index != null) {
        addons.removeAt(index);
      } else if (result.item != null) {
        if (index == null) {
          addons.add(result.item!);
        } else {
          addons[index] = result.item!;
        }
      }
    });
  }

  Future<void> save() async {
    if (_saving) return;
    _saving = true;
    try {
      if (!(formKey.currentState?.validate() ?? false)) return;
      final pricelessAsset =
          tab == ComposeTab.asset && valueMode == AssetValueMode.priceless;
      final parsedPurchaseDate = parseUserDateOrNull(purchaseDate.text);
      final parsedExpiresAt = parseUserDateOrNull(expiresAt.text);
      final parsedTargetDate = parseUserDateOrNull(targetDate.text);
      final parsedTargetCustomDays = targetCustomDays.text.trim().isEmpty
          ? null
          : asInt(targetCustomDays.text);
      if (tab == ComposeTab.asset && parsedPurchaseDate == null) {
        showNativeSnack(
          context,
          pricelessAsset
              ? tr('compose.recordDateInvalid')
              : tr('compose.purchaseDateInvalid'),
        );
        return;
      }
      if (tab == ComposeTab.asset &&
          !pricelessAsset &&
          targetMode == TargetMode.daily &&
          (targetDaily.text.trim().isEmpty ||
              asDouble(targetDaily.text) <= 0)) {
        showNativeSnack(context, tr('compose.targetDailyCostRequired'));
        return;
      }
      if (tab == ComposeTab.asset &&
          targetMode == TargetMode.date &&
          (targetDate.text.trim().isEmpty || parsedTargetDate == null)) {
        showNativeSnack(context, tr('compose.targetDateRequired'));
        return;
      }
      if (tab == ComposeTab.asset &&
          targetMode == TargetMode.custom &&
          (parsedTargetCustomDays == null || parsedTargetCustomDays <= 0)) {
        showNativeSnack(context, tr('compose.targetCustomDaysRequired'));
        return;
      }
      final store = context.store;
      final now = DateTime.now();
      if (tab == ComposeTab.asset) {
        final status = pricelessAsset && selectedStatus == AssetStatus.sold
            ? AssetStatus.serving
            : selectedStatus;
        final item = Asset(
          id: newId('asset'),
          name: name.text.trim(),
          iconValue: icon.text.trim().isEmpty ? '📦' : icon.text.trim(),
          valueMode: valueMode,
          price: pricelessAsset ? 0 : asDouble(price.text),
          purchaseDate: parsedPurchaseDate ?? dateOnly(now),
          categoryId: categoryId,
          tagIds: const [],
          addons: pricelessAsset ? [] : List.of(addons),
          addonFolderSize: folderSize,
          note: note.text.trim(),
          status: status,
          includeInTotal: pricelessAsset ? false : includeInTotal,
          includeInDailyCost: pricelessAsset ? false : includeInDailyCost,
          customStatus: customStatus,
          retiredAt: status.usesEndDate ? DateTime.now() : null,
          soldAt: status == AssetStatus.sold ? DateTime.now() : null,
          soldPrice: null,
          targetMode: pricelessAsset && targetMode == TargetMode.daily
              ? TargetMode.none
              : targetMode,
          targetDailyCost:
              !pricelessAsset &&
                  targetMode == TargetMode.daily &&
                  targetDaily.text.trim().isNotEmpty
              ? asDouble(targetDaily.text)
              : null,
          targetDate: targetMode == TargetMode.date ? parsedTargetDate : null,
          targetCustomDays: targetMode == TargetMode.custom
              ? parsedTargetCustomDays
              : null,
          expiresAt: expiresAt.text.trim().isEmpty ? null : parsedExpiresAt,
          remindBeforeDays: reminder ? 7 : null,
          createdAt: now,
          updatedAt: now,
        );
        await store.upsertAssetWithTagNames(item, tagNames);
      } else {
        final item = Wish(
          id: newId('wish'),
          name: name.text.trim(),
          iconValue: icon.text.trim().isEmpty ? '✨' : icon.text.trim(),
          expectedPrice: asDouble(price.text),
          note: note.text.trim(),
          categoryId: categoryId,
          tagIds: const [],
          archived: false,
          convertedAt: null,
          convertedAssetId: null,
          addons: List.of(addons),
          createdAt: now,
          updatedAt: now,
        );
        await store.upsertWishWithTagNames(item, tagNames);
      }
      if (!mounted || ModalRoute.isCurrentOf(context) != true) return;
      Navigator.pop(context);
    } on DomainValidationException catch (error) {
      if (mounted) showNativeSnack(context, tr(error.firstIssue.key));
    } finally {
      _saving = false;
    }
  }
}

class _TargetModeSwitch extends StatelessWidget {
  final TargetMode value;
  final Iterable<TargetMode> modes;
  final ValueChanged<TargetMode> onChanged;
  const _TargetModeSwitch({
    required this.value,
    required this.onChanged,
    this.modes = TargetMode.values,
  });

  String _label(TargetMode mode) {
    switch (mode) {
      case TargetMode.none:
        return tr('compose.targetModeNone');
      case TargetMode.daily:
        return tr('compose.targetModeDaily');
      case TargetMode.date:
        return tr('compose.targetModeDate');
      case TargetMode.custom:
        return tr('compose.targetModeCustom');
    }
  }

  @override
  Widget build(BuildContext context) {
    final dark = context.isDark;
    final available = modes.toList(growable: false);
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: dark ? kSoftDark : const Color(0xFFF4F4F4),
        borderRadius: BorderRadius.circular(999),
      ),
      child: _ValoraSegmentHighlight(
        index: available.indexOf(value),
        count: available.length,
        decoration: BoxDecoration(
          color: dark ? Colors.white.withOpacity(.12) : Colors.white,
          borderRadius: BorderRadius.circular(999),
          boxShadow: dark
              ? null
              : [
                  BoxShadow(
                    color: Colors.black.withOpacity(.055),
                    blurRadius: 12,
                    offset: const Offset(0, 5),
                  ),
                ],
        ),
        child: Row(
          children: available.map((mode) {
            final active = value == mode;
            return Expanded(
              child: Semantics(
                button: true,
                selected: active,
                onTap: () => onChanged(mode),
                child: InkWell(
                  excludeFromSemantics: true,
                  borderRadius: BorderRadius.circular(999),
                  onTap: () => onChanged(mode),
                  child: Container(
                    constraints: const BoxConstraints(
                      minHeight: kValoraMinimumTouchTarget,
                    ),
                    alignment: Alignment.center,
                    padding: const EdgeInsets.symmetric(
                      vertical: 10,
                      horizontal: 2,
                    ),
                    child: AnimatedDefaultTextStyle(
                      duration: valoraMotionDuration(
                        context,
                        _ValoraMotion.control,
                      ),
                      curve: _ValoraMotion.ease,
                      style: DefaultTextStyle.of(context).style.copyWith(
                        fontSize: 13.2,
                        height: 1.1,
                        fontWeight: FontWeight.normal,
                        color: active
                            ? (dark ? Colors.white.withOpacity(.95) : kText)
                            : kMuted,
                      ),
                      child: Text(
                        _label(mode),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                ),
              ),
            );
          }).toList(),
        ),
      ),
    );
  }
}

class _PlainRightText extends StatelessWidget {
  final String text;
  const _PlainRightText(this.text);
  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 210),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          Flexible(
            child: Text(
              text,
              textAlign: TextAlign.right,
              maxLines: 2,
              overflow: TextOverflow.visible,
              style: TextStyle(
                fontSize: 15,
                height: 1.18,
                fontWeight: FontWeight.normal,
                color: context.isDark ? Colors.white : kText,
              ),
            ),
          ),
          const SizedBox(width: 2),
          const Icon(Icons.chevron_right_rounded, color: kMuted),
        ],
      ),
    );
  }
}

class WishHomePage extends StatelessWidget {
  const WishHomePage({super.key});

  @override
  Widget build(BuildContext context) {
    final store = context.store;
    final active = store.wishes.where((w) => !w.archived).toList();
    final archived = store.wishes.where((w) => w.archived).toList();
    final list = store.wishShowArchived ? archived : active;
    final total = active.fold(0.0, (s, w) => s + w.expectedPrice);
    final header = <Widget>[
      ValoraPageTitle(tr('wish.title')),
      const SizedBox(height: 16),
      TutorialTargetAnchor(
        id: 'wish.summary',
        child: AppCard(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                tr('wish.totalValue'),
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 6),
              Text(
                money(total, store.settings),
                style: Theme.of(context).textTheme.displaySmall,
              ),
              const SizedBox(height: 8),
              Text(
                tr('wish.count').replaceAll('{n}', active.length.toString()),
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
      const SizedBox(height: 12),
      Wrap(
        runSpacing: 4,
        children: [
          FilterPill(
            label: tr('wish.active'),
            active: !store.wishShowArchived,
            onTap: () => store.setWishArchivedFilter(false),
          ),
          FilterPill(
            label: tr('wish.archived'),
            active: store.wishShowArchived,
            onTap: () => store.setWishArchivedFilter(true),
          ),
        ],
      ),
      const SizedBox(height: 12),
    ];
    return CustomScrollView(
      key: const PageStorageKey<String>('valora.wishes'),
      physics: const BouncingScrollPhysics(
        parent: AlwaysScrollableScrollPhysics(),
      ),
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(14, 16, 14, 0),
          sliver: SliverList(
            delegate: SliverChildListDelegate(
              header,
              addAutomaticKeepAlives: false,
            ),
          ),
        ),
        if (list.isEmpty)
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            sliver: SliverToBoxAdapter(
              child: EmptyStateCard(
                icon: store.wishShowArchived ? '🗂️' : '✨',
                title: tr(
                  store.wishShowArchived ? 'wish.emptyArchive' : 'wish.empty',
                ),
                subtitle: tr(
                  store.wishShowArchived
                      ? 'wish.archiveHint'
                      : 'wish.emptyHint',
                ),
                actionLabel: tr(
                  store.wishShowArchived ? 'wish.active' : 'wish.add',
                ),
                onAction: store.wishShowArchived
                    ? () => store.setWishArchivedFilter(false)
                    : () => Navigator.of(context).push(
                        softRoute(
                          const ComposePage(initialTab: ComposeTab.wish),
                        ),
                      ),
              ),
            ),
          )
        else
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            sliver: SliverList(
              delegate: SliverChildBuilderDelegate(
                (context, index) {
                  final card = WishCard(
                    key: ValueKey(list[index].id),
                    wish: list[index],
                  );
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: card,
                  );
                },
                childCount: list.length,
                addAutomaticKeepAlives: false,
              ),
            ),
          ),
        SliverToBoxAdapter(
          child: SizedBox(height: valoraPageBottomInset(context)),
        ),
      ],
    );
  }
}

class WishCard extends StatelessWidget {
  final Wish wish;
  const WishCard({super.key, required this.wish});
  @override
  Widget build(BuildContext context) {
    final store = context.store;
    return InkWell(
      borderRadius: BorderRadius.circular(24),
      onTap: () {
        lightHaptic();
        Navigator.of(context).push(
          valoraSharedRoute(
            context,
            WishEditorPage(initial: wish, sharedFromCard: true),
          ),
        );
      },
      child: AppCard(
        child: Row(
          children: [
            ValoraSharedSurface(
              tag: ValoraMotionTag('wish', wish.id),
              child: Container(
                width: 54,
                height: 54,
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  color: kBrand.withOpacity(0.18),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: valoraIconVisual(
                  context,
                  wish.iconValue,
                  emojiSize: 21,
                  borderRadius: 18,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          wish.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontWeight: FontWeight.normal,
                            fontSize: 16,
                          ),
                        ),
                      ),
                      if (wish.archived)
                        TinyTag(
                          label: tr('wish.archived'),
                          color: Colors.green,
                        ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${store.categoryIcon(wish.categoryId)} ${store.categoryName(wish.categoryId)} · ${money(wish.expectedPrice, store.settings)}',
                    style: const TextStyle(color: kMuted, fontSize: 12),
                  ),
                  if (wish.note.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text(
                      wish.note,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ],
              ),
            ),
            PopupMenuButton<String>(
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(24),
              ),
              color: Theme.of(context).brightness == Brightness.dark
                  ? kCardDark
                  : Colors.white,
              onSelected: (v) async {
                if (v == 'convert') {
                  try {
                    final assetId = await store.convertWishToAsset(wish.id);
                    if (!context.mounted) return;
                    showNativeSnack(
                      context,
                      assetId == null
                          ? tr('wish.convertFailed')
                          : tr('wish.convertedToAsset'),
                    );
                  } catch (_) {
                    if (!context.mounted) return;
                    showNativeSnack(context, tr('wish.convertFailed'));
                  }
                }
                if (v == 'archive')
                  await store.upsertWish(
                    wish.copyWith(archived: !wish.archived),
                  );
                if (v == 'delete') await confirmDeleteWish(context, wish);
              },
              itemBuilder: (_) => [
                PopupMenuItem(
                  value: 'convert',
                  child: Text(tr('wish.convertToAsset')),
                ),
                PopupMenuItem(
                  value: 'archive',
                  child: Text(
                    wish.archived ? tr('wish.restore') : tr('wish.archive'),
                  ),
                ),
                PopupMenuItem(
                  value: 'delete',
                  child: Text(tr('common.delete')),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

Future<void> confirmDeleteWish(BuildContext context, Wish wish) async {
  final store = context.store;
  final confirmed = await showDestructiveActionSheet(
    context,
    title: tl('删除心愿'),
    message: tlf('确认删除「{name}」吗？', {'name': wish.name}),
    impactSummary: destructiveImpactText(store.wishDeleteImpact(wish.id)),
    actionLabel: tr('common.delete'),
  );
  if (confirmed != true || !context.mounted) return;
  final deleted = await store.deleteWishWithUndo(wish.id);
  if (!context.mounted || !deleted) return;
  showUndoSnack(context, tr('delete.wishUndo'));
}

class WishEditorPage extends StatefulWidget {
  final Wish? initial;
  final bool sharedFromCard;
  const WishEditorPage({super.key, this.initial, this.sharedFromCard = false});
  @override
  State<WishEditorPage> createState() => _WishEditorPageState();
}

class _WishEditorPageState extends State<WishEditorPage> {
  final formKey = GlobalKey<FormState>();
  late TextEditingController name, icon, price, note;
  Set<String> tagNames = {};
  late String? categoryId;
  late bool archived;
  final List<AddonItem> addons = [];
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final item = widget.initial;
    name = TextEditingController(text: item?.name ?? '');
    icon = TextEditingController(text: item?.iconValue ?? '✨');
    price = TextEditingController(text: _decimalInputText(item?.expectedPrice));
    if (item != null) {
      final store = context.readStore;
      tagNames = {for (final id in item.tagIds) store.tagById(id)?.name ?? id};
    }
    note = TextEditingController(text: item?.note ?? '');
    categoryId = item?.categoryId;
    archived = item?.archived ?? false;
    addons.addAll(item?.addons ?? []);
  }

  @override
  void dispose() {
    for (final c in [name, icon, price, note]) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final pageBody = SafeArea(
      bottom: false,
      child: Stack(
        children: [
          Form(
            key: formKey,
            child: PageFrame(
              padding: const EdgeInsets.fromLTRB(kPagePad, 72, kPagePad, 16),
              children: [
                ValoraPageTitle(
                  widget.initial == null
                      ? tr('wish.titleNew')
                      : tr('wish.titleEdit'),
                ),
                const SizedBox(height: 12),
                Center(
                  child: ValoraSharedSurface(
                    tag: ValoraMotionTag('wish', widget.initial?.id ?? ''),
                    destination: true,
                    enabled: widget.sharedFromCard && widget.initial != null,
                    child: EditableIconPreview(
                      controller: icon,
                      onChanged: () => setState(() {}),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                SoftFormCard(
                  child: Column(
                    children: [
                      AppField(
                        controller: name,
                        label: tr('wish.name'),
                        requiredField: true,
                      ),
                      const SizedBox(height: 12),
                      AppField(
                        controller: price,
                        label: tr('wish.expectedPrice'),
                        number: true,
                        requiredField: true,
                      ),
                      const SizedBox(height: 12),
                      _RecordCategoryField(
                        value: categoryId,
                        recordName: name,
                        onChanged: (id) {
                          if (mounted) setState(() => categoryId = id);
                        },
                      ),
                      const SizedBox(height: 12),
                      _RecordTagsField(
                        names: tagNames,
                        onChanged: (next) {
                          if (mounted) setState(() => tagNames = next);
                        },
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: note,
                        minLines: 3,
                        maxLines: 5,
                        decoration: InputDecoration(
                          labelText: tr('wish.purchaseReason'),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                SoftFormCard(
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              tr('editor.addons'),
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.normal,
                              ),
                            ),
                          ),
                        ],
                      ),
                      AddonListEditor(
                        addons: addons,
                        parentDate: DateTime.now(),
                        emptyText: tr('editor.addonHint'),
                        onAdd: addAddon,
                        onEdit: editAddonAt,
                        onDelete: (index) =>
                            setState(() => addons.removeAt(index)),
                        onReorder: (oldIndex, newIndex) {
                          setState(() {
                            if (newIndex > oldIndex) newIndex -= 1;
                            final item = addons.removeAt(oldIndex);
                            addons.insert(newIndex, item);
                          });
                        },
                      ),
                      Material(
                        color: Colors.transparent,
                        child: SwitchListTile(
                          value: archived,
                          onChanged: (v) {
                            tapHaptic();
                            setState(() => archived = v);
                          },
                          title: Text(tr('wish.archive')),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          GlobalBackButton(onTap: () => Navigator.pop(context)),
        ],
      ),
    );

    return _RecordFormScaffold(
      body: pageBody,
      saveLabel: tr('wish.save'),
      onSave: saveWish,
    );
  }

  void addAddon() => editAddonAt(null);

  Future<void> editAddonAt(int? index) async {
    final existing = index == null ? null : addons[index];
    final result = await showAddonEditorDialog(
      context,
      existing: existing,
      parentDate: DateTime.now(),
      enforceParentDate: false,
    );
    if (!mounted || result == null) return;
    setState(() {
      if (result.kind == AddonEditorResultKind.deleted && index != null) {
        addons.removeAt(index);
      } else if (result.item != null) {
        if (index == null) {
          addons.add(result.item!);
        } else {
          addons[index] = result.item!;
        }
      }
    });
  }

  Future<void> saveWish() async {
    if (_saving) return;
    _saving = true;
    try {
      if (!(formKey.currentState?.validate() ?? false)) return;
      final store = context.store;
      final now = DateTime.now();
      final item = Wish(
        id: widget.initial?.id ?? newId('wish'),
        name: name.text.trim(),
        iconValue: icon.text.trim().isEmpty ? '✨' : icon.text.trim(),
        expectedPrice: asDouble(price.text),
        note: note.text.trim(),
        categoryId: categoryId,
        tagIds: const [],
        archived: archived,
        convertedAt: widget.initial?.convertedAt,
        convertedAssetId: widget.initial?.convertedAssetId,
        addons: List.of(addons),
        createdAt: widget.initial?.createdAt ?? now,
        updatedAt: now,
      );
      await store.upsertWishWithTagNames(item, tagNames);
      if (!mounted || ModalRoute.isCurrentOf(context) != true) return;
      Navigator.pop(context);
    } on DomainValidationException catch (error) {
      if (mounted) showNativeSnack(context, tr(error.firstIssue.key));
    } finally {
      _saving = false;
    }
  }
}
