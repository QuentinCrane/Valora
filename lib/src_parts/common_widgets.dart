part of '../main.dart';

enum ValoraRouteStyle {
  auto,
  detail,
  editor,
  compose,
  settings,
  sheet,
  analytics,
  plain,
}

/// Identifies one shared surface without colliding with unrelated Hero tags.
class ValoraMotionTag {
  final String kind;
  final String id;
  const ValoraMotionTag(this.kind, this.id);

  @override
  bool operator ==(Object other) =>
      other is ValoraMotionTag && other.kind == kind && other.id == id;

  @override
  int get hashCode => Object.hash(kind, id);
}

/// Provides the tapped surface to a route opened synchronously from its child.
class ValoraMotionSource extends InheritedWidget {
  final Object tag;
  const ValoraMotionSource({
    super.key,
    required this.tag,
    required super.child,
  });

  static Object? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<ValoraMotionSource>()?.tag;

  @override
  bool updateShouldNotify(ValoraMotionSource oldWidget) => tag != oldWidget.tag;
}

class _ValoraControlTag {}

/// Makes a small control the source for a sheet opened from its builder.
class ValoraMotionTrigger extends StatefulWidget {
  final WidgetBuilder builder;
  const ValoraMotionTrigger({super.key, required this.builder});

  @override
  State<ValoraMotionTrigger> createState() => _ValoraMotionTriggerState();
}

class _ValoraMotionTriggerState extends State<ValoraMotionTrigger> {
  final Object _tag = _ValoraControlTag();

  @override
  Widget build(BuildContext context) {
    if (_ValoraMotionFlightScope.isInFlight(context) ||
        valoraMotionTier(context) != ValoraMotionTier.full) {
      return widget.builder(context);
    }
    // A Hero cannot be nested in another Hero. When a control lives inside a
    // shared card, reuse that card as the source instead of nesting Heroes.
    final ancestor = context.findAncestorWidgetOfExactType<Hero>();
    final tag = ancestor?.tag ?? _tag;
    return ValoraMotionSource(
      tag: tag,
      child: Builder(
        builder: (sourceContext) => ancestor != null
            ? widget.builder(sourceContext)
            : ValoraSharedSurface(
                tag: tag,
                child: widget.builder(sourceContext),
              ),
      ),
    );
  }
}

class _ValoraMotionFlightScope extends InheritedWidget {
  const _ValoraMotionFlightScope({required super.child});

  static bool isInFlight(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_ValoraMotionFlightScope>() !=
      null;

  @override
  bool updateShouldNotify(_ValoraMotionFlightScope oldWidget) => false;
}

/// A shared container whose route animation also follows predictive back.
class ValoraSharedSurface extends StatefulWidget {
  final Object tag;
  final Widget child;
  final Widget? flightChild;
  final bool destination;
  final bool enabled;

  const ValoraSharedSurface({
    super.key,
    required this.tag,
    required this.child,
    this.flightChild,
    this.destination = false,
    this.enabled = true,
  });

  @override
  State<ValoraSharedSurface> createState() => _ValoraSharedSurfaceState();
}

class _ValoraSharedSurfaceState extends State<ValoraSharedSurface> {
  final GlobalKey _destinationKey = GlobalKey();

  @override
  Widget build(BuildContext context) {
    if (!widget.enabled || valoraMotionTier(context) != ValoraMotionTier.full) {
      return widget.child;
    }
    return Hero(
      tag: widget.tag,
      transitionOnUserGestures: true,
      curve: _ValoraMotion.elastic,
      reverseCurve: Curves.linear,
      createRectTween: _ValoraMotion.bounds,
      flightShuttleBuilder: _buildFlight,
      placeholderBuilder: widget.destination
          ? _buildDestinationPlaceholder
          : null,
      child: widget.destination
          ? _ValoraMotionDestination(
              key: _destinationKey,
              inFlight: false,
              child: widget.child,
            )
          : widget.child,
    );
  }

  Widget _buildDestinationPlaceholder(
    BuildContext context,
    Size size,
    Widget child,
  ) {
    final destination = child as _ValoraMotionDestination;
    return _ValoraMotionDestination(
      key: _destinationKey,
      inFlight: true,
      child: destination.child,
    );
  }

  static Widget _buildFlight(
    BuildContext context,
    Animation<double> animation,
    HeroFlightDirection direction,
    BuildContext fromContext,
    BuildContext toContext,
  ) {
    // The originating surface is the same on push and pop. The destination
    // stays mounted in its placeholder, preserving form and focus state.
    final sourceContext = direction == HeroFlightDirection.push
        ? fromContext
        : toContext;
    final destinationContext = direction == HeroFlightDirection.push
        ? toContext
        : fromContext;
    final routeProgress =
        ModalRoute.of(destinationContext)?.animation ?? animation;
    final source = sourceContext.widget as Hero;
    final sourceBox = sourceContext.findRenderObject() as RenderBox;
    final sourceSize = sourceBox.size;
    final sourceTextStyle = DefaultTextStyle.of(sourceContext).style;
    final store = sourceContext.readStore;
    final flightPreview = sourceContext
        .findAncestorWidgetOfExactType<ValoraSharedSurface>()
        ?.flightChild;
    final controlFlight =
        source.tag is _ValoraControlTag || flightPreview != null;
    final surfaceColor = Theme.of(sourceContext).colorScheme.surface;
    final targetColor = Theme.of(destinationContext).colorScheme.surface;
    final flightContent = FittedBox(
      alignment: controlFlight
          ? Alignment.center
          : AlignmentDirectional.topStart,
      fit: BoxFit.scaleDown,
      child: RepaintBoundary(
        child: SizedBox.fromSize(
          size: sourceSize,
          child: DefaultTextStyle(
            style: sourceTextStyle,
            child: flightPreview ?? source.child,
          ),
        ),
      ),
    );
    return AppScope(
      store: store,
      child: IgnorePointer(
        child: ExcludeSemantics(
          key: ValueKey<Object>(source.tag),
          child: Material(
            type: MaterialType.transparency,
            child: _ValoraMotionFlightScope(
              child: AnimatedBuilder(
                animation: routeProgress,
                child: ClipRect(child: flightContent),
                builder: (context, child) {
                  final progress = routeProgress.value
                      .clamp(0.0, 1.0)
                      .toDouble();
                  final geometry = animation.value.clamp(0.0, 1.0).toDouble();
                  final radius = lerpDouble(
                    controlFlight ? 18 : 22,
                    28,
                    geometry,
                  )!;
                  final background = Color.lerp(
                    surfaceColor,
                    targetColor,
                    geometry,
                  )!;
                  final surfaceAlpha =
                      1 - _ValoraMotion.surfaceFade.transform(progress);
                  return Stack(
                    fit: StackFit.expand,
                    children: [
                      DecoratedBox(
                        decoration: BoxDecoration(
                          color: background.withValues(alpha: surfaceAlpha),
                          borderRadius: BorderRadius.circular(radius),
                        ),
                      ),
                      Opacity(
                        opacity:
                            1 - _ValoraMotion.sourceFade.transform(progress),
                        child: child,
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Keeps the destination subtree in the same element position during flight.
class _ValoraMotionDestination extends StatelessWidget {
  final bool inFlight;
  final Widget child;
  const _ValoraMotionDestination({
    super.key,
    required this.inFlight,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    final animation =
        ModalRoute.of(context)?.animation ?? kAlwaysCompleteAnimation;
    return IgnorePointer(
      ignoring: inFlight,
      child: ExcludeSemantics(
        excluding: inFlight,
        child: FadeTransition(
          opacity: inFlight
              ? _ValoraMotion.reveal(animation)
              : kAlwaysCompleteAnimation,
          child: child,
        ),
      ),
    );
  }
}

/// Uses the platform route with a focus guard while a shared element is flying.
Route<T> valoraSharedRoute<T>(
  BuildContext context,
  Widget page, {
  ValoraRouteStyle style = ValoraRouteStyle.auto,
}) {
  final shared = valoraMotionTier(context) == ValoraMotionTier.full;
  final resolved = style == ValoraRouteStyle.auto
      ? valoraRouteStyleFor(page)
      : style;
  return _valoraFocusedRoute<T>(
    shared ? _ValoraBackFocusGuard(child: page) : page,
    'valora:${resolved.name}:${page.runtimeType}',
    style: resolved,
    stagedContent: shared,
  );
}

MaterialPageRoute<T> _valoraFocusedRoute<T>(
  Widget page,
  String name, {
  ValoraRouteStyle style = ValoraRouteStyle.plain,
  bool stagedContent = false,
  bool allowSnapshotting = false,
}) => _ValoraFocusedRoute<T>(
  page,
  name,
  style: style,
  stagedContent: stagedContent,
  allowSnapshotting: allowSnapshotting,
);

class _ValoraFocusedRoute<T> extends MaterialPageRoute<T> {
  final ValoraRouteStyle style;
  final bool stagedContent;

  _ValoraFocusedRoute(
    Widget page,
    String name, {
    required this.style,
    required this.stagedContent,
    required bool allowSnapshotting,
  }) : super(
         builder: (_) => RepaintBoundary(child: page),
         settings: RouteSettings(name: name),
         allowSnapshotting: allowSnapshotting,
       );

  ValoraMotionTier get _tier {
    final context = navigator!.context;
    final settings = context
        .getInheritedWidgetOfExactType<AppScope>()
        ?.notifier
        ?.settings;
    return resolveValoraMotionTier(
      settings?.motionMode ?? MotionMode.full,
      systemDisableAnimations:
          context
              .getInheritedWidgetOfExactType<MediaQuery>()
              ?.data
              .disableAnimations ??
          false,
    );
  }

  @override
  Duration get transitionDuration => switch (_tier) {
    ValoraMotionTier.full =>
      style == ValoraRouteStyle.sheet
          ? _ValoraMotion.sheetEnter
          : _ValoraMotion.routeEnter,
    ValoraMotionTier.reduced => _ValoraMotion.reduced,
    ValoraMotionTier.off => Duration.zero,
  };

  @override
  Duration get reverseTransitionDuration => switch (_tier) {
    ValoraMotionTier.full =>
      style == ValoraRouteStyle.sheet
          ? _ValoraMotion.sheetExit
          : _ValoraMotion.routeExit,
    ValoraMotionTier.reduced => _ValoraMotion.reduced,
    ValoraMotionTier.off => Duration.zero,
  };

  @override
  bool canTransitionFrom(TransitionRoute<dynamic> previousRoute) =>
      _tier == ValoraMotionTier.full && super.canTransitionFrom(previousRoute);

  @override
  DelegatedTransitionBuilder? get delegatedTransition =>
      (context, animation, secondaryAnimation, allowSnapshotting, child) {
        if (valoraMotionTier(context) != ValoraMotionTier.full) return child;
        return super.delegatedTransition?.call(
          context,
          animation,
          secondaryAnimation,
          allowSnapshotting,
          child,
        );
      };

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) => switch (valoraMotionTier(context)) {
    ValoraMotionTier.full => super.buildTransitions(
      context,
      animation,
      secondaryAnimation,
      child,
    ),
    ValoraMotionTier.reduced => FadeTransition(
      opacity: animation.drive(CurveTween(curve: _ValoraMotion.ease)),
      child: child,
    ),
    ValoraMotionTier.off => child,
  };
}

class _ValoraBackFocusGuard extends StatefulWidget {
  final Widget child;
  const _ValoraBackFocusGuard({required this.child});

  @override
  State<_ValoraBackFocusGuard> createState() => _ValoraBackFocusGuardState();
}

class _ValoraBackFocusGuardState extends State<_ValoraBackFocusGuard> {
  NavigatorState? _navigator;
  FocusNode? _gestureFocus;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final navigator = Navigator.of(context);
    if (identical(_navigator, navigator)) return;
    _navigator?.userGestureInProgressNotifier.removeListener(_onGestureChanged);
    _navigator = navigator;
    navigator.userGestureInProgressNotifier.addListener(_onGestureChanged);
  }

  void _onGestureChanged() {
    if (_navigator?.userGestureInProgress == true) {
      final focus = FocusManager.instance.primaryFocus;
      final focusContext = focus?.context;
      _gestureFocus =
          focusContext != null &&
              ModalRoute.of(focusContext) == ModalRoute.of(context)
          ? focus
          : null;
      return;
    }
    final focus = _gestureFocus;
    _gestureFocus = null;
    if (focus == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || ModalRoute.of(context)?.isCurrent != true) return;
      final current = FocusManager.instance.primaryFocus;
      if (focus.context != null &&
          focus.canRequestFocus &&
          (current == null || current is FocusScopeNode || current == focus)) {
        focus.requestFocus();
      }
    });
  }

  @override
  void dispose() {
    _navigator?.userGestureInProgressNotifier.removeListener(_onGestureChanged);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

enum AddonEditorResultKind { saved, deleted }

class AddonEditorResult {
  final AddonEditorResultKind kind;
  final AddonItem? item;

  const AddonEditorResult._(this.kind, this.item);

  const AddonEditorResult.saved(AddonItem item)
    : this._(AddonEditorResultKind.saved, item);

  const AddonEditorResult.deleted()
    : this._(AddonEditorResultKind.deleted, null);
}

Future<AddonEditorResult?> showAddonEditorDialog(
  BuildContext context, {
  AddonItem? existing,
  required DateTime parentDate,
  bool enforceParentDate = true,
}) async {
  final nameCtl = TextEditingController(text: existing?.name ?? '');
  final iconCtl = TextEditingController(text: existing?.iconValue ?? '🧩');
  final priceCtl = TextEditingController(
    text: _decimalInputText(existing?.price),
  );
  final dateCtl = TextEditingController(
    text: existing?.purchaseDate == null
        ? ''
        : dateText(existing!.purchaseDate!),
  );
  var followParent = existing?.followParentPurchaseDate ?? false;
  var inTotal = existing?.includeInTotal ?? true;
  var inDaily = existing?.includeInDailyCost ?? true;
  AddonEditorResult? result;
  try {
    result = await showDialog<AddonEditorResult>(
      context: context,
      animationStyle: _valoraDialogAnimationStyle(context),
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setLocal) {
          return AlertDialog(
            backgroundColor: context.isDark ? kCardDark : Colors.white,
            surfaceTintColor: Colors.transparent,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(26),
            ),
            title: Text(
              existing == null ? tr('editor.addAddon') : tr('editor.editAddon'),
            ),
            content: SizedBox(
              width: 360,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    EditableIconPreview(
                      controller: iconCtl,
                      fallbackIcon: '🧩',
                      onChanged: () => setLocal(() {}),
                    ),
                    TextField(
                      controller: nameCtl,
                      decoration: InputDecoration(
                        labelText: tr('editor.addonName'),
                        prefixIcon: const Icon(Icons.edit_outlined, size: 19),
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: priceCtl,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: InputDecoration(
                        labelText: tr('editor.addonPrice'),
                        prefixIcon: const Icon(
                          Icons.payments_outlined,
                          size: 19,
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    SwitchListTile(
                      value: followParent,
                      onChanged: (value) {
                        tapHaptic();
                        setLocal(() => followParent = value);
                      },
                      title: Text(tr('editor.followParentDate')),
                      subtitle: Text(
                        '${tr('editor.parentPurchaseTime')}：${dateText(dateOnly(parentDate))}',
                      ),
                    ),
                    if (!followParent)
                      DateFormField(
                        controller: dateCtl,
                        label: tr('editor.addonPurchaseDate'),
                        onChanged: () => setLocal(() {}),
                      ),
                    SwitchListTile(
                      value: inTotal,
                      onChanged: (value) {
                        tapHaptic();
                        setLocal(() => inTotal = value);
                      },
                      title: Text(tr('editor.includeInTotal')),
                    ),
                    SwitchListTile(
                      value: inDaily,
                      onChanged: (value) {
                        tapHaptic();
                        setLocal(() => inDaily = value);
                      },
                      title: Text(tr('editor.includeInDailyCost')),
                    ),
                  ],
                ),
              ),
            ),
            actions: [
              if (existing != null)
                TextButton(
                  onPressed: () => Navigator.pop(
                    dialogContext,
                    const AddonEditorResult.deleted(),
                  ),
                  child: Text(tr('common.delete')),
                ),
              TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: Text(tr('common.cancel')),
              ),
              FilledButton(
                onPressed: () {
                  final rawPrice = priceCtl.text.trim();
                  final parsedPrice = rawPrice.isEmpty
                      ? 0.0
                      : parseUserDouble(rawPrice);
                  if (parsedPrice == null ||
                      !parsedPrice.isFinite ||
                      parsedPrice < 0) {
                    showNativeSnack(context, tr('common.invalidNumber'));
                    return;
                  }
                  final parsedDate = followParent || dateCtl.text.trim().isEmpty
                      ? null
                      : parseUserDateOrNull(dateCtl.text);
                  if (!followParent &&
                      dateCtl.text.trim().isNotEmpty &&
                      parsedDate == null) {
                    showNativeSnack(context, tr('editor.invalidAddonDate'));
                    return;
                  }
                  final next = AddonItem(
                    id: existing?.id ?? newId('addon'),
                    iconValue: iconCtl.text,
                    name: nameCtl.text.trim().isEmpty
                        ? tr('editor.defaultAddonName')
                        : nameCtl.text.trim(),
                    price: parsedPrice,
                    purchaseDate: parsedDate,
                    followParentPurchaseDate: followParent,
                    includeInTotal: inTotal,
                    includeInDailyCost: inDaily,
                  );
                  final validation = DomainValidators.addon(
                    AddonInput(
                      name: next.name,
                      price: next.price,
                      purchaseDate: next.purchaseDate,
                    ),
                    parentPurchaseDate: enforceParentDate ? parentDate : null,
                  );
                  if (!validation.isValid) {
                    showNativeSnack(context, tr(validation.firstIssue!.key));
                    return;
                  }
                  Navigator.pop(dialogContext, AddonEditorResult.saved(next));
                },
                child: Text(
                  existing == null ? tr('common.add') : tr('common.save'),
                ),
              ),
            ],
          );
        },
      ),
    );
  } finally {
    iconCtl.dispose();
    nameCtl.dispose();
    priceCtl.dispose();
    dateCtl.dispose();
  }
  return result;
}

class _AddonIcon extends StatelessWidget {
  final AddonItem item;
  final double size;
  const _AddonIcon(this.item, {this.size = 38});

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: size,
    child: valoraIconVisual(
      context,
      item.iconValue,
      emojiSize: size * .68,
      borderRadius: size * .28,
    ),
  );
}

class AddonListEditor extends StatelessWidget {
  final List<AddonItem> addons;
  final DateTime parentDate;
  final String emptyText;
  final bool compact;
  final VoidCallback onAdd;
  final ValueChanged<int> onEdit;
  final ValueChanged<int> onDelete;
  final void Function(int oldIndex, int newIndex) onReorder;

  const AddonListEditor({
    super.key,
    required this.addons,
    required this.parentDate,
    required this.emptyText,
    required this.onAdd,
    required this.onEdit,
    required this.onDelete,
    required this.onReorder,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    if (addons.isEmpty) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(emptyText, style: TextStyle(color: kMuted)),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: onAdd,
              icon: const Icon(Icons.add_rounded),
              label: Text(tr('common.add')),
            ),
          ),
        ],
      );
    }
    return Column(
      children: [
        ReorderableListView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          buildDefaultDragHandles: false,
          itemCount: addons.length,
          onReorderItem: onReorder,
          itemBuilder: (context, index) {
            final addon = addons[index];
            final subtitle = compact
                ? '${tr('editor.addonPurchaseTime')}：${addon.effectivePurchaseDateLabel(dateOnly(parentDate))}'
                : '${tr('editor.addonPurchaseTime')}：${addon.effectivePurchaseDateLabel(dateOnly(parentDate))} · ${tr('editor.includeInTotal')}：${addon.includeInTotal ? tr('common.yes') : tr('common.no')} · ${tr('editor.includeInDailyCost')}：${addon.includeInDailyCost ? tr('common.yes') : tr('common.no')}';
            return Material(
              key: ValueKey(addon.id),
              color: Colors.transparent,
              child: ListTile(
                contentPadding: EdgeInsets.zero,
                dense: compact,
                leading: _AddonIcon(addon),
                title: Text(
                  addon.name,
                  style: const TextStyle(fontWeight: FontWeight.normal),
                ),
                subtitle: Text(
                  '${money(addon.price, context.store.settings)}\n$subtitle',
                  style: compact
                      ? const TextStyle(color: kMuted, fontSize: 12)
                      : null,
                ),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ValoraGlassIconButton(
                      tooltip: tr('common.delete'),
                      icon: Icons.delete_outline_rounded,
                      size: 36,
                      onTap: () => onDelete(index),
                    ),
                    ReorderableDragStartListener(
                      index: index,
                      child: const Padding(
                        padding: EdgeInsets.symmetric(horizontal: 6),
                        child: Icon(Icons.drag_handle_rounded),
                      ),
                    ),
                  ],
                ),
                onTap: () => onEdit(index),
              ),
            );
          },
        ),
        SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(
            onPressed: onAdd,
            icon: const Icon(Icons.add_rounded),
            label: Text(tr('common.add')),
          ),
        ),
      ],
    );
  }
}

