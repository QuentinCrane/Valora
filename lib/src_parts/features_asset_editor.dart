part of '../main.dart';

typedef _StatusChoice = ({AssetStatus status, String name});

class _StatusPicker extends StatelessWidget {
  const _StatusPicker({
    required this.status,
    required this.name,
    required this.onChanged,
    required this.priceless,
  });
  final AssetStatus status;
  final String name;
  final bool priceless;
  final ValueChanged<_StatusChoice> onChanged;

  @override
  Widget build(BuildContext context) {
    return FormLine(
      icon: Icons.swap_horiz_rounded,
      label: tr('editor.status'),
      trailing: ValuePill(
        name.isEmpty ? status.localizedLabel : name,
        choice: true,
      ),
      onTap: () async {
        final result = await _pickStatus(
          context,
          status,
          name,
          priceless: priceless,
        );
        if (context.mounted && result != null) onChanged(result);
      },
    );
  }
}

Future<_StatusChoice?> _pickStatus(
  BuildContext context,
  AssetStatus status,
  String name, {
  required bool priceless,
  bool custom = false,
  bool gift = false,
  bool restore = false,
}) {
  final existing = <String, AssetStatus>{
    for (final item in context.readStore.assets)
      if (item.customStatus.isNotEmpty) item.customStatus: item.status,
  };
  return showDialog<_StatusChoice>(
    context: context,
    animationStyle: _valoraDialogAnimationStyle(context),
    builder: (_) => _StatusDialog(
      status: restore
          ? AssetStatus.serving
          : gift
          ? AssetStatus.gifted
          : status,
      currentName: gift ? '' : name,
      custom: custom || (!gift && name.isNotEmpty),
      existing: existing,
      priceless: priceless,
      wasSold: status == AssetStatus.sold,
    ),
  );
}

class _StatusDialog extends StatefulWidget {
  const _StatusDialog({
    required this.status,
    required this.currentName,
    required this.custom,
    required this.existing,
    required this.priceless,
    required this.wasSold,
  });
  final AssetStatus status;
  final String currentName;
  final Map<String, AssetStatus> existing;
  final bool custom, priceless, wasSold;
  @override
  State<_StatusDialog> createState() => _StatusDialogState();
}

class _StatusDialogState extends State<_StatusDialog> {
  late bool custom = widget.custom;
  late AssetStatus status = custom && widget.status == AssetStatus.sold
      ? AssetStatus.serving
      : widget.status;
  late final name = TextEditingController(text: widget.currentName);
  String? error;
  @override
  void dispose() {
    name.dispose();
    super.dispose();
  }