ValoraRouteStyle valoraRouteStyleFor(Widget page) {
  final name = page.runtimeType.toString();
  if (name.contains('AssetDetail') || name.contains('WishDetail'))
    return ValoraRouteStyle.detail;
  if (name.contains('Editor') || name.contains('Compose'))
    return ValoraRouteStyle.editor;
  if (name.contains('Settings') ||
      name.contains('Cloud') ||
      name.contains('Manager'))
    return ValoraRouteStyle.settings;
  if (name.contains('Analytics') || name.contains('Review'))
    return ValoraRouteStyle.analytics;
  if (name.contains('Sheet') || name.contains('_AppSheet'))
    return ValoraRouteStyle.sheet;
  return ValoraRouteStyle.plain;
}

class GlobalBackButton extends StatelessWidget {
  final VoidCallback onTap;
  const GlobalBackButton({super.key, required this.onTap});
  @override
  Widget build(BuildContext context) => Positioned(
    left: 12,
    top: MediaQuery.paddingOf(context).top + 10,
    child: GlassBackButton(onTap: onTap),
  );
}

class GlassBackButton extends StatefulWidget {
  final VoidCallback onTap;
  const GlassBackButton({super.key, required this.onTap});

  @override
  State<GlassBackButton> createState() => _GlassBackButtonState();
}

class _GlassBackButtonState extends State<GlassBackButton> {
  bool down = false;

  @override
  Widget build(BuildContext context) {
    final dark = context.isDark;
    return Semantics(
      button: true,
      label: tr('common.back'),
      onTap: widget.onTap,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => setState(() => down = true),
        onTapCancel: () => setState(() => down = false),
        onTapUp: (_) => setState(() => down = false),
        onTap: () {
          lightHaptic();
          widget.onTap();
        },
        child: _ValoraPressFeedback(
          pressed: down,
          child: ValoraMinimumTouchTarget(
            minWidth: 88,
            child: ValoraLiquidGlassSurface(
              width: 88,
              height: 48,
              radius: 999,
              distortion: .08,
              distortionWidth: 24,
              blurSigma: 1.2,
              tintOpacity: dark ? .09 : .30,
              padding: const EdgeInsets.symmetric(horizontal: 13),
              child: FittedBox(
                fit: BoxFit.scaleDown,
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
            ),
          ),
        ),
      ),
    );
  }
}

class ValoraGlassSceneBackground extends StatelessWidget {
  final Widget child;
  const ValoraGlassSceneBackground({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    final dark = context.isDark;
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: dark
              ? const [
                  Color(0xFF071D2B),
                  Color(0xFF061522),
                  Color(0xFF0A2435),
                  kBgDark,
                ]
              : const [Colors.white, Colors.white, Colors.white],
          stops: dark ? const [0, .42, .76, 1] : null,
        ),
      ),
      child: child,
    );
  }
}

/// Shared iOS-style tuning for the scene-level liquid lenses.
///
/// A single persisted value changes both the optical blur and the milk-glass
/// tint. Keeping the two in lockstep avoids the muddy, low-contrast look that
/// a blur-only control would create.
double liquidGlassBlurSigma(BuildContext context) =>
    lerpDouble(1.5, 5.0, context.store.settings.liquidGlassSoftness)!;

const _glassRim = lge.LiquidGlassLight.specular(
  thickness: 2.4,
  angle: 132,
  intensity: 1.32,
  sharpness: .72,
);

lge.LiquidGlassStyle valoraFloatingGlass(
  BuildContext context, {
  double press = 0,
}) {
  final softness = context.store.settings.liquidGlassSoftness;
  final light = Colors.white.withValues(alpha: lerpDouble(.18, .42, softness)!);
  final dark = const Color(0xFF15171C)
      .withValues(alpha: lerpDouble(.30, .55, softness)!);
  return lge.LiquidGlassStyle(
    shape: const lge.LiquidGlassShape.continuousRoundedRectangle(
      cornerRadius: 999,
    ),
    refractionIndex: 1.13 + .04 * press,
    refractionWidth: 12 + 2 * press,
    magnification: 1 + .012 * press,
    specular: _glassRim,
    shadow: const lge.LiquidGlassShadow(
      blur: 8,
      opacity: .19,
      offset: Offset(0, 3),
    ),
    dispersion: .12,
    saturation: 1.08,
    blur: liquidGlassBlurSigma(context),
    color: context.isDark ? dark : light,
  );
}

double liquidGlassCapturePixelRatio(
  BuildContext context, {
  bool duringInteraction = false,
}) {
  final ratio = lerpDouble(
    .955,
    1.0,
    context.store.settings.liquidGlassSoftness,
  )!;
  return (ratio - (duringInteraction ? .025 : 0.0)).clamp(.92, 1.0).toDouble();
}

enum ValoraMotionTier { full, reduced, off }

ValoraMotionTier resolveValoraMotionTier(
  MotionMode mode, {
  required bool systemDisableAnimations,
}) {
  if (systemDisableAnimations || mode == MotionMode.off) {
    return ValoraMotionTier.off;
  }
  if (mode == MotionMode.reduced) return ValoraMotionTier.reduced;
  return ValoraMotionTier.full;
}

ValoraMotionTier valoraMotionTier(BuildContext context) {
  // The app theme and route transitions use this too. Keyboard insets change
  // every frame, but only the accessibility flag affects the motion tier.
  final settings = context
      .dependOnInheritedWidgetOfExactType<AppScope>()
      ?.notifier
      ?.settings;
  return resolveValoraMotionTier(
    settings?.motionMode ?? MotionMode.full,
    systemDisableAnimations:
        MediaQuery.maybeDisableAnimationsOf(context) ??
        WidgetsBinding
            .instance
            .platformDispatcher
            .accessibilityFeatures
            .disableAnimations,
  );
}

AnimationStyle _valoraAnimationStyle(
  BuildContext context, {
  required Duration enter,
  required Duration exit,
  bool spatial = false,
  Duration reduced = _ValoraMotion.reduced,
}) => switch (valoraMotionTier(context)) {
  ValoraMotionTier.full => AnimationStyle(
    duration: enter,
    reverseDuration: exit,
    curve: _ValoraMotion.ease,
    reverseCurve: Curves.easeIn,
  ),
  ValoraMotionTier.reduced when !spatial => AnimationStyle(
    duration: reduced,
    reverseDuration: reduced,
    curve: Curves.easeOut,
  ),
  _ => AnimationStyle.noAnimation,
};

AnimationStyle _valoraSheetAnimationStyle(BuildContext context) =>
    _valoraAnimationStyle(
      context,
      enter: _ValoraMotion.sheetEnter,
      exit: _ValoraMotion.sheetExit,
    );

AnimationStyle _valoraDialogAnimationStyle(BuildContext context) =>
    _valoraAnimationStyle(
      context,
      enter: _ValoraMotion.content,
      exit: _ValoraMotion.control,
    );

Duration valoraMotionDuration(
  BuildContext context,
  Duration full, {
  Duration? reduced,
}) {
  switch (valoraMotionTier(context)) {
    case ValoraMotionTier.full:
      return full;
    case ValoraMotionTier.reduced:
      return reduced ??
          Duration(
            microseconds: (full.inMicroseconds * .60)
                .round()
                .clamp(0, 1 << 31)
                .toInt(),
          );
    case ValoraMotionTier.off:
      return Duration.zero;
  }
}

bool valoraUseSceneLiquidGlass(BuildContext context) {
  if (context.dependOnInheritedWidgetOfExactType<AppScope>() == null) {
    return false;
  }
  return !MediaQuery.highContrastOf(context) &&
      context.store.settings.glassEffectMode == GlassEffectMode.liquid &&
      valoraMotionTier(context) != ValoraMotionTier.off;
}

bool valoraLiquidGlassRealtimeCapture(BuildContext context) =>
    valoraMotionTier(context) != ValoraMotionTier.off;

bool valoraLiquidGlassUseSync(BuildContext context) =>
    valoraMotionTier(context) == ValoraMotionTier.full;

lge.LiquidGlassRefreshRate valoraLiquidGlassRefreshRate(BuildContext context) {
  return valoraMotionTier(context) == ValoraMotionTier.full
      ? lge.LiquidGlassRefreshRate.deviceRefreshRate
      : lge.LiquidGlassRefreshRate.medium;
}

/// Positions a layout-driven lens using the same alignment and margins as the
/// former position-driven API, including animated negative margins.
class ValoraPositionedGlass extends StatelessWidget {
  const ValoraPositionedGlass({
    super.key,
    required this.width,
    required this.height,
    required this.position,
    required this.style,
    required this.child,
  });

  final double width;
  final double height;
  final lge.LiquidGlassAlignPosition position;
  final lge.LiquidGlassStyle style;
  final Widget child;

  @override
  Widget build(BuildContext context) => Positioned.fill(
    child: LayoutBuilder(
      builder: (context, constraints) {
        final offset = position.resolve(
          constraints.biggest,
          Size(width, height),
        );
        return Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned(
              left: offset.dx,
              top: offset.dy,
              width: width,
              height: height,
              child: lge.LiquidGlassLens(style: style, child: child),
            ),
          ],
        );
      },
    ),
  );
}

class ValoraLiquidGlassSurface extends StatelessWidget {
  final double? width;
  final double height;
  final double radius;
  final Widget child;
  final EdgeInsetsGeometry padding;
  final double distortion;
  final double distortionWidth;
  final double magnification;
  final double blurSigma;
  final double pixelRatio;
  final double tintOpacity;
  final bool realtime;
  final bool circular;

  const ValoraLiquidGlassSurface({
    super.key,
    this.width,
    required this.height,
    required this.radius,
    required this.child,
    this.padding = EdgeInsets.zero,
    this.distortion = .115,
    this.distortionWidth = 34,
    this.magnification = 1.024,
    this.blurSigma = .62,
    this.pixelRatio = .72,
    this.tintOpacity = .18,
    this.realtime = true,
    this.circular = false,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final w =
            width ??
            (constraints.maxWidth.isFinite ? constraints.maxWidth : height);
        final h = height;
        final effectiveRadius = circular ? h / 2 : radius;
        final content = Padding(
          padding: padding,
          child: Center(child: child),
        );
        final surface = SizedBox(
          width: width,
          height: h,
          child: valoraUseSceneLiquidGlass(context)
              ? ValoraGlassMaterial(
                  radius: effectiveRadius,
                  tintOpacity: tintOpacity,
                  blur: math.max(1.0, blurSigma * 4),
                  refractionIndex: 1 + distortion,
                  refractionWidth: math.min(distortionWidth, h * .22),
                  magnification: magnification,
                  // Small controls inside scrolling content use the library's
                  // lightweight surface to avoid a shader for every row.
                  lite: Scrollable.maybeOf(context) != null,
                  child: content,
                )
              : _StaticValoraGlassSurface(
                  radius: effectiveRadius,
                  tintOpacity: tintOpacity,
                  blurSigma: math.min(blurSigma, .75),
                  widthHint: w,
                  child: content,
                ),
        );
        if (!valoraUseSceneLiquidGlass(context) ||
            valoraMotionTier(context) != ValoraMotionTier.full ||
            !context.store.settings.touchLightEnabled)
          return surface;
        return _ValoraTouchLight(radius: effectiveRadius, child: surface);
      },
    );
  }
}

/// Event-driven press glint. No ticker, scene capture, or sensor subscription.
/// Dragging cancels it instead of attaching paint work to scrolling.
class _ValoraTouchLight extends StatefulWidget {
  const _ValoraTouchLight({required this.radius, required this.child});
  final double radius;
  final Widget child;
  @override
  State<_ValoraTouchLight> createState() => _ValoraTouchLightState();
}

class _ValoraTouchLightState extends State<_ValoraTouchLight> {
  final spot = ValueNotifier<Offset?>(null);
  int? pointer;
  void release(int id) {
    if (pointer == id) {
      pointer = null;
      spot.value = null;
    }
  }

  @override
  void dispose() {
    spot.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Listener(
    onPointerDown: (e) {
      if (pointer == null) {
        pointer = e.pointer;
        spot.value = e.localPosition;
      }
    },
    onPointerMove: (e) {
      final p = spot.value;
      if (p != null && (e.localPosition - p).distanceSquared > 64)
        release(e.pointer);
    },
    onPointerUp: (e) => release(e.pointer),
    onPointerCancel: (e) => release(e.pointer),
    child: CustomPaint(
      foregroundPainter: _TouchLightPainter(spot, widget.radius),
      child: widget.child,
    ),
  );
}

class _TouchLightPainter extends CustomPainter {
  _TouchLightPainter(this.spot, this.radius) : super(repaint: spot);
  final ValueNotifier<Offset?> spot;
  final double radius;
  @override
  void paint(Canvas canvas, Size size) {
    final center = spot.value;
    if (center == null || size.isEmpty) return;
    final r = math.min(80.0, size.shortestSide * .95);
    final shape = RRect.fromRectAndRadius(
      Offset.zero & size,
      Radius.circular(radius),
    );
    final paint = Paint()
      ..shader = ui.Gradient.radial(
        center,
        r,
        const [Color(0x54FFFFFF), Color(0x18ABDFFF), Color(0x00FFFFFF)],
        const [0.0, .58, 1.0],
      );
    canvas.drawRRect(shape, paint);
  }

  @override
  bool shouldRepaint(_TouchLightPainter old) =>
      old.spot != spot || old.radius != radius;
}

/// Shared library-backed glass for controls and flexible-height panels.
class ValoraGlassMaterial extends StatelessWidget {
  const ValoraGlassMaterial({
    super.key,
    required this.child,
    required this.radius,
    this.tintOpacity = .18,
    this.blur = 3,
    this.refractionIndex = 1.12,
    this.refractionWidth = 12,
    this.magnification = 1,
    this.lite = false,
    this.tint,
  });

  final Widget child;
  final double radius,
      tintOpacity,
      blur,
      refractionIndex,
      refractionWidth,
      magnification;
  final bool lite;
  final Color? tint;

  @override
  Widget build(BuildContext context) {
    final shape = lge.LiquidGlassShape.roundedRectangle(cornerRadius: radius);
    final color =
        tint ??
        (context.isDark
            ? const Color(0xFF202938).withOpacity(.30 + tintOpacity * .25)
            : Colors.white.withOpacity(.24 + tintOpacity * .4));
    const light = _glassRim;
    if (lite) {
      return lge.LiquidGlassLite(
        shape: shape,
        specular: light,
        color: color,
        blur: blur,
        child: child,
      );
    }
    // A control can overlap another glass surface; it must not share a batch
    // with its parent, or the two surfaces will sample the wrong backdrop.
    return lge.LiquidGlassBatch.exclude(
      child: lge.LiquidGlassLens(
        style: lge.LiquidGlassStyle(
          shape: shape,
          specular: light,
          color: color,
          blur: blur,
          refractionIndex: refractionIndex,
          refractionWidth: refractionWidth,
          magnification: magnification,
        ),
        child: child,
      ),
    );
  }
}

/// Keeps classic blur when glass is disabled, and uses the package for glass.
class ValoraGlassBackdrop extends StatelessWidget {
  const ValoraGlassBackdrop({
    super.key,
    required this.child,
    required this.radius,
    required this.blur,
  });
  final Widget child;
  final double radius, blur;

  @override
  Widget build(BuildContext context) {
    if (valoraUseSceneLiquidGlass(context)) {
      return ValoraGlassMaterial(radius: radius, blur: blur * .4, child: child);
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
        child: child,
      ),
    );
  }
}

class ValoraGlassSheetSurface extends StatelessWidget {
  const ValoraGlassSheetSurface({
    super.key,
    required this.child,
    this.radius = 34,
  });
  final Widget child;
  final double radius;

  @override
  Widget build(BuildContext context) {
    if (!valoraUseSceneLiquidGlass(context)) return child;
    return ValoraGlassMaterial(
      radius: radius,
      blur: 7,
      tint: context.isDark ? const Color(0xE00D2434) : const Color(0xE6FFFFFF),
      child: child,
    );
  }
}

Color _settingsControlAccent(BuildContext context) =>
    context.isDark ? kBrand : const Color(0xFF15628F);

/// A settings slider with the same geometry across motion and glass modes.
class ValoraAdaptiveSlider extends StatelessWidget {
  const ValoraAdaptiveSlider({
    super.key,
    required this.value,
    required this.onChanged,
    this.onChangeStart,
    this.onChangeEnd,
    this.min = 0,
    this.max = 1,
    this.divisions,
    this.semanticLabel,
  });
  final double value, min, max;
  final int? divisions;
  final ValueChanged<double> onChanged;
  final ValueChanged<double>? onChangeStart, onChangeEnd;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final accent = MediaQuery.highContrastOf(context)
        ? _settingsControlAccent(context)
        : kBrand;
    return MergeSemantics(
      child: Semantics(
        label: semanticLabel,
        child: SliderTheme(
          data: SliderTheme.of(context).copyWith(
            trackHeight: 8,
            trackShape: const RoundedRectSliderTrackShape(),
            tickMarkShape: SliderTickMarkShape.noTickMark,
            activeTrackColor: accent,
            inactiveTrackColor: context.isDark
                ? const Color(0xFF334D60)
                : const Color(0xFFE9EFF4),
            thumbColor: Colors.white,
            thumbShape: const RoundSliderThumbShape(
              enabledThumbRadius: 12,
              elevation: 3,
              pressedElevation: 5,
            ),
            overlayShape: const RoundSliderOverlayShape(overlayRadius: 24),
            overlayColor: accent.withValues(alpha: .18),
            showValueIndicator: ShowValueIndicator.never,
          ),
          child: Slider(
            value: value,
            min: min,
            max: max,
            divisions: divisions,
            onChanged: onChanged,
            onChangeStart: onChangeStart,
            onChangeEnd: onChangeEnd,
            semanticFormatterCallback: (v) =>
                '${(max == min ? 0 : (v - min) / (max - min) * 100).round()}%',
          ),
        ),
      ),
    );
  }
}

/// Lightweight fallback for ordinary small controls.
///
/// True shader glass is used only for scene-level surfaces such as the bottom Dock
/// and large floating save buttons. Small controls deliberately keep this soft
/// Gaussian fallback so they do not create many background capture surfaces.
class _StaticValoraGlassSurface extends StatelessWidget {
  final double radius;
  final double tintOpacity;
  final double blurSigma;
  final double widthHint;
  final Widget child;

  const _StaticValoraGlassSurface({
    required this.radius,
    required this.tintOpacity,
    required this.blurSigma,
    required this.widthHint,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    final dark = context.isDark;
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: BackdropFilter(
        filter: ImageFilter.blur(
          sigmaX: math.max(8.0, blurSigma * 8.0),
          sigmaY: math.max(8.0, blurSigma * 8.0),
        ),
        child: CustomPaint(
          painter: _ValoraLiquidRimPainter(
            dark: dark,
            radius: radius,
            borderColor: Colors.white,
            fillOpacity: tintOpacity,
            widthHint: widthHint,
          ),
          child: child,
        ),
      ),
    );
  }
}

class _ValoraLiquidRimPainter extends CustomPainter {
  final bool dark;
  final double radius;
  final Color borderColor;
  final double fillOpacity;
  final double widthHint;
  const _ValoraLiquidRimPainter({
    required this.dark,
    required this.radius,
    required this.borderColor,
    this.fillOpacity = .18,
    this.widthHint = 120,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final rect = Offset.zero & size;
    final rr = RRect.fromRectAndRadius(
      rect.deflate(.6),
      Radius.circular(radius),
    );

    final body = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: dark
            ? [
                Colors.white.withOpacity(.075 + fillOpacity * .14),
                Colors.white.withOpacity(.032),
                Colors.white.withOpacity(.052),
              ]
            : [
                Colors.white.withOpacity(.30 + fillOpacity * .42),
                Colors.white.withOpacity(.14 + fillOpacity * .12),
                const Color(0xFFEAF8FF).withOpacity(.16 + fillOpacity * .20),
              ],
        stops: const [0, .56, 1],
      ).createShader(rect);
    canvas.drawRRect(rr, body);

    final causticRect = Rect.fromLTWH(
      size.width * .07,
      0,
      size.width * .88,
      size.height * .56,
    );
    final caustic = Paint()
      ..shader = RadialGradient(
        center: const Alignment(-.62, -.92),
        radius: 1.0,
        colors: [
          Colors.white.withOpacity(dark ? .16 : .34),
          Colors.white.withOpacity(dark ? .04 : .10),
          Colors.transparent,
        ],
        stops: const [0, .36, 1],
      ).createShader(causticRect);
    canvas.drawRRect(
      RRect.fromRectAndRadius(causticRect, Radius.circular(radius)),
      caustic,
    );

    final outer = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = size.shortestSide < 36 ? 1.05 : 1.35
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: dark
            ? [
                Colors.white.withOpacity(.30),
                Colors.white.withOpacity(.09),
                Colors.white.withOpacity(.040),
                Colors.white.withOpacity(.16),
              ]
            : [
                Colors.white.withOpacity(.58),
                const Color(0xFFCFEFFF).withOpacity(.26),
                const Color(0xFF7CC6F2).withOpacity(.08),
                Colors.white.withOpacity(.42),
              ],
        stops: const [0, .35, .72, 1],
      ).createShader(rect);
    canvas.drawRRect(rr, outer);

    final inner = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = .7
      ..color = borderColor.withOpacity(dark ? .22 : .30);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        rect.deflate(2.0),
        Radius.circular(math.max(0, radius - 2)),
      ),
      inner,
    );

    final isWidePill = widthHint > size.height * 2.4;
    final spec = Rect.fromLTWH(
      size.width * .16,
      2.2,
      size.width * (isWidePill ? .42 : .54),
      math.max(1.2, size.height * (isWidePill ? .035 : .055)),
    );
    final shine = Paint()
      ..shader = LinearGradient(
        begin: Alignment.centerLeft,
        end: Alignment.centerRight,
        colors: [
          Colors.transparent,
          Colors.white.withOpacity(dark ? .10 : .24),
          Colors.white.withOpacity(dark ? .03 : .07),
          Colors.transparent,
        ],
        stops: const [0, .28, .72, 1],
      ).createShader(spec);
    canvas.drawRRect(
      RRect.fromRectAndRadius(spec, const Radius.circular(999)),
      shine,
    );

    final lower = Rect.fromLTWH(
      size.width * .12,
      size.height - 4.7,
      size.width * .76,
      2.4,
    );
    final bottom = Paint()
      ..shader = LinearGradient(
        begin: Alignment.centerLeft,
        end: Alignment.centerRight,
        colors: [
          Colors.transparent,
          const Color(0xFF7CC6F2).withOpacity(dark ? .04 : .055),
          Colors.white.withOpacity(dark ? .03 : .075),
          Colors.transparent,
        ],
      ).createShader(lower);
    canvas.drawRRect(
      RRect.fromRectAndRadius(lower, const Radius.circular(999)),
      bottom,
    );
  }

  @override
  bool shouldRepaint(covariant _ValoraLiquidRimPainter oldDelegate) {
    return oldDelegate.dark != dark ||
        oldDelegate.radius != radius ||
        oldDelegate.borderColor != borderColor ||
        oldDelegate.fillOpacity != fillOpacity ||
        oldDelegate.widthHint != widthHint;
  }
}

class ValoraGlassIconButton extends StatefulWidget {
  final IconData icon;
  final VoidCallback onTap;
  final double size;
  final String? tooltip;
  final String? semanticLabel;
  final Color? iconColor;
  const ValoraGlassIconButton({
    super.key,
    required this.icon,
    required this.onTap,
    this.size = 44,
    this.tooltip,
    this.semanticLabel,
    this.iconColor,
  });

  @override
  State<ValoraGlassIconButton> createState() => _ValoraGlassIconButtonState();
}

class _ValoraGlassIconButtonState extends State<ValoraGlassIconButton> {
  bool down = false;

  @override
  Widget build(BuildContext context) {
    final label = widget.semanticLabel ?? widget.tooltip;
    final button = ValoraMinimumTouchTarget(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        excludeFromSemantics: label != null,
        onTapDown: (_) => setState(() => down = true),
        onTapCancel: () => setState(() => down = false),
        onTapUp: (_) => setState(() => down = false),
        onTap: () {
          lightHaptic();
          widget.onTap();
        },
        child: Center(
          child: _ValoraPressFeedback(
            pressed: down,
            child: ValoraLiquidGlassSurface(
              width: widget.size,
              height: widget.size,
              radius: widget.size / 2,
              circular: true,
              distortion: .125,
              distortionWidth: 26,
              blurSigma: .55,
              tintOpacity: context.isDark ? .12 : .24,
              child: Icon(
                widget.icon,
                size: widget.size * .50,
                color:
                    widget.iconColor ??
                    (context.isDark
                        ? Colors.white.withOpacity(.92)
                        : kText.withOpacity(.90)),
              ),
            ),
          ),
        ),
      ),
    );
    final accessibleButton = label == null
        ? button
        : Semantics(
            button: true,
            label: label,
            onTap: widget.onTap,
            child: button,
          );
    if (widget.tooltip == null) return accessibleButton;
    return Tooltip(
      message: widget.tooltip!,
      excludeFromSemantics: true,
      child: accessibleButton,
    );
  }
}

class LogoMark extends StatelessWidget {
  final double size;
  const LogoMark({super.key, this.size = 64});
  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(size * .24),
    child: Image.asset(
      'assets/images/app_icon.png',
      width: size,
      height: size,
      fit: BoxFit.cover,
      errorBuilder: (_, __, ___) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: kBrand.withOpacity(.72),
          borderRadius: BorderRadius.circular(size * .24),
        ),
        child: Center(
          child: Icon(
            Icons.inventory_2_rounded,
            size: size * .52,
            color: kBrandInk,
          ),
        ),
      ),
    ),
  );
}

class MissingPage extends StatelessWidget {
  final String title;
  const MissingPage({super.key, required this.title});
  @override
  Widget build(BuildContext context) => GradientScaffold(
    child: SafeArea(
      child: Stack(
        children: [
          Center(child: Text(title)),
          GlobalBackButton(
            onTap: () {
              lightHaptic();
              Navigator.pop(context);
            },
          ),
        ],
      ),
    ),
  );
}

class Valora3DIconSpec {
  final String emoji;
  final Color a;
  final Color b;
  final Color c;
  final String label;
  final IconData? glyph;
  const Valora3DIconSpec(
    this.emoji,
    this.a,
    this.b,
    this.c,
    this.label, [
    this.glyph,
  ]) : sticker = null,
       english = null;

  final String? sticker;
  final String? english;
  const Valora3DIconSpec.symbol(
    this.label,
    this.english,
    this.glyph,
    this.a,
    this.b,
    this.c,
  ) : emoji = '',
      sticker = null;
  const Valora3DIconSpec.decal(this.label, this.sticker, this.b)
    : glyph = null,
      english = null,
      emoji = '',
      a = Colors.white,
      c = Colors.black;

  Widget stickerImage(double side) => Image.asset(
    'assets/stickers/$sticker.webp',
    width: side,
    height: side,
    fit: BoxFit.contain,
    cacheWidth: side <= 54 ? 160 : null,
    excludeFromSemantics: true,
  );

  String get localizedLabel {
    if (english != null && _activeLocale.languageCode == 'en') return english!;
    final name = sticker;
    if (name != null && _activeLocale.languageCode == 'en') {
      return _stickerCatalog[name]!.$2;
    }
    return tl(label);
  }
}

List<String> _stickersIn([String? group]) => [
  for (final entry in _stickerCatalog.entries)
    if (group == null || entry.value.$3 == group) 'z3d:decal_${entry.key}',
];

Valora3DIconSpec _symbolSpec((String, String, String, IconData) row) {
  final (light, base, ink) = switch (row.$3) {
    '交通' => (0xffe2f5f1, 0xff92d7c9, 0xff245950),
    '穿搭' || '生活' => (0xffffece0, 0xffefb999, 0xff783e33),
    '娱乐' => (0xfff3ebff, 0xffc8b4ee, 0xff57407a),
    '价值' => (0xfffff4cd, 0xffeccb80, 0xff74501b),
    _ => (0xffe4f3ff, 0xff9ac8ed, 0xff254f72),
  };
  return Valora3DIconSpec.symbol(
    row.$1,
    row.$2,
    row.$4,
    Color(light),
    Color(base),
    Color(ink),
  );
}