  void submit() {
    final label = custom ? name.text.trim() : '';
    if (custom &&
        (label.isEmpty ||
            AssetStatus.values.any(
              (v) => v.localizedLabel == label || v.label == label,
            ) ||
            (widget.existing.containsKey(label) &&
                widget.existing[label] != status &&
                label != widget.currentName))) {
      setState(() => error = tr('status.invalid'));
      return;
    }
    Navigator.pop(context, (status: status, name: label));
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(tr('editor.status')),
      backgroundColor: context.isDark ? kCardDark : Colors.white,
      content: SizedBox(
        width: 360,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 6,
                runSpacing: 4,
                children: [
                  for (final v in AssetStatus.values)
                    if (!(widget.priceless && v == AssetStatus.sold))
                      ChoiceChip(
                        label: Text(v.localizedLabel),
                        selected: !custom && status == v,
                        onSelected: (_) => setState(() {
                          custom = false;
                          status = v;
                          error = null;
                        }),
                      ),
                  ChoiceChip(
                    label: Text(tr('status.custom')),
                    selected: custom,
                    onSelected: (_) => setState(() {
                      custom = true;
                      if (status == AssetStatus.sold)
                        status = AssetStatus.serving;
                    }),
                  ),
                ],
              ),
              if (custom) ...[
                const SizedBox(height: 12),
                TextField(
                  controller: name,
                  maxLength: 12,
                  decoration: InputDecoration(
                    labelText: tr('status.name'),
                    errorText: error,
                  ),
                  onChanged: (_) {
                    if (error != null) setState(() => error = null);
                  },
                ),
                if (widget.existing.isNotEmpty)
                  Wrap(
                    spacing: 6,
                    children: [
                      for (final entry in widget.existing.entries)
                        ActionChip(
                          label: Text(entry.key),
                          onPressed: () => setState(() {
                            name.text = entry.key;
                            status = entry.value;
                            error = null;
                          }),
                        ),
                    ],
                  ),
                const SizedBox(height: 8),
                Text(
                  tr('status.rules'),
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                for (final v in [
                  AssetStatus.serving,
                  AssetStatus.retired,
                  AssetStatus.gifted,
                ])
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(
                      status == v
                          ? Icons.radio_button_checked
                          : Icons.radio_button_unchecked,
                      color: status == v ? kBrandStrong : kMuted,
                    ),
                    title: Text(
                      tr(
                        v == AssetStatus.serving
                            ? 'status.active'
                            : v == AssetStatus.retired
                            ? 'status.paused'
                            : 'status.gone',
                      ),
                      style: const TextStyle(fontSize: 14),
                    ),
                    selected: status == v,
                    onTap: () => setState(() {
                      status = v;
                      error = null;
                    }),
                  ),
              ] else if (status == AssetStatus.gifted) ...[
                const SizedBox(height: 12),
                Text(tr('status.gone')),
              ],
              if (widget.wasSold && status != AssetStatus.sold)
                Text(
                  tr('status.replaceSale'),
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(tr('common.cancel')),
        ),
        FilledButton(onPressed: submit, child: Text(tr('common.done'))),
      ],
    );
  }
}

class _FolderSelector extends StatelessWidget {
  const _FolderSelector({required this.value, required this.onChanged});
  final AddonFolderSize value;
  final ValueChanged<AddonFolderSize> onChanged;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const SizedBox(height: 12),
      Text(
        tr('editor.addonFolderSize'),
        style: Theme.of(context).textTheme.bodySmall,
      ),
      const SizedBox(height: 8),
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final size in AddonFolderSize.values)
            Expanded(
              child: _FolderChoice(
                size: size,
                selected: size == value,
                onTap: () => onChanged(size),
              ),
            ),
        ],
      ),
    ],
  );
}