final Map<String, Valora3DIconSpec> kThreeDIconSpecs = {
  for (final entry in _extraIcons.entries) entry.key: _symbolSpec(entry.value),
  for (final entry in _stickerCatalog.entries)
    'z3d:decal_${entry.key}': Valora3DIconSpec.decal(
      entry.value.$1,
      entry.key,
      const Color(0xffc4d7ec),
    ),
  'z3d:box': Valora3DIconSpec(
    '📦',
    Color(0xFFFFE2B8),
    Color(0xFFC47A3E),
    Color(0xFF9A5A30),
    '纸箱',
  ),
  'z3d:phone': Valora3DIconSpec(
    '📱',
    Color(0xFFDFF5FF),
    Color(0xFF7CC6F2),
    Color(0xFF4866D8),
    '手机',
  ),
  'z3d:laptop': Valora3DIconSpec(
    '💻',
    Color(0xFFEAF2FF),
    Color(0xFF9BB9E9),
    Color(0xFF55677E),
    '电脑',
  ),
  'z3d:camera': Valora3DIconSpec(
    '📷',
    Color(0xFFEFE9FF),
    Color(0xFFA899F0),
    Color(0xFF50446A),
    '相机',
  ),
  'z3d:headphone': Valora3DIconSpec(
    '🎧',
    Color(0xFFEDEFFF),
    Color(0xFFBAC1F7),
    Color(0xFF454A5D),
    '耳机',
  ),
  'z3d:earbuds': Valora3DIconSpec(
    '🎧',
    Color(0xFFE3F5FF),
    Color(0xFF85B8DD),
    Color(0xFF285575),
    '蓝牙耳机',
    Icons.earbuds_rounded,
  ),
  'z3d:fitness_band': Valora3DIconSpec(
    '⌚',
    Color(0xFFDEF9F0),
    Color(0xFF7AD0AA),
    Color(0xFF325F56),
    '运动手环',
    Icons.watch_outlined,
  ),
  'z3d:speaker': Valora3DIconSpec(
    '🔊',
    Color(0xFFFFEADF),
    Color(0xFFEAB08E),
    Color(0xFF753F3C),
    '音箱',
    Icons.speaker_rounded,
  ),
  'z3d:watch': Valora3DIconSpec(
    '⌚',
    Color(0xFFF2F6FF),
    Color(0xFFB7C7E8),
    Color(0xFF374151),
    '手表',
  ),
  'z3d:game': Valora3DIconSpec(
    '🎮',
    Color(0xFFE9FFF4),
    Color(0xFF99E5B9),
    Color(0xFF3B4A55),
    '游戏机',
  ),
  'z3d:car': Valora3DIconSpec(
    '🚗',
    Color(0xFFFFF1F0),
    Color(0xFFFF9285),
    Color(0xFFE34B43),
    '汽车',
  ),
  'z3d:house': Valora3DIconSpec(
    '🏠',
    Color(0xFFEFFFF7),
    Color(0xFF95E2C4),
    Color(0xFF517C6A),
    '房产',
  ),
  'z3d:bag': Valora3DIconSpec(
    '🎒',
    Color(0xFFFFF4D8),
    Color(0xFFFFD166),
    Color(0xFF945D2C),
    '背包',
  ),
  'z3d:suitcase': Valora3DIconSpec(
    '🧳',
    Color(0xFFFFEBD7),
    Color(0xFFD98C56),
    Color(0xFF7B4C31),
    '行李箱',
  ),
  'z3d:diamond': Valora3DIconSpec(
    '💎',
    Color(0xFFE6FAFF),
    Color(0xFF8CE4FF),
    Color(0xFF2D8FB7),
    '宝石',
  ),
  'z3d:coin': Valora3DIconSpec(
    '🪙',
    Color(0xFFFFF4BF),
    Color(0xFFF5B94B),
    Color(0xFF98611C),
    '硬币',
  ),
  'z3d:wallet': Valora3DIconSpec(
    '👛',
    Color(0xFFFFE6F3),
    Color(0xFFFF9CCF),
    Color(0xFF974C71),
    '钱包',
  ),
  'z3d:card': Valora3DIconSpec(
    '💳',
    Color(0xFFEAF7FF),
    Color(0xFF7EC8F5),
    Color(0xFF315E86),
    '银行卡',
  ),
  'z3d:receipt': Valora3DIconSpec(
    '🧾',
    Color(0xFFFFFFFF),
    Color(0xFFD7E4F1),
    Color(0xFF8192A5),
    '票据',
  ),
  'z3d:printer': Valora3DIconSpec(
    '🖨️',
    Color(0xFFF0ECFF),
    Color(0xFFBBAAF7),
    Color(0xFF675E7F),
    '打印机',
  ),
  'z3d:keyboard': Valora3DIconSpec(
    '⌨️',
    Color(0xFFF0F2F7),
    Color(0xFFC6CCD8),
    Color(0xFF626A7A),
    '键盘',
  ),
  'z3d:mouse': Valora3DIconSpec(
    '🖱️',
    Color(0xFFF6F0FF),
    Color(0xFFC5ACEB),
    Color(0xFF70647E),
    '鼠标',
  ),
  'z3d:monitor': Valora3DIconSpec(
    '🖥️',
    Color(0xFFEAF6FF),
    Color(0xFF8CCCF3),
    Color(0xFF42677E),
    '显示器',
  ),
  'z3d:tv': Valora3DIconSpec(
    '📺',
    Color(0xFFE8F4FF),
    Color(0xFF77B7EE),
    Color(0xFF414F5F),
    '电视',
  ),
  'z3d:router': Valora3DIconSpec(
    '📡',
    Color(0xFFE8FFF5),
    Color(0xFF7CE2B5),
    Color(0xFF357A64),
    '路由器',
  ),
  'z3d:battery': Valora3DIconSpec(
    '🔋',
    Color(0xFFEFFFF0),
    Color(0xFF8DEB70),
    Color(0xFF427D35),
    '电池',
  ),
  'z3d:plug': Valora3DIconSpec(
    '🔌',
    Color(0xFFF1F3F8),
    Color(0xFFB6BED0),
    Color(0xFF6A7282),
    '充电器',
  ),
  'z3d:bulb': Valora3DIconSpec(
    '💡',
    Color(0xFFFFF7D7),
    Color(0xFFFFD45A),
    Color(0xFFB87C2D),
    '灯具',
  ),
  'z3d:fridge': Valora3DIconSpec(
    '🧊',
    Color(0xFFE8FBFF),
    Color(0xFF8EDAEF),
    Color(0xFF5B97AE),
    '冰箱',
  ),
  'z3d:washer': Valora3DIconSpec(
    '🧺',
    Color(0xFFFFF1DF),
    Color(0xFFE7B26F),
    Color(0xFF8B6A42),
    '洗衣',
  ),
  'z3d:broom': Valora3DIconSpec(
    '🧹',
    Color(0xFFFFF4D8),
    Color(0xFFEBBE69),
    Color(0xFF83613B),
    '清洁',
  ),
  'z3d:plant': Valora3DIconSpec(
    '🪴',
    Color(0xFFEFFFF3),
    Color(0xFF7EDD91),
    Color(0xFF4A7B50),
    '绿植',
  ),
  'z3d:sofa': Valora3DIconSpec(
    '🛋️',
    Color(0xFFFFEFE8),
    Color(0xFFEAA98F),
    Color(0xFF93644F),
    '沙发',
  ),
  'z3d:bed': Valora3DIconSpec(
    '🛏️',
    Color(0xFFEAF0FF),
    Color(0xFFA8B8F4),
    Color(0xFF65729A),
    '床',
  ),
  'z3d:chair': Valora3DIconSpec(
    '🪑',
    Color(0xFFFFEAD7),
    Color(0xFFDDA16E),
    Color(0xFF7B563F),
    '椅子',
  ),
  'z3d:shoe': Valora3DIconSpec(
    '👟',
    Color(0xFFEAF9FF),
    Color(0xFF80D2EF),
    Color(0xFF396F83),
    '鞋',
  ),
  'z3d:shirt': Valora3DIconSpec(
    '👕',
    Color(0xFFEAF3FF),
    Color(0xFF79B7EF),
    Color(0xFF416E95),
    '衣服',
  ),
  'z3d:glasses': Valora3DIconSpec(
    '👓',
    Color(0xFFF0F4F8),
    Color(0xFFC8D3DE),
    Color(0xFF4B5563),
    '眼镜',
  ),
  'z3d:ring': Valora3DIconSpec(
    '💍',
    Color(0xFFF7F0FF),
    Color(0xFFCA9CFF),
    Color(0xFF7751A6),
    '戒指',
  ),
  'z3d:book': Valora3DIconSpec(
    '📚',
    Color(0xFFFFEAEF),
    Color(0xFFF18CA6),
    Color(0xFF8A4B62),
    '书籍',
  ),
  'z3d:music': Valora3DIconSpec(
    '🎵',
    Color(0xFFE9E9FF),
    Color(0xFF9D9CF4),
    Color(0xFF5554A4),
    '音乐',
  ),
  'z3d:guitar': Valora3DIconSpec(
    '🎸',
    Color(0xFFFFECD8),
    Color(0xFFE39A55),
    Color(0xFF8A5634),
    '乐器',
  ),
  'z3d:ball': Valora3DIconSpec(
    '🏀',
    Color(0xFFFFE6C9),
    Color(0xFFFF9E3D),
    Color(0xFF9B501B),
    '篮球',
  ),
  'z3d:bike': Valora3DIconSpec(
    '🚲',
    Color(0xFFEFFFF8),
    Color(0xFF7FDCBD),
    Color(0xFF407766),
    '单车',
  ),
  'z3d:flight': Valora3DIconSpec(
    '✈️',
    Color(0xFFEAF6FF),
    Color(0xFF8CC8EC),
    Color(0xFF456E8A),
    '旅行',
  ),
  'z3d:trophy': Valora3DIconSpec(
    '🏆',
    Color(0xFFFFF2C0),
    Color(0xFFF5BA42),
    Color(0xFF9A641C),
    '奖杯',
  ),
  'z3d:magic': Valora3DIconSpec(
    '🪄',
    Color(0xFFF6ECFF),
    Color(0xFFC98CFF),
    Color(0xFF8052A8),
    '魔法',
  ),
  'z3d:target': Valora3DIconSpec(
    '🎯',
    Color(0xFFFFEAE9),
    Color(0xFFFF8F86),
    Color(0xFFB4433D),
    '目标',
  ),
  'z3d:clock': Valora3DIconSpec(
    '⏰',
    Color(0xFFFFF5E2),
    Color(0xFFFFC56C),
    Color(0xFFAA7232),
    '闹钟',
  ),
  'z3d:tools': Valora3DIconSpec(
    '🧰',
    Color(0xFFFFEBE0),
    Color(0xFFEAA070),
    Color(0xFF7C4A32),
    '工具箱',
  ),
  'z3d:gift': Valora3DIconSpec(
    '🎁',
    Color(0xFFFFEAF3),
    Color(0xFFFF96C4),
    Color(0xFF9D4A70),
    '礼物',
  ),
  'z3d:jar': Valora3DIconSpec(
    '🫙',
    Color(0xFFEFFFFA),
    Color(0xFF9FEBD5),
    Color(0xFF5C9485),
    '罐子',
  ),
  'z3d:tablet': Valora3DIconSpec(
    '📱',
    Color(0xFFE8F5FF),
    Color(0xFF8FD3F7),
    Color(0xFF4E7EA0),
    '平板',
    Icons.tablet_mac_rounded,
  ),
  'z3d:server': Valora3DIconSpec(
    '🗄️',
    Color(0xFFEFF4FA),
    Color(0xFFB4C3D8),
    Color(0xFF66758C),
    '服务器',
  ),
  'z3d:microphone': Valora3DIconSpec(
    '🎙️',
    Color(0xFFF0F4FF),
    Color(0xFFAABAF3),
    Color(0xFF56658A),
    '麦克风',
  ),
  'z3d:drone': Valora3DIconSpec(
    '🚁',
    Color(0xFFEAF6FF),
    Color(0xFF9CD2F1),
    Color(0xFF51748A),
    '无人机',
  ),
  'z3d:coffee': Valora3DIconSpec(
    '☕',
    Color(0xFFFFF1E3),
    Color(0xFFD9A06E),
    Color(0xFF7B4C30),
    '咖啡',
  ),
  'z3d:tea': Valora3DIconSpec(
    '🍵',
    Color(0xFFEFFFF3),
    Color(0xFF8EDC9A),
    Color(0xFF517A55),
    '茶具',
  ),
  'z3d:toy': Valora3DIconSpec(
    '🧸',
    Color(0xFFFFEAD8),
    Color(0xFFE6A66F),
    Color(0xFF8B5D3D),
    '玩具',
  ),
  'z3d:art': Valora3DIconSpec(
    '🎨',
    Color(0xFFFFF0FB),
    Color(0xFFFFA8DC),
    Color(0xFF925A88),
    '艺术',
  ),
  'z3d:camp': Valora3DIconSpec(
    '⛺',
    Color(0xFFFFF3DB),
    Color(0xFFE7B967),
    Color(0xFF7D673D),
    '露营',
  ),
  'z3d:fishing': Valora3DIconSpec(
    '🎣',
    Color(0xFFEAFBFF),
    Color(0xFF8FDCEC),
    Color(0xFF4F7D89),
    '钓具',
  ),
  'z3d:ski': Valora3DIconSpec(
    '🎿',
    Color(0xFFEAF5FF),
    Color(0xFF9BC8F0),
    Color(0xFF496B88),
    '滑雪',
  ),
  'z3d:pet': Valora3DIconSpec(
    '🐾',
    Color(0xFFFFF1E8),
    Color(0xFFE8AE8D),
    Color(0xFF7B5A4B),
    '宠物',
  ),
  'z3d:medical': Valora3DIconSpec(
    '💊',
    Color(0xFFFFEFF2),
    Color(0xFFFF9AAA),
    Color(0xFF9A4F5E),
    '医药',
  ),
  'z3d:cosmetic': Valora3DIconSpec(
    '💄',
    Color(0xFFFFEAF2),
    Color(0xFFFF8DBB),
    Color(0xFF98506D),
    '美妆',
  ),
  'z3d:key': Valora3DIconSpec(
    '🔑',
    Color(0xFFFFF5D8),
    Color(0xFFEEC667),
    Color(0xFF9A742D),
    '钥匙',
  ),
  'z3d:lock': Valora3DIconSpec(
    '🔐',
    Color(0xFFFFF0C8),
    Color(0xFFDDB24F),
    Color(0xFF7B622D),
    '锁具',
  ),
  'z3d:briefcase': Valora3DIconSpec(
    '💼',
    Color(0xFFFFEAD8),
    Color(0xFFBD7F55),
    Color(0xFF70442F),
    '公文包',
  ),
  'z3d:pen': Valora3DIconSpec(
    '🖋️',
    Color(0xFFEFF4FF),
    Color(0xFFAEBCE8),
    Color(0xFF4F5B78),
    '钢笔',
  ),
  'z3d:lab': Valora3DIconSpec(
    '🔬',
    Color(0xFFEFFCFF),
    Color(0xFF9CE6EF),
    Color(0xFF4D7B83),
    '实验',
  ),
  'z3d:ticket': Valora3DIconSpec(
    '🎫',
    Color(0xFFFFF0E4),
    Color(0xFFFFB67D),
    Color(0xFF986039),
    '票券',
  ),
};

const Map<String, List<String>> kAlbumIconLibrary = {
  '相册': [
    '🖼️',
    '📸',
    '🌄',
    '🌇',
    '🌃',
    '🌌',
    '🏞️',
    '🏙️',
    '🏡',
    '🎞️',
    '🧾',
    '🗂️',
    '📋',
    '🧷',
    '🔖',
    '🏷️',
    '🛍️',
    '🎁',
    '🧸',
    '🪆',
  ],
  '票据': [
    '🧾',
    '📄',
    '📃',
    '📑',
    '🧮',
    '💳',
    '💵',
    '💴',
    '💶',
    '💷',
    '🪙',
    '🏦',
    '🏧',
    '📊',
    '📈',
  ],
  '风景': [
    '🌄',
    '🌅',
    '🌇',
    '🌆',
    '🌃',
    '🌌',
    '🌉',
    '🌁',
    '🏞️',
    '🏖️',
    '🏝️',
    '🏜️',
    '🏕️',
    '⛰️',
    '🌋',
    '🌊',
    '🌲',
    '🌳',
  ],
  '质感': [
    '◻️',
    '◼️',
    '⬜',
    '⬛',
    '⚪',
    '⚫',
    '🔘',
    '💠',
    '🔹',
    '🔸',
    '🟦',
    '🟩',
    '🟨',
    '🟧',
    '🟪',
    '🟫',
  ],
  '生活': [
    '☕',
    '🍵',
    '🧋',
    '🍽️',
    '🥣',
    '🍳',
    '🫖',
    '🧴',
    '🪥',
    '🧼',
    '🪒',
    '🧹',
    '🧺',
    '🪣',
    '🪴',
  ],
};

const _emojiGroups = <String, List<String>>{
  '全部': [
    '📦',
    '✨',
    '⭐',
    '💫',
    '🌟',
    '💎',
    '❤️',
    '🧡',
    '💛',
    '💚',
    '💙',
    '💜',
    '🖤',
    '🤍',
    '🤎',
    '🔥',
    '⚡',
    '🌈',
    '☁️',
    '☀️',
    '🌙',
    '🌍',
    '🎯',
    '🏆',
    '🎁',
    '🧸',
    '🪄',
    '🔮',
    '🧿',
    '🪙',
    '💳',
    '💰',
    '💵',
    '💴',
    '💶',
    '💷',
    '🧾',
    '📌',
    '🔖',
    '🏷️',
    '🗃️',
    '🗂️',
    '🧰',
    '🧱',
    '🧵',
    '🪡',
    '🧶',
    '🧩',
    '🪩',
    '🔐',
    '🛡️',
    '📈',
    '📊',
  ],
  '数码': [
    '📱',
    '📲',
    '☎️',
    '📞',
    '📟',
    '💻',
    '🖥️',
    '🖨️',
    '⌨️',
    '🖱️',
    '🖲️',
    '💽',
    '💾',
    '💿',
    '📀',
    '📷',
    '📸',
    '📹',
    '🎥',
    '📺',
    '📻',
    '🎧',
    '🎙️',
    '🎚️',
    '🎛️',
    '🕹️',
    '🎮',
    '⌚',
    '🔋',
    '🪫',
    '🔌',
    '📡',
    '🛰️',
    '💡',
    '🔦',
    '📠',
    '🎦',
    '📼',
    '🔍',
    '🔎',
    '📶',
    '🪪',
    '🧮',
    '🎬',
    '📽️',
    '🔊',
    '📢',
    '🎤',
  ],
  '电器': [
    '🧊',
    '🧺',
    '🧹',
    '🧽',
    '🪣',
    '🧯',
    '🛁',
    '🚿',
    '🧴',
    '🪥',
    '🧼',
    '🪒',
    '🪭',
    '💡',
    '🔦',
    '🔋',
    '🪫',
    '🔌',
    '🍳',
    '🥘',
    '🫕',
    '🫖',
    '☕',
    '🥤',
    '🧋',
    '🍽️',
    '🥣',
    '🥄',
    '🔪',
    '🧂',
    '🧰',
    '🛠️',
    '🧲',
    '⏲️',
    '⏰',
    '🕰️',
    '🛢️',
    '🌡️',
    '🪠',
  ],
  '家居': [
    '🏠',
    '🏡',
    '🏘️',
    '🏢',
    '🏬',
    '🛋️',
    '🪑',
    '🛏️',
    '🚪',
    '🪟',
    '🪞',
    '🖼️',
    '🪴',
    '🌵',
    '🌱',
    '🌿',
    '🕯️',
    '🧸',
    '🪆',
    '🧺',
    '🪜',
    '🧱',
    '🧹',
    '🧽',
    '🧴',
    '🛁',
    '🚿',
    '🛎️',
    '🛗',
    '🧻',
    '🚽',
    '🧷',
    '🧯',
    '🛒',
    '🚰',
    '🏺',
    '🪣',
    '🛢️',
    '🗝️',
    '🔑',
  ],
  '交通': [
    '🚗',
    '🚕',
    '🚙',
    '🚌',
    '🚎',
    '🏎️',
    '🚓',
    '🚑',
    '🚒',
    '🚚',
    '🚛',
    '🚜',
    '🚲',
    '🛴',
    '🛵',
    '🏍️',
    '🚄',
    '🚅',
    '🚆',
    '🚇',
    '🚊',
    '✈️',
    '🛫',
    '🛬',
    '🚁',
    '⛵',
    '🚤',
    '🛥️',
    '🧳',
    '🛞',
    '🚐',
    '🚘',
    '🚖',
    '🚍',
    '🚃',
    '🚋',
    '🚝',
    '🚞',
    '🚡',
    '🚠',
    '🛺',
    '🛻',
    '🛶',
    '🛳️',
    '🛩️',
    '🛸',
    '🚀',
    '🚂',
    '🛟',
    '⛽',
    '🚦',
  ],
  '穿搭': [
    '🎒',
    '👜',
    '👛',
    '💼',
    '🧳',
    '👟',
    '🥾',
    '👠',
    '🥿',
    '👞',
    '🩴',
    '🧢',
    '👒',
    '🎩',
    '🎓',
    '👑',
    '👓',
    '🕶️',
    '🥽',
    '⌚',
    '💍',
    '📿',
    '👕',
    '👖',
    '🧥',
    '🥼',
    '🦺',
    '👗',
    '👔',
    '🧣',
    '🧤',
    '🧦',
    '👘',
    '🥻',
    '🩱',
    '👙',
    '🩳',
    '🩲',
    '👚',
    '👡',
    '👢',
    '🩰',
    '🎀',
    '👝',
    '🛍️',
    '💄',
    '💅',
    '🧴',
  ],
  '娱乐': [
    '🎮',
    '🕹️',
    '🎧',
    '🎤',
    '🎹',
    '🎸',
    '🎻',
    '🥁',
    '🎷',
    '🎺',
    '🪗',
    '🪕',
    '🎬',
    '🎞️',
    '🎥',
    '📚',
    '📖',
    '🖊️',
    '✒️',
    '🖋️',
    '🧩',
    '🎲',
    '🃏',
    '♟️',
    '🎯',
    '🎳',
    '🎨',
    '🖌️',
    '🪄',
    '🪩',
    '🎠',
    '🎡',
    '🎢',
    '🎪',
    '🪀',
    '🎭',
    '🎫',
    '🪁',
    '🪘',
    '🎰',
    '🎼',
    '🎵',
    '🎶',
    '📺',
    '🎩',
  ],
  '运动': [
    '⚽',
    '🏀',
    '🏈',
    '⚾',
    '🥎',
    '🎾',
    '🏐',
    '🏉',
    '🥏',
    '🎱',
    '🪀',
    '🏓',
    '🏸',
    '🥅',
    '🏒',
    '🏑',
    '🥍',
    '🏏',
    '🛹',
    '🛼',
    '⛸️',
    '🥊',
    '🥋',
    '🎽',
    '⛳',
    '🎣',
    '🤿',
    '🏹',
    '⛷️',
    '🏂',
    '🪂',
    '🏄',
    '🏋️',
    '🚣',
    '🏊',
    '🧗',
    '🎿',
    '🥌',
    '🎳',
    '🏇',
    '🏌️',
    '🚴',
    '🥇',
    '🪁',
  ],
  '收藏': [
    '💎',
    '🪙',
    '🏆',
    '🎖️',
    '🏅',
    '🥇',
    '🥈',
    '🥉',
    '📷',
    '⌚',
    '🧸',
    '🪆',
    '🖼️',
    '📚',
    '🧿',
    '🔮',
    '🪄',
    '🧬',
    '🧭',
    '🗿',
    '⚱️',
    '🪩',
    '🎟️',
    '🎫',
    '🖋️',
    '🪶',
    '🏺',
    '🧧',
    '💌',
    '📜',
    '🏵️',
    '🗝️',
    '🪅',
    '🏮',
    '🎐',
    '🪭',
    '🏰',
    '🗽',
    '🗼',
    '🪨',
  ],
  '办公': [
    '📚',
    '📖',
    '📕',
    '📗',
    '📘',
    '📙',
    '📓',
    '📔',
    '📒',
    '🗒️',
    '📄',
    '📃',
    '📑',
    '📋',
    '📁',
    '📂',
    '🗂️',
    '🗃️',
    '✏️',
    '🖊️',
    '🖋️',
    '✒️',
    '🖌️',
    '📎',
    '🖇️',
    '📌',
    '📍',
    '📏',
    '📐',
    '🧮',
  ],
  '食品': [
    '🍎',
    '🍊',
    '🍋',
    '🍌',
    '🍉',
    '🍇',
    '🍓',
    '🫐',
    '🍒',
    '🍑',
    '🥭',
    '🍍',
    '🥥',
    '🥝',
    '🍅',
    '🥑',
    '🥦',
    '🥕',
    '🌽',
    '🥐',
    '🍞',
    '🥖',
    '🧀',
    '🍗',
    '🍔',
    '🍟',
    '🍕',
    '🍣',
    '🍰',
    '🍫',
    '☕',
    '🧋',
  ],
  '工具': [
    '🔧',
    '🔨',
    '⚒️',
    '🛠️',
    '⛏️',
    '🪓',
    '🪚',
    '🪛',
    '🔩',
    '⚙️',
    '🗜️',
    '🧰',
    '🧲',
    '🪜',
    '🪝',
    '⛓️',
    '🧵',
    '🪡',
    '🧶',
    '🪢',
    '🧱',
    '🔦',
    '🔐',
    '🛡️',
  ],
  '医疗': [
    '🩺',
    '🩻',
    '🩹',
    '🩼',
    '🦽',
    '🦼',
    '🦯',
    '💉',
    '💊',
    '🩸',
    '🧬',
    '🦷',
    '🥽',
    '🧪',
    '🧫',
    '🔬',
    '⚗️',
    '🌡️',
    '🧴',
    '🧼',
  ],
  '宠物': [
    '🐱',
    '🐶',
    '🐹',
    '🐰',
    '🐢',
    '🦜',
    '🐠',
    '🦎',
    '🐈',
    '🐕',
    '🦮',
    '🐾',
    '🦴',
    '🧶',
    '🐟',
    '🦔',
    '🦆',
    '🐴',
  ],
  '户外': [
    '⛺',
    '🏕️',
    '⛱️',
    '🧭',
    '🔭',
    '🥾',
    '🗺️',
    '🪵',
    '🔥',
    '🛶',
    '🏞️',
    '🏖️',
    '🏔️',
    '🏝️',
    '☂️',
    '🌂',
    '🕶️',
    '🎒',
    '🥽',
    '🎣',
  ],
};

final Map<String, List<String>> kEmojiIconLibrary = {
  '全部': _emojiGroups.values
      .expand((group) => group)
      .toSet()
      .toList(growable: false),
  for (final entry in _emojiGroups.entries)
    if (entry.key != '全部') entry.key: entry.value,
};

const _legacyGroups = <String, List<String>>{
  '全部': [
    'z3d:box',
    'z3d:phone',
    'z3d:laptop',
    'z3d:camera',
    'z3d:headphone',
    'z3d:earbuds',
    'z3d:fitness_band',
    'z3d:speaker',
    'z3d:watch',
    'z3d:game',
    'z3d:car',
    'z3d:house',
    'z3d:bag',
    'z3d:suitcase',
    'z3d:diamond',
    'z3d:coin',
    'z3d:wallet',
    'z3d:card',
    'z3d:receipt',
    'z3d:printer',
    'z3d:keyboard',
    'z3d:mouse',
    'z3d:monitor',
    'z3d:tv',
    'z3d:router',
    'z3d:battery',
    'z3d:plug',
    'z3d:bulb',
    'z3d:fridge',
    'z3d:washer',
    'z3d:broom',
    'z3d:plant',
    'z3d:sofa',
    'z3d:bed',
    'z3d:chair',
    'z3d:shoe',
    'z3d:shirt',
    'z3d:glasses',
    'z3d:ring',
    'z3d:book',
    'z3d:music',
    'z3d:guitar',
    'z3d:ball',
    'z3d:bike',
    'z3d:flight',
    'z3d:trophy',
    'z3d:magic',
    'z3d:target',
    'z3d:clock',
    'z3d:tools',
    'z3d:gift',
    'z3d:jar',
    'z3d:tablet',
    'z3d:server',
    'z3d:microphone',
    'z3d:drone',
    'z3d:coffee',
    'z3d:tea',
    'z3d:toy',
    'z3d:art',
    'z3d:camp',
    'z3d:fishing',
    'z3d:ski',
    'z3d:pet',
    'z3d:medical',
    'z3d:cosmetic',
    'z3d:key',
    'z3d:lock',
    'z3d:briefcase',
    'z3d:pen',
    'z3d:lab',
    'z3d:ticket',
  ],

  '数码': [
    'z3d:phone',
    'z3d:laptop',
    'z3d:monitor',
    'z3d:keyboard',
    'z3d:mouse',
    'z3d:headphone',
    'z3d:earbuds',
    'z3d:fitness_band',
    'z3d:speaker',
    'z3d:watch',
    'z3d:camera',
    'z3d:printer',
    'z3d:tv',
    'z3d:router',
    'z3d:battery',
    'z3d:plug',
    'z3d:game',
    'z3d:tablet',
    'z3d:server',
    'z3d:microphone',
    'z3d:drone',
  ],
  '电器': [
    'z3d:fridge',
    'z3d:washer',
    'z3d:broom',
    'z3d:bulb',
    'z3d:battery',
    'z3d:plug',
    'z3d:tv',
    'z3d:printer',
    'z3d:router',
  ],
  '生活': [
    'z3d:box',
    'z3d:bag',
    'z3d:suitcase',
    'z3d:plant',
    'z3d:sofa',
    'z3d:bed',
    'z3d:chair',
    'z3d:gift',
    'z3d:jar',
    'z3d:tablet',
    'z3d:server',
    'z3d:microphone',
    'z3d:drone',
    'z3d:coffee',
    'z3d:tea',
    'z3d:toy',
    'z3d:art',
    'z3d:camp',
    'z3d:fishing',
    'z3d:ski',
    'z3d:pet',
    'z3d:medical',
    'z3d:cosmetic',
    'z3d:key',
    'z3d:lock',
    'z3d:briefcase',
    'z3d:pen',
    'z3d:lab',
    'z3d:ticket',
  ],
  '穿搭': [
    'z3d:bag',
    'z3d:suitcase',
    'z3d:shoe',
    'z3d:shirt',
    'z3d:glasses',
    'z3d:ring',
    'z3d:watch',
    'z3d:cosmetic',
    'z3d:briefcase',
  ],
  '交通': ['z3d:car', 'z3d:bike', 'z3d:flight', 'z3d:suitcase', 'z3d:drone'],
  '价值': [
    'z3d:diamond',
    'z3d:coin',
    'z3d:wallet',
    'z3d:card',
    'z3d:receipt',
    'z3d:trophy',
    'z3d:target',
    'z3d:key',
    'z3d:lock',
    'z3d:ticket',
  ],
  '娱乐': [
    'z3d:game',
    'z3d:music',
    'z3d:guitar',
    'z3d:ball',
    'z3d:book',
    'z3d:magic',
    'z3d:toy',
    'z3d:art',
    'z3d:camp',
    'z3d:fishing',
    'z3d:ski',
  ],
};

final _allStickers = _stickersIn();
final _allSymbols = [..._legacyGroups['全部']!, ..._extraIcons.keys];
// The first two rows show everyday stickers and foldable phones.
const _featuredStickerCount = 10;
final Map<String, List<String>> kThreeDIconLibrary = {
  '全部': [
    ..._allStickers.take(_featuredStickerCount),
    ..._allSymbols,
    ..._allStickers.skip(_featuredStickerCount),
  ],
  '贴纸': _allStickers,
  for (final group in {
    '数码',
    '手机',
    '图示',
    '电脑',
    '耳机',
    '穿戴',
    '外设',
    '影音',
    '摄影',
    '游戏',
    ..._legacyGroups.keys,
    ..._stickerCatalog.values.map((e) => e.$3),
  })
    if (group != '全部')
      group: group == '图示' ? _allSymbols : _iconsForGroup(group),
};

List<String> _iconsForGroup(String group) => [
  ...?_legacyGroups[group],
  ..._stickersIn(group),
  for (final item in _extraIcons.entries)
    if (item.value.$3 == group) item.key,
];

String _pickerText(String text) {
  if (text == '贴纸') return tr('HomeViewMode.sticker');
  if (_activeLocale.languageCode != 'en') return tl(text);
  return const {
        '图示': 'Icons',
        '手机': 'Phones',
        '电脑': 'Computers',
        '外设': 'Peripherals',
        '耳机': 'Headphones',
        '穿戴': 'Wearables',
        '游戏': 'Gaming',
        '影音': 'Audio',
        '医疗': 'Health',
        '宠物': 'Pets',
        '户外': 'Outdoors',
        '摄影': 'Photography',
        '个护': 'Personal care',
        '工具': 'Tools',
        '办公': 'Office',
        '家居': 'Home',
        '运动': 'Sports',
        '搜索图标': 'Search icons',
        '未找到图标': 'No icons found',
      }[text] ??
      tl(text);
}

const _iconAliases = {
  '横折屏手机': '横向折叠屏 横折叠 大折叠 内折 折叠手机 foldable book fold',
  '大折叠手机': '横折 横向折叠屏 大折叠屏 全展开 内屏 foldable unfolded',
  '三折叠屏手机': '三折屏 三折叠手机 三折手机 三摺疊 三屏 折叠手机 trifold tri fold foldable',
  '竖折屏手机': '竖向折叠屏 竖折叠 小折叠 翻盖 半开 折叠手机 clamshell flip foldable',
  '小折叠手机': '竖折 翻盖 小折叠屏 外屏 合盖 clamshell flip foldable',
  '折叠屏外屏': '折叠手机 横折 大折叠 合盖 foldable',
  '帐篷模式折叠屏': '折叠手机 竖折 翻盖 小折叠 悬停 foldable flip',
  '折叠手机': '折叠屏 竖折 小折叠 翻盖 foldable flip',
  '三防手机': '户外手机 防水手机',
  '大哥大': '复古手机 砖头手机',
  '游戏本': '游戏笔记本 笔记本电脑 gaming notebook',
  '翻转笔记本': '二合一 触屏笔记本 翻转本',
  '双屏笔记本': '双屏电脑 双屏本 dual display',
  '带鱼屏显示器': '曲面屏 超宽屏 ultrawide monitor',
  '海景房机箱': '台式机 电脑主机 RGB',
  '耳夹式耳机': '夹耳式 开放式 蓝牙耳机',
  '耳挂式耳机': '挂耳式 开放式 蓝牙耳机 运动耳机',
  '骨传导耳机': '开放式 蓝牙耳机 运动耳机',
  '颈挂式耳机': '挂脖 蓝牙耳机',
  '智能眼镜': 'AR眼镜 AI眼镜',
  '掌上游戏电脑': '掌机 handheld',
  '全景相机': '360度 全景运动相机',
  '翻转屏相机': '微单 翻转屏 Vlog',
  '口袋云台相机': '口袋相机 手持云台 pocket',
  '穿越机': '无人机 FPV',
  '音箱': '音响 蓝牙音响 喇叭 喇叭箱 speaker',
  '蓝牙耳机': '无线耳机 入耳式 真无线 tws airpods',
  '运动手环': '智能手环 手帶 手環 fitness tracker',
  '笔记本电脑': '手提电脑 笔电 筆電 notebook macbook',
  '台式机': '台式电脑 主机 desktop pc',
  '显卡': 'GPU 显示卡 顯示卡',
  '处理器': 'CPU 中央处理器',
  '相机': '照相机 微单 camera',
  '平板': '平板电脑 ipad',
  '充电宝': '移动电源 行動電源',
  '移动硬盘': '行动硬碟 hdd',
  '键鼠套装': '键盘 鼠标 滑鼠',
  '触控笔': '手写笔 pencil',
  '手机': '智能手机 智慧型手機 smartphone',
  '麦克风': '话筒 麥克風 mic',
};
final _iconTerms = <String, String>{
  for (final entry in kThreeDIconSpecs.entries)
    entry.key: _iconTermsFor(entry.key, entry.value),
};

String _iconTermsFor(String id, Valora3DIconSpec spec) {
  final name = spec.sticker;
  final english = name == null ? spec.english : _stickerCatalog[name]!.$2;
  final aliases = _iconAliases[spec.label] ?? '';
  final category = name == null ? '' : _stickerCatalog[name]!.$3;
  final text = '${spec.label} $aliases $category';
  final fallback = valoraLiteralFor('en', spec.label) ?? '';
  return '$text ${_toTraditional(text)} ${english ?? fallback} ${id.substring(4).replaceAll('_', ' ')}'
      .toLowerCase();
}

Map<String, List<String>> _libraryForSource(int source) {
  if (source == 0) return kAlbumIconLibrary;
  if (source == 2) return kThreeDIconLibrary;
  return kEmojiIconLibrary;
}

bool isValoraImageIcon(String value) {
  final v = value.trim();
  return v.startsWith('file://') || v.startsWith('/');
}

bool isValora3DIcon(String value) {
  final v = value.trim();
  return v.startsWith('z3d:') && kThreeDIconSpecs.containsKey(v);
}

String valoraImagePath(String value) {
  final v = value.trim();
  return v.startsWith('file://') ? Uri.parse(v).toFilePath() : v;
}