class _FolderChoice extends StatelessWidget {
  const _FolderChoice({
    required this.size,
    required this.selected,
    required this.onTap,
  });
  final AddonFolderSize size;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final label = tr(switch (size) {
      AddonFolderSize.compact => 'editor.folderCompact',
      AddonFolderSize.standard => 'editor.folderFour',
      AddonFolderSize.large => 'editor.folderNine',
    });
    final columns = size == AddonFolderSize.standard ? 2 : 3;
    final side = size == AddonFolderSize.compact ? 26.0 : 44.0;
    final color = selected ? kBrandStrong : kMuted;
    return Semantics(
      selected: selected,
      button: true,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Column(
          children: [
            Container(
              width: 68,
              height: 68,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                border: Border.all(
                  color: selected ? kBrandStrong : Colors.transparent,
                  width: 2,
                ),
                color: color.withValues(alpha: .09),
                borderRadius: BorderRadius.circular(16),
              ),
              child: SizedBox.square(
                dimension: side,
                child: Column(
                  children: [
                    for (var i = 0; i < columns; i++)
                      Expanded(
                        child: Row(
                          children: [
                            for (var j = 0; j < columns; j++)
                              Expanded(
                                child: Container(
                                  margin: EdgeInsets.all(side / 32),
                                  decoration: BoxDecoration(
                                    color: color.withValues(
                                      alpha: selected ? .72 : .32,
                                    ),
                                    borderRadius: BorderRadius.circular(
                                      side / 10,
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
            const SizedBox(height: 6),
            Text(
              label,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }
}

class AssetEditorPage extends StatefulWidget {
  final Asset? initial;
  final AddonItem? addon;
  final String? addonParentId;
  final bool sharedFromDetail;
  const AssetEditorPage({
    super.key,
    this.initial,
    this.sharedFromDetail = false,
    this.addon,
    this.addonParentId,
  }) : assert((addon == null) == (addonParentId == null));
  @override
  State<AssetEditorPage> createState() => _AssetEditorPageState();
}

class _AssetEditorPageState extends State<AssetEditorPage> {
  final formKey = GlobalKey<FormState>();
  late TextEditingController name,
      icon,
      price,
      purchaseDate,
      soldPrice,
      retiredAt,
      soldAt,
      targetDaily,
      targetDate,
      targetDays,
      expiresAt,
      remindDays,
      note;
  Set<String> tagNames = {};
  late String? categoryId;
  late AssetStatus status;
  String customStatus = '';
  late AssetValueMode valueMode;
  late TargetMode targetMode;
  late bool includeInTotal;
  late bool includeInDailyCost;
  final List<AddonItem> addons = [];
  late AddonFolderSize addonFolderSize;
  bool _saving = false;
  bool _followParent = false;

  @override
  void initState() {
    super.initState();
    final item = widget.initial;
    name = TextEditingController(text: item?.name ?? '');
    icon = TextEditingController(text: item?.iconValue ?? '📦');
    price = TextEditingController(
      text: _decimalInputText(item?.isPriceless == true ? null : item?.price),
    );
    purchaseDate = TextEditingController(
      text: dateText(item?.purchaseDate ?? DateTime.now()),
    );
    if (widget.addon case final addon?) {
      _followParent = addon.followParentPurchaseDate;
      purchaseDate.text = addon.purchaseDate == null
          ? ''
          : dateText(addon.purchaseDate!);
    }
    soldPrice = TextEditingController(text: _decimalInputText(item?.soldPrice));
    retiredAt = TextEditingController(
      text: item?.retiredAt == null ? '' : dateText(item!.retiredAt!),
    );
    soldAt = TextEditingController(
      text: item?.soldAt == null ? '' : dateText(item!.soldAt!),
    );
    targetDaily = TextEditingController(
      text: _decimalInputText(item?.targetDailyCost),
    );
    targetDate = TextEditingController(
      text: item?.targetDate == null ? '' : dateText(item!.targetDate!),
    );
    targetDays = TextEditingController(
      text: item?.targetCustomDays?.toString() ?? '',
    );
    expiresAt = TextEditingController(
      text: item?.expiresAt == null ? '' : dateText(item!.expiresAt!),
    );
    remindDays = TextEditingController(
      text: item?.remindBeforeDays?.toString() ?? '',
    );
    if (item != null) {
      final store = context.readStore;
      tagNames = {for (final id in item.tagIds) store.tagById(id)?.name ?? id};
    }
    note = TextEditingController(text: item?.note ?? '');
    categoryId = item?.categoryId;
    status = item?.status ?? AssetStatus.serving;
    customStatus = item?.customStatus ?? '';
    valueMode = item?.valueMode ?? AssetValueMode.priced;
    targetMode = item?.targetMode ?? TargetMode.none;
    if (valueMode == AssetValueMode.priceless && targetMode == TargetMode.daily)
      targetMode = TargetMode.none;
    includeInTotal = item?.includeInTotal ?? true;
    includeInDailyCost = item?.includeInDailyCost ?? true;
    if (valueMode == AssetValueMode.priceless) {
      includeInTotal = false;
      includeInDailyCost = false;
    }
    addons.addAll(item?.addons ?? []);
    addonFolderSize = item?.addonFolderSize ?? AddonFolderSize.standard;
  }

  @override
  void dispose() {
    for (final c in [
      name,
      icon,
      price,
      purchaseDate,
      soldPrice,
      retiredAt,
      soldAt,
      targetDaily,
      targetDate,
      targetDays,
      expiresAt,
      remindDays,
      note,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final editing = widget.initial != null;
    final priceless = valueMode == AssetValueMode.priceless;
    final targetOptions =
        (priceless
                ? TargetMode.values.where((e) => e != TargetMode.daily)
                : TargetMode.values)
            .map(
              (e) => SelectOption<TargetMode>(
                value: e,
                label: e.localizedLabel,
                iconText: e == TargetMode.none
                    ? '—'
                    : e == TargetMode.daily
                    ? '🎯'
                    : e == TargetMode.date
                    ? '📅'
                    : '✍️',
              ),
            )
            .toList();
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
                  widget.addon != null
                      ? tr('editor.editAddon')
                      : editing
                      ? tr('editor.editAsset')
                      : tr('editor.newAsset'),
                ),
                const SizedBox(height: 12),
                Center(
                  child: ValoraSharedSurface(
                    tag: ValoraMotionTag(
                      'asset-edit',
                      widget.initial?.id ?? '',
                    ),
                    enabled: widget.sharedFromDetail && widget.initial != null,
                    destination: true,
                    child: EditableIconPreview(
                      fallbackIcon: widget.addon == null ? '📦' : '🧩',
                      controller: icon,
                      onChanged: () => setState(() {}),
                    ),
                  ),
                ),
                if (widget.addon != null) ...[
                  const SizedBox(height: 12),
                  SoftFormCard(
                    child: Column(
                      children: [
                        AppField(
                          controller: name,
                          label: tr('editor.addonName'),
                          requiredField: true,
                        ),
                        const SizedBox(height: 12),
                        AppField(
                          controller: price,
                          label: tr('editor.addonPrice'),
                          number: true,
                        ),
                        SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          value: _followParent,
                          onChanged: (v) => setState(() => _followParent = v),
                          title: Text(tr('editor.followParentDate')),
                        ),
                        if (!_followParent)
                          DateFormField(
                            controller: purchaseDate,
                            label: tr('editor.addonPurchaseDate'),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  SoftFormCard(
                    child: Column(
                      children: [
                        SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          value: includeInTotal,
                          onChanged: (v) => setState(() => includeInTotal = v),
                          title: Text(tr('editor.includeInTotal')),
                        ),
                        SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          value: includeInDailyCost,
                          onChanged: (v) =>
                              setState(() => includeInDailyCost = v),
                          title: Text(tr('editor.includeInDailyCost')),
                        ),
                      ],
                    ),
                  ),
                ] else ...[
                  const SizedBox(height: 8),
                  SmartAssetImportBar(
                    onScanBarcode: scanBarcodeIntoForm,
                    onOcrReceipt: ocrReceiptIntoForm,
                  ),
                  const SizedBox(height: 10),
                  SoftFormCard(
                    child: Column(
                      children: [
                        AppField(
                          controller: name,
                          label: tr('editor.assetName'),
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
                        _AssetValueModeField(
                          value: valueMode,
                          onChanged: (v) {
                            if (!mounted) return;
                            setState(() {
                              valueMode = v;
                              if (valueMode == AssetValueMode.priceless) {
                                includeInTotal = false;
                                includeInDailyCost = false;
                                if (status == AssetStatus.sold)
                                  status = AssetStatus.serving;
                                if (targetMode == TargetMode.daily)
                                  targetMode = TargetMode.none;
                              } else if (widget.initial == null) {
                                includeInTotal = true;
                                includeInDailyCost = true;
                              }
                            });
                          },
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: priceless
                                  ? TextFormField(
                                      key: const ValueKey(
                                        'asset.price.priceless',
                                      ),
                                      initialValue: '∞',
                                      readOnly: true,
                                      decoration: InputDecoration(
                                        labelText: tr('editor.value'),
                                      ),
                                    )
                                  : AppField(
                                      key: const ValueKey('asset.price.normal'),
                                      controller: price,
                                      label: tr('editor.buyPrice'),
                                      number: true,
                                      requiredField: true,
                                    ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: DateFormField(
                                controller: purchaseDate,
                                label: priceless
                                    ? tr('editor.recordDate')
                                    : tr('editor.purchaseDate'),
                                requiredField: true,
                                onChanged: () => setState(() {}),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        _StatusPicker(
                          status: status,
                          name: customStatus,
                          priceless: priceless,
                          onChanged: (choice) => setState(() {
                            final v = choice.status;
                            customStatus = choice.name;
                            if (v.usesEndDate && status != v) retiredAt.clear();
                            status = v;
                            if (v.usesEndDate &&
                                retiredAt.text.trim().isEmpty) {
                              retiredAt.text = dateText(DateTime.now());
                            }
                            if (v == AssetStatus.sold &&
                                soldAt.text.trim().isEmpty) {
                              soldAt.text = dateText(DateTime.now());
                            }
                          }),
                        ),
                        if (status.usesEndDate) ...[
                          const SizedBox(height: 12),
                          DateFormField(
                            controller: retiredAt,
                            label: tr(
                              customStatus.isNotEmpty
                                  ? 'status.end'
                                  : status == AssetStatus.gifted
                                  ? 'status.giftDate'
                                  : 'editor.retiredDate',
                            ),
                            onChanged: () => setState(() {}),
                          ),
                        ],
                        if (status == AssetStatus.sold) ...[
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Expanded(
                                child: DateFormField(
                                  controller: soldAt,
                                  label: tr('editor.soldDate'),
                                  onChanged: () => setState(() {}),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: AppField(
                                  controller: soldPrice,
                                  label: tr('editor.soldPrice'),
                                  number: true,
                                ),
                              ),
                            ],
                          ),
                        ],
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
                            labelText: tr('editor.note'),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  SoftFormCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          tr('editor.targetsAndReminders'),
                          style: TextStyle(
                            fontWeight: FontWeight.normal,
                            fontSize: 18,
                          ),
                        ),
                        const SizedBox(height: 12),
                        RoundedSelectField<TargetMode>(
                          label: tr('editor.targetMode'),
                          value: targetMode,
                          options: targetOptions,
                          onChanged: (v) => setState(() => targetMode = v),
                        ),
                        const SizedBox(height: 12),
                        _ValoraContentSwitcher(
                          child: targetMode == TargetMode.daily
                              ? AppField(
                                  key: const ValueKey('target.daily'),
                                  controller: targetDaily,
                                  label: tr('editor.targetDailyCost'),
                                  number: true,
                                )
                              : targetMode == TargetMode.date
                              ? DateFormField(
                                  key: const ValueKey('target.date'),
                                  controller: targetDate,
                                  label: tr('editor.targetDate'),
                                  onChanged: () => setState(() {}),
                                )
                              : targetMode == TargetMode.custom
                              ? AppField(
                                  key: const ValueKey('target.custom'),
                                  controller: targetDays,
                                  label: tr('editor.targetDays'),
                                  number: true,
                                )
                              : const SizedBox(
                                  key: ValueKey('target.none'),
                                  height: 0,
                                ),
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: DateFormField(
                                controller: expiresAt,
                                label: tr('editor.expiryDate'),
                                onChanged: () => setState(() {}),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: AppField(
                                controller: remindDays,
                                label: tr('editor.remindBeforeDays'),
                                number: true,
                              ),
                            ),
                          ],
                        ),
                        if (priceless)
                          Padding(
                            padding: const EdgeInsets.fromLTRB(4, 6, 4, 2),
                            child: Text(
                              tr('editor.pricelessNote'),
                              style: TextStyle(color: kMuted, height: 1.35),
                            ),
                          )
                        else
                          Material(
                            type: MaterialType.transparency,
                            child: Column(
                              children: [
                                SwitchListTile(
                                  value: includeInTotal,
                                  onChanged: (v) {
                                    tapHaptic();
                                    setState(() => includeInTotal = v);
                                  },
                                  title: Text(tr('editor.includeInTotal')),
                                ),
                                SwitchListTile(
                                  value: includeInDailyCost,
                                  onChanged: (v) {
                                    tapHaptic();
                                    setState(() => includeInDailyCost = v);
                                  },
                                  title: Text(tr('editor.includeInDailyCost')),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (!priceless)
                    SoftFormCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  tr('editor.addons'),
                                  style: TextStyle(
                                    fontWeight: FontWeight.normal,
                                    fontSize: 18,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          if (addons.isNotEmpty)
                            _FolderSelector(
                              value: addonFolderSize,
                              onChanged: (size) =>
                                  setState(() => addonFolderSize = size),
                            ),
                          AddonListEditor(
                            addons: addons,
                            parentDate:
                                parseUserDateOrNull(purchaseDate.text) ??
                                DateTime.now(),
                            emptyText: tr('editor.addonHint'),
                            onAdd: editAddon,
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
                ],
              ],
            ),
          ),
          GlobalBackButton(onTap: () => Navigator.pop(context)),
        ],
      ),
    );

    return _RecordFormScaffold(
      body: pageBody,
      saveLabel: editing ? tr('editor.saveChanges') : tr('editor.addToAssets'),
      onSave: saveAsset,
    );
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
      suggestToday: widget.initial == null,
    );
    if (mounted && applied) setState(() {});
  }

  void editAddon() => editAddonAt(null);

  Future<void> editAddonAt(int? index) async {
    final existing = index == null ? null : addons[index];
    final result = await showAddonEditorDialog(
      context,
      existing: existing,
      parentDate: parseUserDateOrNull(purchaseDate.text) ?? DateTime.now(),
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

  Future<void> saveAsset() async {
    if (_saving) return;
    _saving = true;
    try {
      if (!(formKey.currentState?.validate() ?? false)) return;
      final parsedPurchaseDate = parseUserDateOrNull(purchaseDate.text);
      if (widget.addon case final addon?) {
        if (!_followParent &&
            purchaseDate.text.trim().isNotEmpty &&
            parsedPurchaseDate == null) {
          showNativeSnack(context, tr('editor.invalidAddonDate'));
          return;
        }
        final next = addon.copyWith(
          name: name.text.trim(),
          iconValue: icon.text.trim().isEmpty ? '🧩' : icon.text.trim(),
          price: price.text.trim().isEmpty ? 0 : asDouble(price.text),
          purchaseDate: parsedPurchaseDate,
          clearPurchaseDate: _followParent || parsedPurchaseDate == null,
          followParentPurchaseDate: _followParent,
          includeInTotal: includeInTotal,
          includeInDailyCost: includeInDailyCost,
        );
        final updated = await context.readStore.updateAddon(
          widget.addonParentId!,
          next,
        );
        if (!mounted || ModalRoute.isCurrentOf(context) != true) return;
        if (!updated) {
          showNativeSnack(context, tr('detail.assetNotFound'));
          return;
        }
        Navigator.pop(context);
        return;
      }
      if (parsedPurchaseDate == null) {
        showNativeSnack(
          context,
          valueMode == AssetValueMode.priceless
              ? tr('editor.invalidRecordDate')
              : tr('editor.invalidPurchaseDate'),
        );
        return;
      }
      final parsedRetiredAt = parseUserDateOrNull(retiredAt.text);
      final parsedSoldAt = parseUserDateOrNull(soldAt.text);
      final parsedTargetDate = parseUserDateOrNull(targetDate.text);
      final parsedExpiresAt = parseUserDateOrNull(expiresAt.text);
      final now = DateTime.now();
      final store = context.store;
      final savedStatus =
          valueMode == AssetValueMode.priceless && status == AssetStatus.sold
          ? AssetStatus.serving
          : status;
      final statusDate = savedStatus.usesEndDate
          ? (parsedRetiredAt ?? dateOnly(now))
          : savedStatus == AssetStatus.sold
          ? (parsedSoldAt ?? dateOnly(now))
          : null;
      if (statusDate != null && statusDate.isBefore(parsedPurchaseDate)) {
        showNativeSnack(context, tr('editor.dateBeforePurchase'));
        return;
      }
      if (valueMode != AssetValueMode.priceless &&
          targetMode == TargetMode.daily &&
          (targetDaily.text.trim().isEmpty ||
              asDouble(targetDaily.text) <= 0)) {
        showNativeSnack(context, tr('compose.targetDailyCostRequired'));
        return;
      }
      if (targetMode == TargetMode.date && parsedTargetDate == null) {
        showNativeSnack(context, tr('compose.targetDateRequired'));
        return;
      }
      if (parsedTargetDate != null &&
          parsedTargetDate.isBefore(parsedPurchaseDate)) {
        showNativeSnack(context, tr('editor.dateBeforePurchase'));
        return;
      }
      if (targetMode == TargetMode.custom &&
          (targetDays.text.trim().isEmpty || asInt(targetDays.text) <= 0)) {
        showNativeSnack(context, tr('compose.targetCustomDaysRequired'));
        return;
      }
      final item = Asset(
        id: widget.initial?.id ?? newId('asset'),
        name: name.text.trim().isEmpty
            ? tr('editor.unnamedAsset')
            : name.text.trim(),
        iconValue: icon.text.trim().isEmpty ? '📦' : icon.text.trim(),
        valueMode: valueMode,
        price: valueMode == AssetValueMode.priceless ? 0 : asDouble(price.text),
        purchaseDate: parsedPurchaseDate,
        categoryId: categoryId,
        tagIds: const [],
        addons: valueMode == AssetValueMode.priceless ? [] : List.of(addons),
        addonFolderSize: addonFolderSize,
        note: note.text.trim(),
        status: savedStatus,
        customStatus: customStatus,
        includeInTotal: valueMode == AssetValueMode.priceless
            ? false
            : includeInTotal,
        includeInDailyCost: valueMode == AssetValueMode.priceless
            ? false
            : includeInDailyCost,
        retiredAt: savedStatus.usesEndDate ? statusDate : null,
        soldAt: savedStatus == AssetStatus.sold ? statusDate : null,
        soldPrice:
            savedStatus == AssetStatus.sold && soldPrice.text.trim().isNotEmpty
            ? asDouble(soldPrice.text)
            : null,
        targetMode:
            valueMode == AssetValueMode.priceless &&
                targetMode == TargetMode.daily
            ? TargetMode.none
            : targetMode,
        targetDailyCost:
            valueMode == AssetValueMode.priceless ||
                targetDaily.text.trim().isEmpty
            ? null
            : asDouble(targetDaily.text),
        targetDate: targetDate.text.trim().isEmpty ? null : parsedTargetDate,
        targetCustomDays: targetDays.text.trim().isEmpty
            ? null
            : asInt(targetDays.text),
        expiresAt: expiresAt.text.trim().isEmpty ? null : parsedExpiresAt,
        remindBeforeDays: remindDays.text.trim().isEmpty
            ? null
            : asInt(remindDays.text),
        createdAt: widget.initial?.createdAt ?? now,
        updatedAt: now,
      );
      await store.upsertAssetWithTagNames(item, tagNames);
      if (!mounted || ModalRoute.isCurrentOf(context) != true) return;
      Navigator.pop(context);
    } on DomainValidationException catch (error) {
      if (mounted) showNativeSnack(context, tr(error.firstIssue.key));
    } on Exception {
      if (widget.addon == null) rethrow;
      if (mounted && ModalRoute.isCurrentOf(context) == true) {
        showNativeSnack(context, tr('store.persistence.failed'));
      }
    } on StateError {
      if (widget.addon == null) rethrow;
      if (mounted && ModalRoute.isCurrentOf(context) == true) {
        showNativeSnack(context, tr('store.persistence.failed'));
      }
    } finally {
      _saving = false;
    }
  }
}

class AppField extends StatelessWidget {
  final TextEditingController controller;
  final String label;
  final bool number;
  final bool requiredField;
  const AppField({
    super.key,
    required this.controller,
    required this.label,
    this.number = false,
    this.requiredField = false,
  });

  @override
  Widget build(BuildContext context) => TextFormField(
    controller: controller,
    keyboardType: number
        ? const TextInputType.numberWithOptions(decimal: true)
        : TextInputType.text,
    validator: (v) {
      final text = v?.trim() ?? '';
      if (requiredField && text.isEmpty) return tr('common.required');
      if (number &&
          text.isNotEmpty &&
          !(parseUserDouble(text)?.isFinite ?? false)) {
        return tr('common.invalidNumber');
      }
      return null;
    },
    decoration: InputDecoration(
      labelText: label,
      prefixIcon: Icon(
        number ? Icons.payments_outlined : Icons.edit_outlined,
        size: 19,
      ),
    ),
  );
}

enum ComposeTab { asset, wish }