bool isValoraStickerImage(String value) {
  final path = valoraImagePath(value).toLowerCase();
  final name = path.split('/').isEmpty ? path : path.split('/').last;
  // Restored media files are prefixed with restored_<time>_<index>_, so detection must
  // look at the basename instead of requiring the marker to appear immediately after '/'.
  return name.contains('cutout_') ||
      name.contains('ai_cutout_') ||
      name.contains('adjusted_sticker_') ||
      name.contains('manual_trace_sticker_') ||
      name.contains('framed_cover_') ||
      name.contains('sticker_');
}

Widget _noScaleText(BuildContext context, Widget child) {
  final media = MediaQuery.maybeOf(context);
  if (media == null) return child;
  return MediaQuery(data: media.copyWith(textScaleFactor: 1.0), child: child);
}

int? _iconCacheSide(BuildContext context, double emojiSize) {
  final ratio = MediaQuery.maybeDevicePixelRatioOf(context) ?? 2.0;
  final side = (emojiSize * 2.2 * ratio).round();
  if (side <= 0) return null;
  return side.clamp(72, 512).toInt();
}

Widget valora3DIconVisual(
  BuildContext context,
  String value, {
  double emojiSize = 42,
  double borderRadius = 999,
}) {
  final spec = kThreeDIconSpecs[value.trim()] ?? kThreeDIconSpecs['z3d:box']!;
  if (spec.sticker != null)
    return Center(child: spec.stickerImage(emojiSize * 1.62));
  if (spec.glyph != null) {
    return Center(
      child: _DeviceIconMedallion(spec: spec, size: emojiSize),
    );
  }
  final glow = spec.b.withOpacity(context.isDark ? .26 : .20);
  return RepaintBoundary(
    child: Center(
      child: SizedBox.square(
        dimension: emojiSize * 1.62,
        child: DecoratedBox(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(
                color: glow,
                blurRadius: emojiSize * .34,
                spreadRadius: emojiSize * .04,
              ),
              BoxShadow(
                color: spec.c.withOpacity(context.isDark ? .16 : .10),
                blurRadius: emojiSize * .22,
                offset: Offset(0, emojiSize * .12),
              ),
            ],
          ),
          child: _noScaleText(
            context,
            FittedBox(
              fit: BoxFit.contain,
              child: Text(
                spec.emoji,
                textAlign: TextAlign.center,
                strutStyle: StrutStyle(
                  fontSize: emojiSize,
                  height: 1,
                  forceStrutHeight: true,
                ),
                textHeightBehavior: const TextHeightBehavior(
                  applyHeightToFirstAscent: false,
                  applyHeightToLastDescent: false,
                ),
                style: TextStyle(
                  fontSize: emojiSize,
                  height: 1,
                  shadows: [
                    Shadow(
                      color: spec.b.withOpacity(context.isDark ? .26 : .18),
                      blurRadius: 16,
                      offset: const Offset(0, 4),
                    ),
                    Shadow(
                      color: Colors.black.withOpacity(
                        context.isDark ? .20 : .08,
                      ),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

ImageProvider _iconImage(String value, int? side) {
  final image = FileImage(File(valoraImagePath(value)));
  if (side == null) return image;
  return ResizeImage(
    image,
    width: side,
    height: side,
    policy: ResizeImagePolicy.fit,
  );
}

Widget valoraIconVisual(
  BuildContext context,
  String value, {
  double emojiSize = 42,
  double borderRadius = 999,
}) {
  final v = value.trim();
  if (isValoraImageIcon(v)) {
    final sticker = isValoraStickerImage(v);
    final cacheSide = _iconCacheSide(context, emojiSize);
    return RepaintBoundary(
      child: ClipRRect(
        borderRadius: BorderRadius.circular(borderRadius),
        child: Container(
          color: sticker ? Colors.transparent : null,
          child: Image(
            image: _iconImage(v, cacheSide),
            width: double.infinity,
            height: double.infinity,
            gaplessPlayback: true,
            filterQuality: sticker ? FilterQuality.medium : FilterQuality.low,
            fit: sticker ? BoxFit.contain : BoxFit.cover,
            errorBuilder: (_, __, ___) => _noScaleText(
              context,
              Center(
                child: Text(
                  '📦',
                  style: TextStyle(fontSize: emojiSize, height: 1),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
  if (isValora3DIcon(v)) {
    return valora3DIconVisual(
      context,
      v,
      emojiSize: emojiSize,
      borderRadius: borderRadius,
    );
  }
  return RepaintBoundary(
    child: _noScaleText(
      context,
      Center(
        child: FittedBox(
          fit: BoxFit.contain,
          child: SizedBox.square(
            dimension: emojiSize * 1.18,
            child: Center(
              child: Text(
                v.isEmpty ? '📦' : v,
                textAlign: TextAlign.center,
                strutStyle: StrutStyle(
                  fontSize: emojiSize,
                  height: 1,
                  forceStrutHeight: true,
                ),
                textHeightBehavior: const TextHeightBehavior(
                  applyHeightToFirstAscent: false,
                  applyHeightToLastDescent: false,
                ),
                style: TextStyle(fontSize: emojiSize, height: 1),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

Future<void> pickValoraIcon(
  BuildContext context,
  TextEditingController controller, {
  String fallbackIcon = '📦',
  VoidCallback? onChanged,
}) async {
  if (ModalRoute.of(context)?.isCurrent != true) return;
  FocusScope.of(context).unfocus();
  final current = controller.text.trim();
  final selected = await _openIconEditor(
    context,
    current.isEmpty ? fallbackIcon : current,
  );
  if (!context.mounted ||
      ModalRoute.isCurrentOf(context) != true ||
      selected == null ||
      selected.isEmpty)
    return;
  controller.text = selected;
  onChanged?.call();
}

class IconPickerSheet extends StatefulWidget {
  final String initial;
  const IconPickerSheet({super.key, required this.initial});

  @override
  State<IconPickerSheet> createState() => _IconPickerSheetState();
}

class _IconPickerSheetState extends State<IconPickerSheet> {
  int source = 1;
  String group = '全部';
  late String selected;
  final _search = TextEditingController();
  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    selected = widget.initial;
    if (isValora3DIcon(selected)) source = 2;
  }

  @override
  Widget build(BuildContext context) {
    final library = _libraryForSource(source);
    if (!library.containsKey(group)) group = library.keys.first;
    final groups = library.keys.toList();
    final entries = library[group] ?? library.values.first;
    final term = _search.text.trim().toLowerCase();
    final items = source == 2 && term.isNotEmpty
        ? entries.where((id) => _iconTerms[id]!.contains(term)).toList()
        : entries;
    // Keep the saved sticker visible when reopening a long, lazy grid.
    final initial = widget.initial;
    final icons = source == 2 && items.contains(initial)
        ? [initial, ...items.where((id) => id != initial)]
        : items;
    final glass = valoraUseSceneLiquidGlass(context);
    // A full-sheet glass lens samples a moving grid even though the sheet
    // beneath it is stationary. Keep interactive glass on the surrounding
    // controls; the rapidly scrolling device gallery gets a static rim.
    final staticGallery = glass && source == 2;
    final content = Container(
      height: MediaQuery.sizeOf(context).height * .90,
      decoration: BoxDecoration(
        border: staticGallery
            ? Border.all(
                color: context.isDark
                    ? const Color(0xFF38474E)
                    : const Color(0xFFDCE9EC),
              )
            : null,
        color: staticGallery
            ? (context.isDark
                  ? const Color(0xFF182228)
                  : const Color(0xFFF8FBFC))
            : glass
            ? Colors.transparent
            : (context.isDark ? const Color(0xFF151515) : Colors.white),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(34)),
      ),
      child: Column(
        children: [
          const SizedBox(height: 8),
          Container(
            width: 42,
            height: 4,
            decoration: BoxDecoration(
              color: kMuted.withOpacity(.22),
              borderRadius: BorderRadius.circular(99),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 6),
            child: Row(
              children: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: Text(
                    tr('common.cancel'),
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.normal,
                    ),
                  ),
                ),
                Expanded(
                  child: IconSourceTabs(
                    index: source,
                    onChanged: (v) => setState(() {
                      source = v;
                      _search.clear();
                      group = _libraryForSource(v).keys.first;
                    }),
                  ),
                ),
                TextButton(
                  onPressed: () => Navigator.pop(context, selected),
                  child: Text(
                    tr('common.confirm'),
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.normal,
                    ),
                  ),
                ),
              ],
            ),
          ),
          SizedBox(
            height: 42,
            child: ListView.separated(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              scrollDirection: Axis.horizontal,
              itemCount: groups.length,
              separatorBuilder: (_, __) => const SizedBox(width: 7),
              itemBuilder: (context, i) => FilterPill(
                label: _pickerText(groups[i]),
                active: group == groups[i],
                onTap: () => setState(() => group = groups[i]),
              ),
            ),
          ),
          if (source == 2)
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 4, 18, 4),
              child: TextField(
                controller: _search,
                onChanged: (_) => setState(() {}),
                textInputAction: TextInputAction.search,
                decoration: InputDecoration(
                  isDense: true,
                  hintText: _pickerText('搜索图标'),
                  prefixIcon: const Icon(Icons.search_rounded),
                  suffixIcon: _search.text.isEmpty
                      ? null
                      : IconButton(
                          icon: const Icon(Icons.clear),
                          onPressed: () => setState(_search.clear),
                        ),
                ),
              ),
            ),
          const SizedBox(height: 8),
          Expanded(
            child: icons.isEmpty
                ? Center(child: Text(_pickerText('未找到图标')))
                : GridView.builder(
                    keyboardDismissBehavior:
                        ScrollViewKeyboardDismissBehavior.onDrag,
                    key: ValueKey(
                      term.isEmpty
                          ? 'icon-grid:$source:$group'
                          : 'icon-grid:$source:$group:$term',
                    ),
                    addAutomaticKeepAlives: false,
                    physics: const BouncingScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(18, 0, 18, 24),
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 5,
                          mainAxisSpacing: 12,
                          crossAxisSpacing: 12,
                        ),
                    itemCount: icons.length,
                    itemBuilder: (context, index) {
                      final icon = icons[index];
                      return IconChoiceTile(
                        key: ValueKey('icon-choice:$icon'),
                        icon: icon,
                        source: source,
                        active: selected == icon,
                        onTap: () {
                          tapHaptic();
                          setState(() => selected = icon);
                        },
                      );
                    },
                  ),
          ),
        ],
      ),
    );
    return staticGallery ? content : ValoraGlassSheetSurface(child: content);
  }
}

/// Scalable device silhouettes, independent of platform emoji coverage.
class _DeviceIconMedallion extends StatelessWidget {
  final Valora3DIconSpec spec;
  final double size;
  const _DeviceIconMedallion({required this.spec, required this.size});
  @override
  Widget build(BuildContext context) => Container(
    width: size * 1.32,
    height: size * 1.32,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [spec.a, spec.b],
      ),
    ),
    alignment: Alignment.center,
    child: Icon(spec.glyph, color: spec.c, size: size * .92),
  );
}

class IconChoiceTile extends StatelessWidget {
  final String icon;
  final int source;
  final bool active;
  final VoidCallback onTap;
  const IconChoiceTile({
    super.key,
    required this.icon,
    required this.source,
    required this.active,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final is3d = source == 2;
    final isAlbum = source == 0;
    final spec = is3d ? kThreeDIconSpecs[icon] : null;
    final dark = context.isDark;
    // Grid thumbnails do not need the editor's blurred glows or an animation controller.
    final glyph = spec?.sticker != null
        ? spec!.stickerImage(54)
        : spec?.glyph != null
        ? _DeviceIconMedallion(spec: spec!, size: 31)
        : Text(
            spec?.emoji ?? icon,
            textScaler: TextScaler.noScaling,
            style: TextStyle(fontSize: isAlbum ? 28 : 31, height: 1),
          );
    return Semantics(
      button: true,
      selected: active,
      label: spec?.localizedLabel ?? icon,
      onTap: onTap,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: dark ? const Color(0xFF2D3133) : const Color(0xFFF5F5F6),
            gradient: spec == null
                ? null
                : LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: dark
                        ? [
                            Color.alphaBlend(
                              spec.b.withOpacity(.18),
                              const Color(0xFF26282B),
                            ),
                            const Color(0xFF25272A),
                          ]
                        : [
                            Colors.white,
                            Color.alphaBlend(
                              spec.b.withOpacity(.25),
                              const Color(0xFFF7F7F8),
                            ),
                          ],
                  ),
            borderRadius: BorderRadius.circular(isAlbum ? 18 : 20),
            border: active ? Border.all(color: kBrandStrong, width: 2) : null,
          ),
          child: Stack(
            children: [
              Center(child: glyph),
              if (isAlbum)
                Positioned(
                  right: 7,
                  bottom: 7,
                  child: Icon(
                    Icons.image_outlined,
                    size: 14,
                    color: kMuted.withOpacity(.80),
                  ),
                ),
              if (active)
                const Positioned(
                  right: 5,
                  top: 5,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: kBrand,
                      shape: BoxShape.circle,
                    ),
                    child: SizedBox.square(
                      dimension: 18,
                      child: Icon(
                        Icons.check_rounded,
                        size: 13,
                        color: kBrandInk,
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

class IconSourceTabs extends StatelessWidget {
  final int index;
  final ValueChanged<int> onChanged;
  const IconSourceTabs({
    super.key,
    required this.index,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final labels = [
      tr('iconPicker.album'),
      'Emoji',
      tr('iconPicker.threeDIcon'),
    ];
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: context.isDark
            ? Colors.white.withOpacity(.06)
            : const Color(0xFFF4F4F4),
        borderRadius: BorderRadius.circular(18),
      ),
      child: _ValoraSegmentHighlight(
        index: index,
        count: labels.length,
        decoration: BoxDecoration(
          color: context.isDark ? Colors.white.withOpacity(.14) : Colors.white,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: List.generate(labels.length, (i) {
            final active = i == index;
            return Expanded(
              child: Semantics(
                button: true,
                label: labels[i],
                selected: active,
                onTap: () => onChanged(i),
                child: GestureDetector(
                  onTap: () {
                    tapHaptic();
                    onChanged(i);
                  },
                  child: ValoraMinimumTouchTarget(
                    minWidth: 0,
                    child: Container(
                      alignment: Alignment.center,
                      padding: const EdgeInsets.symmetric(vertical: 9),
                      child: Text(
                        labels[i],
                        maxLines: 1,
                        style: TextStyle(
                          fontWeight: FontWeight.normal,
                          fontSize: 15,
                          color: active
                              ? (context.isDark ? Colors.white : kText)
                              : kMuted,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            );
          }),
        ),
      ),
    );
  }
}

class SmartAssetImportBar extends StatelessWidget {
  final VoidCallback onScanBarcode;
  final VoidCallback onOcrReceipt;
  const SmartAssetImportBar({
    super.key,
    required this.onScanBarcode,
    required this.onOcrReceipt,
  });

  @override
  Widget build(BuildContext context) => Wrap(
    alignment: WrapAlignment.center,
    spacing: 8,
    runSpacing: 6,
    children: [
      _SmartImportChip(
        icon: Icons.qr_code_scanner_rounded,
        label: tr('compose.scanBarcode'),
        onTap: onScanBarcode,
      ),
      _SmartImportChip(
        icon: Icons.receipt_long_rounded,
        label: tr('compose.receiptOcr'),
        onTap: onOcrReceipt,
      ),
    ],
  );
}

class _SmartImportChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  const _SmartImportChip({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(right: 8),
    child: Semantics(
      button: true,
      label: label,
      onTap: onTap,
      child: InkWell(
        borderRadius: BorderRadius.circular(999),
        onTap: () {
          tapHaptic();
          onTap();
        },
        child: ValoraMinimumTouchTarget(
          minWidth: 0,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: context.isDark
                  ? Colors.white.withOpacity(.07)
                  : Colors.white.withOpacity(.86),
              borderRadius: BorderRadius.circular(999),
              border: Border.all(
                color: (context.isDark ? Colors.white : Colors.black)
                    .withOpacity(.06),
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(context.isDark ? 0 : .04),
                  blurRadius: 12,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 16),
                const SizedBox(width: 6),
                Text(
                  label,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.normal,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

class ValoraPageTitle extends StatelessWidget {
  const ValoraPageTitle(this.title, {super.key});

  final String title;

  @override
  Widget build(BuildContext context) => Semantics(
    header: true,
    child: Text(title, style: Theme.of(context).textTheme.displaySmall),
  );
}

class ComposeSegmentedTabs extends StatelessWidget {
  final ComposeTab value;
  final ValueChanged<ComposeTab> onChanged;
  const ComposeSegmentedTabs({
    super.key,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 204,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: context.isDark ? kCardDark : Colors.white.withValues(alpha: .82),
        borderRadius: BorderRadius.circular(30),
        boxShadow: [softShadow(context)],
      ),
      child: _ValoraSegmentHighlight(
        index: value.index,
        count: 2,
        decoration: BoxDecoration(
          color: kBrand,
          borderRadius: BorderRadius.circular(24),
        ),
        child: Row(
          children: [
            for (final mode in ComposeTab.values)
              Expanded(
                child: Semantics(
                  button: true,
                  selected: value == mode,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => onChanged(mode),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 48),
                      child: Center(
                        child: Text(
                          tr(
                            mode == ComposeTab.asset
                                ? 'compose.asset'
                                : 'compose.wish',
                          ),
                          style: TextStyle(
                            fontWeight: FontWeight.w500,
                            color: value == mode ? kBrandInk : null,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class EditableIconPreview extends StatelessWidget {
  final TextEditingController controller;
  final VoidCallback onChanged;
  final String fallbackIcon;
  const EditableIconPreview({
    super.key,
    required this.controller,
    required this.onChanged,
    this.fallbackIcon = '📦',
  });

  @override
  Widget build(BuildContext context) {
    final icon = controller.text.trim().isEmpty
        ? fallbackIcon
        : controller.text.trim();
    final label = tr('iconEditor.title');
    return MergeSemantics(
      child: Semantics(
        label: label,
        button: true,
        child: Tooltip(
          message: label,
          excludeFromSemantics: true,
          child: InkWell(
            borderRadius: BorderRadius.circular(30),
            onTap: () => pickValoraIcon(
              context,
              controller,
              fallbackIcon: fallbackIcon,
              onChanged: onChanged,
            ),
            child: ExcludeSemantics(
              child: SizedBox(
                width: 132,
                height: 116,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    Container(
                      width: 96,
                      height: 96,
                      decoration: BoxDecoration(
                        color: _iconCanvasColor(context),
                        borderRadius: BorderRadius.circular(30),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(.08),
                            blurRadius: 24,
                            offset: const Offset(0, 12),
                          ),
                        ],
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: valoraIconVisual(
                        context,
                        icon,
                        emojiSize: 54,
                        borderRadius: 30,
                      ),
                    ),
                    Positioned(
                      right: 7,
                      bottom: 15,
                      child: Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                          color: context.isDark
                              ? kDarkBlueSoft.withOpacity(.82)
                              : Colors.white,
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withOpacity(.08),
                              blurRadius: 12,
                              offset: const Offset(0, 6),
                            ),
                          ],
                        ),
                        child: const Icon(Icons.edit_rounded, size: 17),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class SoftFormCard extends StatelessWidget {
  final Widget child;
  final EdgeInsets padding;
  const SoftFormCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(14),
  });
  @override
  Widget build(BuildContext context) => AppCard(
    padding: padding,
    child: Material(type: MaterialType.transparency, child: child),
  );
}

class FormLine extends StatelessWidget {
  final IconData icon;
  final String label;
  final Widget trailing;
  final VoidCallback? onTap;
  final ValueChanged<BuildContext>? onMotionTap;
  const FormLine({
    super.key,
    required this.icon,
    required this.label,
    required this.trailing,
    this.onTap,
    this.onMotionTap,
  }) : assert(onTap == null || onMotionTap == null);

  @override
  Widget build(BuildContext context) {
    final motionTap = onMotionTap;
    if (motionTap != null) {
      return ValoraMotionTrigger(
        builder: (sourceContext) =>
            _buildLine(sourceContext, () => motionTap(sourceContext)),
      );
    }
    return _buildLine(context, onTap);
  }

  Widget _buildLine(BuildContext context, VoidCallback? callback) {
    return InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: callback == null
          ? null
          : () {
              tapHaptic();
              callback();
            },
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                color: kBrand.withValues(alpha: .18),
                borderRadius: BorderRadius.circular(11),
              ),
              child: Icon(
                icon,
                size: 18,
                color: context.isDark ? kBrand : kDarkBlueSoft,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                label,
                maxLines: 2,
                overflow: TextOverflow.visible,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.normal,
                ),
              ),
            ),
            const SizedBox(width: 10),
            Flexible(
              fit: FlexFit.loose,
              child: Align(alignment: Alignment.centerRight, child: trailing),
            ),
          ],
        ),
      ),
    );
  }
}

class _AssetValueModeField extends StatelessWidget {
  const _AssetValueModeField({required this.value, required this.onChanged});

  final AssetValueMode value;
  final ValueChanged<AssetValueMode> onChanged;

  @override
  Widget build(BuildContext context) => ValoraMinimumTouchTarget(
    child: FormLine(
      icon: Icons.auto_awesome_rounded,
      label: tr('compose.valueMode'),
      trailing: _PlainRightText(value.localizedLabel),
      onTap: () async {
        if (ModalRoute.of(context)?.isCurrent != true) return;
        final next = await _showValoraChoice<AssetValueMode>(
          context,
          title: tr('compose.valueMode'),
          current: value,
          values: AssetValueMode.values,
          label: (mode) => mode.localizedLabel,
          description: (mode) => tr(
            mode == AssetValueMode.priceless
                ? 'compose.valueModePricelessDesc'
                : 'compose.valueModePricedDesc',
          ),
        );
        if (next != null && next != value) onChanged(next);
      },
    ),
  );
}

class _RecordCategoryField extends StatelessWidget {
  const _RecordCategoryField({
    required this.value,
    required this.recordName,
    required this.onChanged,
  });

  final String? value;
  final TextEditingController recordName;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context) => ValoraMinimumTouchTarget(
    child: FormLine(
      icon: Icons.category_rounded,
      label: tr('compose.category'),
      trailing: _PlainRightText(context.store.categoryName(value)),
      onMotionTap: (source) => _chooseCategory(context, source),
    ),
  );

  void _chooseCategory(BuildContext field, BuildContext source) {
    if (ModalRoute.of(field)?.isCurrent != true) return;
    final store = field.readStore;
    appSheet(
      source,
      title: tr('compose.selectCategory'),
      subtitle: tr('compose.selectCategorySubtitle'),
      child: Builder(
        builder: (sheet) {
          void select(String? id) {
            if (!sheet.mounted || ModalRoute.of(sheet)?.isCurrent != true) {
              return;
            }
            onChanged(id);
            Navigator.pop(sheet);
          }

          return Material(
            type: MaterialType.transparency,
            child: Column(
              children: [
                for (final (id, icon) in [
                  (null, '📦'),
                  for (final category in store.categories)
                    (category.id, category.icon),
                ])
                  ListTile(
                    leading: Text(icon, style: const TextStyle(fontSize: 24)),
                    title: Text(store.categoryName(id)),
                    selected: id == value,
                    trailing: id == value
                        ? const Icon(Icons.check_rounded)
                        : null,
                    onTap: () => select(id),
                  ),
                const Divider(height: 20),
                ValoraMotionTrigger(
                  builder: (source) => Material(
                    type: MaterialType.transparency,
                    child: ListTile(
                      leading: const Icon(Icons.add_circle_outline_rounded),
                      title: Text(tr('compose.smartNewCategory')),
                      onTap: () => showSmartCategoryCreateSheet(
                        source,
                        initialName: recordName.text,
                        onCreated: select,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _RecordTagsField extends StatelessWidget {
  const _RecordTagsField({required this.names, required this.onChanged});

  final Set<String> names;
  final ValueChanged<Set<String>> onChanged;

  @override
  Widget build(BuildContext context) => ValoraMinimumTouchTarget(
    child: FormLine(
      icon: Icons.sell_rounded,
      label: tr('compose.tags'),
      trailing: _PlainRightText(
        names.isEmpty ? tr('common.unset') : names.map(tl).join('、'),
      ),
      onMotionTap: (source) {
        if (ModalRoute.of(context)?.isCurrent != true) return;
        appSheet(
          source,
          title: tr('compose.tags'),
          subtitle: tr('compose.tagsSubtitle'),
          child: _RecordTagsSheet(
            store: context.readStore,
            initial: names,
            onDone: onChanged,
          ),
        );
      },
    ),
  );
}

class _RecordTagsSheet extends StatefulWidget {
  const _RecordTagsSheet({
    required this.store,
    required this.initial,
    required this.onDone,
  });

  final AppStore store;
  final Set<String> initial;
  final ValueChanged<Set<String>> onDone;

  @override
  State<_RecordTagsSheet> createState() => _RecordTagsSheetState();
}

class _RecordTagsSheetState extends State<_RecordTagsSheet> {
  final _input = TextEditingController();
  late final Set<String> _selected = {...widget.initial};

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  void _addTyped() {
    final entered = splitTags(_input.text);
    if (entered.isEmpty) return;
    setState(() => _selected.addAll(entered));
    _input.clear();
  }

  @override
  Widget build(BuildContext context) {
    final existing = {for (final tag in widget.store.tags) tag.name: tag};
    final existingLabels = existing.keys.map(tl).toSet();
    final presets = [
      tr('tag.commute'),
      tr('tag.office'),
      tr('tag.study'),
      tr('tag.collection'),
      tr('tag.dusty'),
      tr('tag.repair'),
      tr('tag.accessory'),
      tl('长期持有'),
    ];
    final options = <String>{
      ...existing.keys,
      for (final preset in presets)
        if (!existingLabels.contains(preset)) preset,
      ..._selected,
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextField(
          controller: _input,
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => _addTyped(),
          decoration: InputDecoration(hintText: tr('compose.tagsHint')),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final name in options)
              FilterChip(
                chipAnimationStyle: _ValoraMotion.chipStyle(context),
                label: Text(tl(name)),
                selected: _selected.contains(name),
                avatar: existing.containsKey(name)
                    ? CircleAvatar(
                        backgroundColor: parseColor(existing[name]!.color),
                      )
                    : null,
                onSelected: (selected) => setState(() {
                  if (selected) {
                    _selected.add(name);
                  } else {
                    _selected.remove(name);
                  }
                }),
              ),
          ],
        ),
        const SizedBox(height: 12),
        ValoraMotionTrigger(
          builder: (source) => TextButton.icon(
            onPressed: () => showSmartTagCreateSheet(
              source,
              onCreated: (name) {
                if (mounted) setState(() => _selected.add(name));
              },
            ),
            icon: const Icon(Icons.palette_outlined),
            label: Text(tr('compose.newTag')),
          ),
        ),
        const SizedBox(height: 12),
        Row(
          spacing: 8,
          children: [
            OutlinedButton(
              onPressed: () {
                _input.clear();
                setState(_selected.clear);
              },
              child: Text(tr('common.clear')),
            ),
            Expanded(
              child: FilledButton(
                onPressed: () {
                  widget.onDone({..._selected, ...splitTags(_input.text)});
                  Navigator.pop(context);
                },
                child: Text(tr('common.done')),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class SelectOption<T> {
  final T value;
  final String label;
  final String? iconText;
  const SelectOption({required this.value, required this.label, this.iconText});
}

class RoundedSelectField<T> extends StatelessWidget {
  final String label;
  final T value;
  final List<SelectOption<T>> options;
  final ValueChanged<T> onChanged;
  const RoundedSelectField({
    super.key,
    required this.label,
    required this.value,
    required this.options,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    SelectOption<T>? selected;
    for (final option in options) {
      if (option.value == value) {
        selected = option;
        break;
      }
    }
    selected ??= options.isNotEmpty ? options.first : null;
    return ValoraMotionTrigger(
      builder: (sourceContext) => InkWell(
        borderRadius: BorderRadius.circular(22),
        onTap: () {
          lightHaptic();
          appSheet(
            sourceContext,
            title: label,
            subtitle: tr('select.immediateApply'),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: options.map((item) {
                final active = item.value == value;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(20),
                      onTap: () {
                        mediumHaptic();
                        onChanged(item.value);
                        Navigator.pop(context);
                      },
                      child: AnimatedContainer(
                        duration: valoraMotionDuration(
                          context,
                          _ValoraMotion.control,
                        ),
                        curve: _ValoraMotion.ease,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 13,
                        ),
                        decoration: BoxDecoration(
                          color: active
                              ? kBrand.withOpacity(context.isDark ? .22 : .34)
                              : (context.isDark
                                    ? Colors.white.withOpacity(.055)
                                    : const Color(0xFFF4F5F6)),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: active
                                ? kBrandStrong.withOpacity(.55)
                                : Colors.transparent,
                          ),
                        ),
                        child: Row(
                          children: [
                            if (item.iconText != null) ...[
                              Text(
                                item.iconText!,
                                style: const TextStyle(fontSize: 18),
                              ),
                              const SizedBox(width: 10),
                            ],
                            Expanded(
                              child: Text(
                                item.label,
                                style: const TextStyle(
                                  fontWeight: FontWeight.normal,
                                  fontSize: 15,
                                ),
                              ),
                            ),
                            if (active)
                              const Icon(
                                Icons.check_circle_rounded,
                                color: kBrandStrong,
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          );
        },
        child: InputDecorator(
          decoration: InputDecoration(
            labelText: label,
            suffixIcon: const Icon(Icons.keyboard_arrow_down_rounded),
          ),
          child: Text(
            selected?.label ?? tr('common.unset'),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontWeight: FontWeight.normal),
          ),
        ),
      ),
    );
  }
}

Future<void> pickAndroidOfficialDate(
  BuildContext context,
  TextEditingController controller, {
  VoidCallback? onChanged,
  String? title,
}) async {
  final parsed = parseFlexibleDate(controller.text);
  final selected = await showValoraDatePicker(
    context,
    initialDate: parsed ?? DateTime.now(),
    title: title ?? tr('common.selectDate'),
  );
  if (selected == null) return;
  controller.text = dateText(selected);
  controller.selection = TextSelection.collapsed(
    offset: controller.text.length,
  );
  onChanged?.call();
  selectionHaptic();
}

class DateFormField extends StatelessWidget {
  final TextEditingController controller;
  final String label;
  final bool requiredField;
  final VoidCallback? onChanged;
  const DateFormField({
    super.key,
    required this.controller,
    required this.label,
    this.requiredField = false,
    this.onChanged,
  });

  @override
  Widget build(BuildContext context) => TextFormField(
    controller: controller,
    keyboardType: TextInputType.datetime,
    textInputAction: TextInputAction.done,
    maxLines: 1,
    validator: (v) {
      final text = (v ?? '').trim();
      if (text.isEmpty) return requiredField ? tr('date.selectOrEnter') : null;
      return parseFlexibleDate(text) == null ? tr('date.enterValid') : null;
    },
    decoration: InputDecoration(
      labelText: label,
      hintText: 'YYYY-MM-DD',
      helperText: null,
      helperMaxLines: 1,
      errorMaxLines: 2,
      prefixIcon: const Icon(Icons.calendar_today_rounded),
      suffixIconConstraints: const BoxConstraints(minWidth: 40, minHeight: 40),
      suffixIcon: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (controller.text.trim().isNotEmpty && !requiredField)
            ValoraGlassIconButton(
              tooltip: tr('date.clear'),
              icon: Icons.close_rounded,
              size: 34,
              onTap: () {
                controller.clear();
                onChanged?.call();
              },
            ),
          ValoraGlassIconButton(
            tooltip: tr('date.openPicker'),
            icon: Icons.calendar_month_rounded,
            size: 34,
            onTap: () => pickAndroidOfficialDate(
              context,
              controller,
              onChanged: onChanged,
              title: label,
            ),
          ),
        ],
      ),
    ),
    onChanged: (v) {
      final parsed = parseFlexibleDate(v);
      if (parsed != null) {
        controller.text = dateText(parsed);
        controller.selection = TextSelection.collapsed(
          offset: controller.text.length,
        );
        onChanged?.call();
      }
    },
    onFieldSubmitted: (v) {
      final parsed = parseFlexibleDate(v);
      if (parsed != null) controller.text = dateText(parsed);
      onChanged?.call();
    },
  );
}

Future<DateTime?> showValoraDatePicker(
  BuildContext context, {
  required DateTime initialDate,
  required String title,
}) {
  return showModalBottomSheet<DateTime>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    sheetAnimationStyle: _valoraSheetAnimationStyle(context),
    builder: (_) => _ValoraDatePickerSheet(
      initialDate: dateOnly(initialDate),
      title: title,
    ),
  );
}

class _ValoraDatePickerSheet extends StatefulWidget {
  final DateTime initialDate;
  final String title;
  const _ValoraDatePickerSheet({
    required this.initialDate,
    required this.title,
  });

  @override
  State<_ValoraDatePickerSheet> createState() => _ValoraDatePickerSheetState();
}

class _ValoraDatePickerSheetState extends State<_ValoraDatePickerSheet> {
  static const int minYear = 1900;
  static const int maxYear = 2100;
  late DateTime selected;
  late DateTime month;
  late FixedExtentScrollController yearCtl;
  late FixedExtentScrollController monthCtl;
  bool wheelMode = false;

  @override
  void initState() {
    super.initState();
    selected = dateOnly(widget.initialDate);
    month = DateTime(selected.year, selected.month);
    yearCtl = FixedExtentScrollController(
      initialItem: (selected.year - minYear)
          .clamp(0, maxYear - minYear)
          .toInt(),
    );
    monthCtl = FixedExtentScrollController(initialItem: selected.month - 1);
  }

  @override
  void dispose() {
    yearCtl.dispose();
    monthCtl.dispose();
    super.dispose();
  }

  int get daysInMonth => DateTime(month.year, month.month + 1, 0).day;

  void shiftMonth(int delta) {
    final next = DateTime(month.year, month.month + delta);
    setState(() {
      month = DateTime(next.year, next.month);
      final day = math.min(selected.day, daysInMonth);
      selected = DateTime(month.year, month.month, day);
    });
    _syncWheels();
  }

  void _syncWheels() {
    final duration = _ValoraMotion.spatial(context, _ValoraMotion.control);
    void move(FixedExtentScrollController controller, int target) {
      if (!controller.hasClients) return;
      if (duration == Duration.zero) {
        controller.jumpToItem(target);
      } else {
        controller.animateToItem(
          target,
          duration: duration,
          curve: _ValoraMotion.ease,
        );
      }
    }

    move(yearCtl, (month.year - minYear).clamp(0, maxYear - minYear).toInt());
    move(monthCtl, month.month - 1);
  }

  void setMonthYear({int? year, int? monthValue}) {
    final y = (year ?? month.year).clamp(minYear, maxYear).toInt();
    final m = (monthValue ?? month.month).clamp(1, 12).toInt();
    final maxDay = DateTime(y, m + 1, 0).day;
    setState(() {
      month = DateTime(y, m);
      selected = DateTime(y, m, math.min(selected.day, maxDay));
    });
  }

  @override
  Widget build(BuildContext context) {
    final dark = context.isDark;
    final bottom = MediaQuery.paddingOf(context).bottom;
    final glass = valoraUseSceneLiquidGlass(context);
    return ValoraGlassSheetSurface(
      child: Container(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * .86,
        ),
        padding: EdgeInsets.fromLTRB(16, 8, 16, 14 + bottom),
        decoration: BoxDecoration(
          color: glass
              ? Colors.transparent
              : (dark ? const Color(0xFF0D2434) : Colors.white),
          borderRadius: const BorderRadius.vertical(top: Radius.circular(34)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(dark ? .34 : .12),
              blurRadius: 30,
              offset: const Offset(0, -8),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 42,
              height: 4,
              decoration: BoxDecoration(
                color: kMuted.withOpacity(.22),
                borderRadius: BorderRadius.circular(99),
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: Text(tr('common.cancel')),
                ),
                Expanded(
                  child: Text(
                    widget.title,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.normal,
                    ),
                  ),
                ),
                TextButton(
                  onPressed: () => Navigator.pop(context, dateOnly(selected)),
                  child: Text(tr('common.done')),
                ),
              ],
            ),
            const SizedBox(height: 4),
            _DatePickerHeader(
              selected: selected,
              month: month,
              wheelMode: wheelMode,
              onToggleMode: () {
                setState(() => wheelMode = !wheelMode);
                WidgetsBinding.instance.addPostFrameCallback(
                  (_) => _syncWheels(),
                );
              },
              onPrev: () => shiftMonth(-1),
              onNext: () => shiftMonth(1),
            ),
            _ValoraContentSwitcher(
              child: wheelMode
                  ? _buildWheelMode(context)
                  : _buildCalendarMode(context),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                OutlinedButton.icon(
                  onPressed: () {
                    final now = dateOnly(DateTime.now());
                    setState(() {
                      selected = now;
                      month = DateTime(now.year, now.month);
                    });
                    _syncWheels();
                  },
                  icon: const Icon(Icons.today_rounded, size: 18),
                  label: Text(tr('date.today')),
                ),
                const Spacer(),
                Text(
                  dateText(selected),
                  style: TextStyle(
                    color: dark ? Colors.white.withOpacity(.72) : kMuted,
                    fontSize: 13,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCalendarMode(BuildContext context) {
    final first = DateTime(month.year, month.month, 1);
    final leading = first.weekday - 1;
    final count = 42;
    final labels = [
      tr('date.weekday1Short'),
      tr('date.weekday2Short'),
      tr('date.weekday3Short'),
      tr('date.weekday4Short'),
      tr('date.weekday5Short'),
      tr('date.weekday6Short'),
      tr('date.weekday7Short'),
    ];
    return Column(
      key: const ValueKey('calendar'),
      children: [
        const SizedBox(height: 8),
        Row(
          children: labels
              .map(
                (e) => Expanded(
                  child: Center(
                    child: Text(
                      e,
                      style: const TextStyle(color: kMuted, fontSize: 12),
                    ),
                  ),
                ),
              )
              .toList(),
        ),
        const SizedBox(height: 6),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: count,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 7,
            mainAxisSpacing: 6,
            crossAxisSpacing: 6,
            childAspectRatio: 1.05,
          ),
          itemBuilder: (context, index) {
            final day = index - leading + 1;
            if (day < 1 || day > daysInMonth) return const SizedBox.shrink();
            final date = DateTime(month.year, month.month, day);
            return _DateDayCell(
              date: date,
              selected:
                  date.year == selected.year &&
                  date.month == selected.month &&
                  date.day == selected.day,
              today: dateText(date) == dateText(DateTime.now()),
              onTap: () => setState(() => selected = dateOnly(date)),
            );
          },
        ),
      ],
    );
  }

  Widget _buildWheelMode(BuildContext context) {
    final dark = context.isDark;
    return SizedBox(
      key: const ValueKey('wheels'),
      height: 244,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 8, bottom: 6),
            child: Text(
              tr('date.wheelHint'),
              style: TextStyle(
                fontSize: 12,
                color: dark ? Colors.white.withOpacity(.60) : kMuted,
              ),
            ),
          ),
          Expanded(
            child: Row(
              children: [
                Expanded(
                  child: _buildWheel(
                    controller: yearCtl,
                    itemCount: maxYear - minYear + 1,
                    labelBuilder: (i) => datePickerYearWheelLabel(minYear + i),
                    onSelectedItemChanged: (i) =>
                        setMonthYear(year: minYear + i),
                  ),
                ),
                Expanded(
                  child: _buildWheel(
                    controller: monthCtl,
                    itemCount: 12,
                    labelBuilder: (i) => datePickerMonthWheelLabel(i + 1),
                    onSelectedItemChanged: (i) =>
                        setMonthYear(monthValue: i + 1),
                  ),
                ),
              ],
            ),
          ),
          TextButton.icon(
            onPressed: () => setState(() => wheelMode = false),
            icon: const Icon(Icons.calendar_view_month_rounded),
            label: Text(tr('date.backToCalendar')),
          ),
        ],
      ),
    );
  }

  Widget _buildWheel({
    required FixedExtentScrollController controller,
    required int itemCount,
    required String Function(int index) labelBuilder,
    required ValueChanged<int> onSelectedItemChanged,
  }) {
    return ListWheelScrollView.useDelegate(
      controller: controller,
      itemExtent: 42,
      diameterRatio: 1.45,
      perspective: .003,
      physics: const FixedExtentScrollPhysics(),
      onSelectedItemChanged: onSelectedItemChanged,
      childDelegate: ListWheelChildBuilderDelegate(
        childCount: itemCount,
        builder: (context, index) => Center(
          child: Text(
            labelBuilder(index),
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.normal),
          ),
        ),
      ),
    );
  }
}

class _DatePickerHeader extends StatelessWidget {
  final DateTime selected;
  final DateTime month;
  final bool wheelMode;
  final VoidCallback onToggleMode;
  final VoidCallback onPrev;
  final VoidCallback onNext;
  const _DatePickerHeader({
    required this.selected,
    required this.month,
    required this.wheelMode,
    required this.onToggleMode,
    required this.onPrev,
    required this.onNext,
  });

  @override
  Widget build(BuildContext context) {
    final dark = context.isDark;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
      decoration: BoxDecoration(
        color: dark ? Colors.white.withOpacity(.055) : const Color(0xFFF5FAFD),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: kBrand.withOpacity(dark ? .18 : .24)),
      ),
      child: Row(
        children: [
          Expanded(
            child: GestureDetector(
              onTap: onToggleMode,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    datePickerMonthTitle(month),
                    style: TextStyle(
                      fontSize: 21,
                      height: 1.05,
                      color: dark ? Colors.white : kText,
                      fontWeight: FontWeight.normal,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    '${datePickerSelectedTitle(selected)} · ${_weekdayCn(selected)} · ${tr('date.tapToSwitchYearMonth')}',
                    style: TextStyle(
                      fontSize: 12,
                      color: dark ? Colors.white.withOpacity(.62) : kMuted,
                    ),
                  ),
                ],
              ),
            ),
          ),
          ValoraGlassIconButton(
            icon: Icons.chevron_left_rounded,
            onTap: onPrev,
            size: 38,
            tooltip: tr('date.prevMonth'),
          ),
          const SizedBox(width: 6),
          ValoraGlassIconButton(
            icon: Icons.chevron_right_rounded,
            onTap: onNext,
            size: 38,
            tooltip: tr('date.nextMonth'),
          ),
        ],
      ),
    );
  }
}

class _DateDayCell extends StatelessWidget {
  final DateTime date;
  final bool selected;
  final bool today;
  final VoidCallback onTap;
  const _DateDayCell({
    required this.date,
    required this.selected,
    required this.today,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final dark = context.isDark;
    return Semantics(
      button: true,
      container: true,
      label: dateText(date),
      selected: selected,
      onTap: onTap,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(15),
          child: AnimatedContainer(
            duration: valoraMotionDuration(context, _ValoraMotion.control),
            curve: _ValoraMotion.ease,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: selected
                  ? kBrand
                  : today
                  ? kBrand.withOpacity(dark ? .12 : .16)
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(15),
              border: Border.all(
                color: selected
                    ? kBrandStrong
                    : today
                    ? kBrandStrong.withOpacity(.65)
                    : Colors.transparent,
                width: 1,
              ),
            ),
            child: Text(
              '${date.day}',
              style: TextStyle(
                fontSize: 15,
                color: selected
                    ? kBrandInk
                    : dark
                    ? Colors.white.withOpacity(.90)
                    : kText,
                fontWeight: FontWeight.normal,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

String _weekdayCn(DateTime date) {
  final labels = [
    tr('date.monday'),
    tr('date.tuesday'),
    tr('date.wednesday'),
    tr('date.thursday'),
    tr('date.friday'),
    tr('date.saturday'),
    tr('date.sunday'),
  ];
  return labels[(date.weekday - 1).clamp(0, 6).toInt()];
}

class _RecordFormScaffold extends StatefulWidget {
  const _RecordFormScaffold({
    required this.body,
    required this.saveLabel,
    required this.onSave,
    this.quickEntry = false,
  });

  final Widget body;
  final String saveLabel;
  final VoidCallback onSave;
  final bool quickEntry;

  @override
  State<_RecordFormScaffold> createState() => _RecordFormScaffoldState();
}

class _RecordFormScaffoldState extends State<_RecordFormScaffold> {
  bool _savePressed = false;
  bool _closePressed = false;

  Widget _floatingAction({
    required Size viewport,
    required Size size,
    required lge.LiquidGlassAlignPosition position,
    required bool useGlass,
    required bool keyboardVisible,
    required bool pressed,
    required Widget child,
  }) {
    // The form reserves the area under Save. During IME animation there is
    // no scrolling content there to justify sampling the backdrop per frame.
    if (keyboardVisible) {
      return Positioned.fromRect(
        rect: position.resolve(viewport, size) & size,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: context.isDark ? kCardDark : Colors.white,
            borderRadius: BorderRadius.circular(999),
            boxShadow: [softShadow(context)],
          ),
          child: child,
        ),
      );
    }
    if (useGlass) {
      return ValoraPositionedGlass(
        width: size.width,
        height: size.height,
        position: position,
        style: valoraFloatingGlass(context, press: pressed ? 1 : 0),
        child: child,
      );
    }

    final offset = position.resolve(viewport, size);
    return Positioned.fromRect(
      rect: offset & size,
      child: ValoraLiquidGlassSurface(
        height: size.height,
        radius: 999,
        tintOpacity: .16,
        blurSigma: .52,
        child: child,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final safe = MediaQuery.paddingOf(context);
    final keyboardVisible = MediaQuery.viewInsetsOf(context).bottom > 0;
    final useGlass = valoraUseSceneLiquidGlass(context);
    final saveHeight = keyboardVisible ? kValoraMinimumTouchTarget : 58.0;
    final restingBottom = widget.quickEntry ? 18.0 : 16.0;
    final saveBottom = safe.bottom + (keyboardVisible ? 8.0 : restingBottom);
    final footerHeight = saveHeight + saveBottom + 8;

    return GradientScaffold(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final viewport = constraints.biggest;
          final safeWidth = viewport.width - safe.horizontal;
          final availableWidth = math.max(0.0, safeWidth - 32);
          final saveWidth = widget.quickEntry
              ? math
                    .min(availableWidth, (safeWidth - 144).clamp(184.0, 230.0))
                    .toDouble()
              : availableWidth;
          final minimumHeight = footerHeight + kValoraMinimumTouchTarget;
          final showSave =
              saveWidth >= kValoraMinimumTouchTarget &&
              viewport.height - safe.top >= minimumHeight;

          final body = Stack(
            fit: StackFit.expand,
            children: [
              const Positioned(
                left: 0,
                right: 0,
                top: 0,
                height: 360,
                child: RepaintBoundary(child: HomeTopGradientWash()),
              ),
              Padding(
                padding: EdgeInsets.only(bottom: showSave ? footerHeight : 0),
                child: widget.body,
              ),
            ],
          );
          final actions = <Widget>[];

          if (widget.quickEntry) {
            const baseSize = kValoraMinimumTouchTarget;
            final extent = baseSize * (useGlass && _closePressed ? 1.045 : 1);
            final growth = (extent - baseSize) / 2;
            actions.add(
              _floatingAction(
                viewport: viewport,
                size: Size.square(extent),
                position: lge.LiquidGlassAlignPosition(
                  alignment: Alignment.topLeft,
                  margin: EdgeInsets.only(
                    left: safe.left + 12 - growth,
                    top: safe.top + 10 - growth,
                  ),
                ),
                useGlass: useGlass,
                keyboardVisible: keyboardVisible,
                pressed: _closePressed,
                child: Tooltip(
                  message: tr('common.cancel'),
                  child: InkWell(
                    customBorder: const CircleBorder(),
                    onHighlightChanged: useGlass
                        ? (pressed) => setState(() => _closePressed = pressed)
                        : null,
                    onTap: () {
                      lightHaptic();
                      Navigator.pop(context);
                    },
                    child: const Icon(Icons.close_rounded),
                  ),
                ),
              ),
            );
          }

          if (showSave) {
            final scale = useGlass && _savePressed ? 1.038 : 1.0;
            final lensHeight = saveHeight * scale;
            final content = ValoraGlassSaveContent(
              label: widget.saveLabel,
              icon: Icons.check_rounded,
              onPressed: () {
                mediumHaptic();
                widget.onSave();
              },
              onPressChanged: useGlass
                  ? (pressed) => setState(() => _savePressed = pressed)
                  : null,
            );
            actions.add(
              _floatingAction(
                viewport: viewport,
                size: Size(saveWidth * scale, lensHeight),
                position: lge.LiquidGlassAlignPosition(
                  alignment: Alignment.bottomCenter,
                  margin: EdgeInsets.only(
                    left: safe.left,
                    right: safe.right,
                    bottom: saveBottom - (lensHeight - saveHeight) / 2,
                  ),
                ),
                useGlass: useGlass,
                keyboardVisible: keyboardVisible,
                pressed: _savePressed,
                child: content,
              ),
            );
          }

          if (!useGlass) {
            return Stack(fit: StackFit.expand, children: [body, ...actions]);
          }

          return lge.LiquidGlassView(
            realTimeCapture:
                !keyboardVisible && valoraLiquidGlassRealtimeCapture(context),
            useSync: valoraLiquidGlassUseSync(context),
            refreshRate: valoraLiquidGlassRefreshRate(context),
            pixelRatio: liquidGlassCapturePixelRatio(
              context,
              duringInteraction: _savePressed || _closePressed,
            ),
            backgroundWidget: ValoraGlassSceneBackground(
              child: RepaintBoundary(child: body),
            ),
            child: Stack(fit: StackFit.expand, children: actions),
          );
        },
      ),
    );
  }
}

class ValoraGlassSaveContent extends StatefulWidget {
  final String label;
  final VoidCallback onPressed;
  final IconData? icon;
  final ValueChanged<bool>? onPressChanged;
  const ValoraGlassSaveContent({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.onPressChanged,
  });

  @override
  State<ValoraGlassSaveContent> createState() => _ValoraGlassSaveContentState();
}

class _ValoraGlassSaveContentState extends State<ValoraGlassSaveContent> {
  bool down = false;

  @override
  Widget build(BuildContext context) {
    final dark = context.isDark;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) {
        setState(() => down = true);
        widget.onPressChanged?.call(true);
      },
      onTapCancel: () {
        setState(() => down = false);
        widget.onPressChanged?.call(false);
      },
      onTapUp: (_) {
        setState(() => down = false);
        widget.onPressChanged?.call(false);
      },
      onTap: widget.onPressed,
      child: _ValoraPressFeedback(
        pressed: down,
        child: Center(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (widget.icon != null) ...[
                Icon(
                  widget.icon,
                  size: 20,
                  color: dark
                      ? Colors.white.withOpacity(.96)
                      : kText.withOpacity(.95),
                ),
                const SizedBox(width: 7),
              ],
              Text(
                widget.label,
                style: TextStyle(
                  fontSize: 16.5,
                  fontWeight: FontWeight.normal,
                  color: dark
                      ? Colors.white.withOpacity(.96)
                      : kText.withOpacity(.95),
                  letterSpacing: .08,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class LiquidSaveButton extends StatefulWidget {
  final String label;
  final VoidCallback onPressed;
  final IconData? icon;
  const LiquidSaveButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
  });

  @override
  State<LiquidSaveButton> createState() => _LiquidSaveButtonState();
}

class _LiquidSaveButtonState extends State<LiquidSaveButton> {
  bool down = false;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => setState(() => down = true),
      onTapCancel: () => setState(() => down = false),
      onTapUp: (_) => setState(() => down = false),
      onTap: widget.onPressed,
      child: _ValoraPressFeedback(
        pressed: down,
        child: ValoraLiquidGlassSurface(
          height: 58,
          radius: 999,
          distortion: .11,
          distortionWidth: 36,
          blurSigma: .55,
          pixelRatio: .52,
          tintOpacity: context.isDark ? .11 : .21,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (widget.icon != null) ...[
                Icon(
                  widget.icon,
                  size: 19,
                  color: context.isDark ? Colors.white : kText,
                ),
                const SizedBox(width: 6),
              ],
              Text(
                widget.label,
                style: TextStyle(
                  fontSize: 16.5,
                  fontWeight: FontWeight.normal,
                  color: context.isDark
                      ? Colors.white.withOpacity(.94)
                      : kText.withOpacity(.94),
                  letterSpacing: .08,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
