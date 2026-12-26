part of '../main.dart';

const _quickAddMotionTag = ValoraMotionTag('compose', 'quick-add');
const _dockBottomGap = 8.0;
const _dockHeight = 64.0;

class _QuickAddAnchor extends StatelessWidget {
  final Widget child;

  const _QuickAddAnchor({required this.child});

  @override
  Widget build(BuildContext context) => ValoraSharedSurface(
    tag: _quickAddMotionTag,
    flightChild: const Center(child: Icon(Icons.add_rounded, size: 28)),
    child: child,
  );
}

class ShellPage extends StatefulWidget {
  const ShellPage({super.key});

  @override
  State<ShellPage> createState() => _ShellPageState();
}

class _ShellPageState extends State<ShellPage> {
  int index = 0;
  bool _handledInitialIntent = false;
  bool _autoShowingOnboarding = false;
  bool _onboardingPromptShown = false;
  bool _dockMagicActive = false;
  _OnboardingOverlayRequest? _onboardingRequest;
  int _onboardingIndex = 0;
  Timer? _onboardingRetryTimer;
  int _cloudStatusRequest = 0;
  String? _lastCloudBackupWarning;
  // Reparent the same viewport when switching between dock and rail.
  final _pageViewKey = GlobalKey();
  late final PageController _pageController;
  @override
  void initState() {
    super.initState();
    _pageController = PageController(initialPage: index);
    _onboardingOverlayRequest.addListener(_handleOnboardingRequest);
    NativeBridge.listenIncomingIntents(
      _handleIntentInfo,
      onCloudBackupStatusChanged: () {
        if (mounted) unawaited(_checkCloudBackupStatus());
      },
    );
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted || _handledInitialIntent) return;
      _handledInitialIntent = true;
      await _handleIntentInfo(await NativeBridge.getInitialIntentInfo() ?? '');
      if (!mounted) return;
      unawaited(_checkCloudBackupStatus());
      _prewarmAnalyticsSnapshot();
      await _maybeAutoStartOnboarding();
    });
  }

  String _cloudStatusIdentity(CloudSyncSettings cloud) => [
    cloud.provider.name,
    cloud.serverUrl.trim(),
    cloud.remotePath.trim(),
    cloud.credentialBinding ?? '',
  ].join('\u0000');

  Future<void> _checkCloudBackupStatus() async {
    if (!mounted) return;
    final cloud = context.readStore.settings.cloudSync;
    if (!cloud.enabled || !cloud.autoUploadOnSave) {
      _lastCloudBackupWarning = null;
      return;
    }
    final request = ++_cloudStatusRequest;
    final identity = _cloudStatusIdentity(cloud);
    final result = await const LocalSqliteStorage().loadCloudBackupStatus(
      cloud,
    );
    if (!mounted || request != _cloudStatusRequest) return;
    final current = context.readStore.settings.cloudSync;
    if (!current.enabled ||
        !current.autoUploadOnSave ||
        identity != _cloudStatusIdentity(current))
      return;
    final status = result?['state']?.toString() ?? '';
    final key = switch (status) {
      'conflict' => 'settings.cloudAutoStatusConflict',
      'retrying' => 'settings.cloudAutoStatusRetrying',
      'failed' => 'settings.cloudAutoStatusFailed',
      _ => null,
    };
    if (key == null) {
      _lastCloudBackupWarning = null;
      return;
    }
    final warning = '$identity\u0000$status';
    if (_lastCloudBackupWarning == warning) return;
    _lastCloudBackupWarning = warning;
    showNativeSnack(context, tr(key));
  }

  Future<void> _maybeAutoStartOnboarding() async {
    final store = context.readStore;
    if (store.settings.onboardingCompleted ||
        _autoShowingOnboarding ||
        _onboardingPromptShown ||
        _onboardingRequest != null)
      return;
    _autoShowingOnboarding = true;
    _onboardingPromptShown = true;
    _onboardingRetryTimer?.cancel();
    try {
      if (_pageController.hasClients) _pageController.jumpToPage(0);
      if (index != 0 && mounted) setState(() => index = 0);
      // Do not auto-open the overlay anymore. First launch can be busy with
      // intent handling, PageView layout, store hydration and glass capture.
      // A stable consent dialog avoids the old "flash and disappear" race.
      await Future<void>.delayed(const Duration(milliseconds: 520));
      if (!mounted ||
          store.settings.onboardingCompleted ||
          _onboardingRequest != null)
        return;
      final route = ModalRoute.of(context);
      if (route != null && !route.isCurrent) return;
      final agreed = await _showOnboardingPrompt();
      if (!mounted ||
          store.settings.onboardingCompleted ||
          _onboardingRequest != null)
        return;
      if (agreed == true) {
        _beginOnboarding(
          _OnboardingOverlayRequest(
            markSeen: true,
            completer: Completer<void>(),
          ),
        );
      }
      // If the user declines, do not mark the tutorial as completed. It will be
      // offered again on next app launch because the user still has not watched
      // it once.
    } finally {
      _autoShowingOnboarding = false;
    }
  }

  Future<bool?> _showOnboardingPrompt() {
    return showDialog<bool>(
      context: context,
      animationStyle: _valoraDialogAnimationStyle(context),
      barrierDismissible: false,
      builder: (dialogContext) {
        final dark = Theme.of(dialogContext).brightness == Brightness.dark;
        final glass = valoraUseSceneLiquidGlass(dialogContext);
        return Dialog(
          insetPadding: const EdgeInsets.symmetric(horizontal: 22),
          backgroundColor: Colors.transparent,
          child: ValoraGlassBackdrop(
            radius: 30,
            blur: 14,
            child: Container(
              padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
              decoration: BoxDecoration(
                color: dark
                    ? kCardDark.withOpacity(glass ? .72 : .94)
                    : Colors.white.withOpacity(glass ? .70 : .94),
                borderRadius: BorderRadius.circular(30),
                border: Border.all(
                  color: dark
                      ? Colors.white.withOpacity(.10)
                      : Colors.white.withOpacity(.78),
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(dark ? .28 : .10),
                    blurRadius: 28,
                    offset: const Offset(0, 14),
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: kBrand.withOpacity(dark ? .22 : .16),
                          borderRadius: BorderRadius.circular(18),
                        ),
                        child: Icon(
                          Icons.school_rounded,
                          color: dark ? Colors.white : kText,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          tr('shell.tutorial.promptTitle'),
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            color: dark ? Colors.white : kText,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    tr('shell.tutorial.promptDesc'),
                    style: TextStyle(
                      fontSize: 13.5,
                      height: 1.45,
                      color: dark ? Colors.white.withOpacity(.72) : kMuted,
                    ),
                  ),
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () =>
                              Navigator.of(dialogContext).pop(false),
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size.fromHeight(48),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(18),
                            ),
                          ),
                          child: Text(tr('shell.tutorial.notNow')),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: FilledButton(
                          onPressed: () =>
                              Navigator.of(dialogContext).pop(true),
                          style: FilledButton.styleFrom(
                            minimumSize: const Size.fromHeight(48),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(18),
                            ),
                          ),
                          child: Text(tr('shell.tutorial.start')),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  void _handleOnboardingRequest() {
    final request = _onboardingOverlayRequest.value;
    if (request == null || !mounted) return;
    _onboardingOverlayRequest.value = null;
    _beginOnboarding(request);
  }

  void _beginOnboarding(_OnboardingOverlayRequest request) {
    if (_onboardingRequest != null) {
      if (!request.completer.isCompleted) request.completer.complete();
      return;
    }
    setState(() {
      _onboardingRequest = request;
      _onboardingIndex = 0;
      index = 0;
    });
    if (_pageController.hasClients) {
      _pageController.jumpToPage(0);
    }
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => _settleShellOnboardingTarget(),
    );
  }

  @override
  void dispose() {
    _onboardingRetryTimer?.cancel();
    _onboardingOverlayRequest.removeListener(_handleOnboardingRequest);
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _handleIntentInfo(String raw) async {
    if (!mounted || raw.isEmpty) return;
    if (raw.contains('com.valora.assets.ADD_WISH')) {
      openCompose(context, ComposeTab.wish);
    } else if (raw.contains('com.valora.assets.ADD_ASSET')) {
      openCompose(context, ComposeTab.asset);
    } else {
      final payload = nativeJsonMap(raw);
      if ((payload['action'] ?? '').toString() !=
          'android.intent.action.SEND') {
        return;
      }
      final mimeType = (payload['type'] ?? '').toString().toLowerCase();
      final sharedUri = (payload['uri'] ?? '').toString().trim();
      String? initialIcon;
      if (sharedUri.isNotEmpty && mimeType.startsWith('image/')) {
        initialIcon = await NativeBridge.persistImageUri(sharedUri);
        if (!mounted) return;
      }
      var initialName = (payload['text'] ?? '')
          .toString()
          .replaceAll(RegExp(r'\s+'), ' ')
          .trim();
      if (initialName.length > 80) initialName = initialName.substring(0, 80);
      if (initialName.isEmpty && (initialIcon?.isEmpty ?? true)) return;
      openCompose(
        context,
        ComposeTab.asset,
        initialName: initialName.isEmpty ? null : initialName,
        initialIcon: initialIcon,
      );
    }
  }

  void _prewarmAnalyticsSnapshot() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      // 预先把分析页所需的聚合数据缓存好，避免从设置页切到分析页时首帧卡顿。
      context.readStore.analyticsSnapshot;
    });
  }

  void _goToTab(int v) {
    final next = v.clamp(0, 3).toInt();
    if (next == index) {
      lightHaptic();
      if (next == 2 || next == 3) _prewarmAnalyticsSnapshot();
      return;
    }
    if (next == 2 || next == 3) _prewarmAnalyticsSnapshot();
    tapHaptic();
    setState(() => index = next);
    _moveToPage(next);
  }

  Future<void> _moveToPage(int next) async {
    if (!_pageController.hasClients) return;
    final distance = ((_pageController.page ?? index.toDouble()) - next).abs();
    final duration = _ValoraMotion.spatial(context, _ValoraMotion.peer);
    if (distance > 1 || duration == Duration.zero) {
      _pageController.jumpToPage(next);
    } else {
      await _pageController.animateToPage(
        next,
        duration: duration,
        curve: _ValoraMotion.ease,
      );
    }
  }

  List<_TutorialStepData> _shellOnboardingSteps(AppStore store) {
    final hasAsset = store.assets.isNotEmpty;
    return <_TutorialStepData>[
      _TutorialStepData(
        title: tr('shell.tutorial.step1Title'),
        subtitle: tr('shell.tutorial.step1Subtitle'),
        hint: tr('shell.tutorial.step1Hint'),
        icon: Icons.inventory_2_rounded,
        color: Color(0xFF7CC6F2),
        targetId: 'home.overview',
        tabIndex: 0,
      ),
      _TutorialStepData(
        title: tr('shell.tutorial.step2Title'),
        subtitle: tr('shell.tutorial.step2Subtitle'),
        hint: tr('shell.tutorial.step2Hint'),
        icon: Icons.tune_rounded,
        color: Color(0xFF8FD0F6),
        targetId: 'home.filters',
        tabIndex: 0,
      ),
      _TutorialStepData(
        title: hasAsset
            ? tr('shell.tutorial.step3TitleA')
            : tr('shell.tutorial.step3TitleB'),
        subtitle: hasAsset
            ? tr('shell.tutorial.step3SubtitleA')
            : tr('shell.tutorial.step3SubtitleB'),
        hint: hasAsset
            ? tr('shell.tutorial.step3HintA')
            : tr('shell.tutorial.step3HintB'),
        icon: Icons.view_agenda_rounded,
        color: const Color(0xFF9FD8F8),
        targetId: hasAsset ? 'home.assetCard' : 'home.empty',
        tabIndex: 0,
      ),
      _TutorialStepData(
        title: tr('shell.tutorial.step4Title'),
        subtitle: tr('shell.tutorial.step4Subtitle'),
        hint: tr('shell.tutorial.step4Hint'),
        icon: Icons.space_dashboard_rounded,
        color: Color(0xFFFFDC65),
        targetId: 'shell.dock',
        tabIndex: 0,
      ),
      _TutorialStepData(
        title: tr('shell.tutorial.step5Title'),
        subtitle: tr('shell.tutorial.step5Subtitle'),
        hint: tr('shell.tutorial.step5Hint'),
        icon: Icons.add_circle_rounded,
        color: Color(0xFFBDEB7E),
        targetId: 'shell.addButton',
        tabIndex: 0,
      ),
      _TutorialStepData(
        title: tr('shell.tutorial.step6Title'),
        subtitle: tr('shell.tutorial.step6Subtitle'),
        hint: tr('shell.tutorial.step6Hint'),
        icon: Icons.shopping_bag_rounded,
        color: Color(0xFFE8F7FE),
        targetId: 'wish.summary',
        tabIndex: 1,
      ),
      _TutorialStepData(
        title: tr('shell.tutorial.step7Title'),
        subtitle: tr('shell.tutorial.step7Subtitle'),
        hint: tr('shell.tutorial.step7Hint'),
        icon: Icons.analytics_rounded,
        color: Color(0xFF8998F4),
        targetId: 'analytics.core',
        tabIndex: 2,
      ),
      _TutorialStepData(
        title: tr('shell.tutorial.step8Title'),
        subtitle: tr('shell.tutorial.step8Subtitle'),
        hint: tr('shell.tutorial.step8Hint'),
        icon: Icons.health_and_safety_rounded,
        color: Color(0xFFC8EBFF),
        targetId: 'analytics.lifecycle',
        tabIndex: 2,
      ),
      _TutorialStepData(
        title: tr('shell.tutorial.step9Title'),
        subtitle: tr('shell.tutorial.step9Subtitle'),
        hint: tr('shell.tutorial.step9Hint'),
        icon: Icons.settings_rounded,
        color: Color(0xFFD8E7FF),
        targetId: 'settings.menu',
        tabIndex: 3,
      ),
      _TutorialStepData(
        title: tr('shell.tutorial.step10Title'),
        subtitle: tr('shell.tutorial.step10Subtitle'),
        hint: tr('shell.tutorial.step10Hint'),
        icon: Icons.school_rounded,
        color: Color(0xFFBDEB7E),
        targetId: 'settings.search',
        tabIndex: 3,
      ),
    ];
  }

  Future<void> _settleShellOnboardingTarget() async {
    if (!mounted || _onboardingRequest == null) return;
    final steps = _shellOnboardingSteps(context.readStore);
    if (_onboardingIndex >= steps.length) return;
    final stepIndex = _onboardingIndex;
    final request = _onboardingRequest;
    final step = steps[stepIndex];
    if (index != step.tabIndex) {
      setState(() => index = step.tabIndex.clamp(0, 3).toInt());
      await _moveToPage(index);
    }
    for (final delay in const [120, 260, 420]) {
      await Future<void>.delayed(Duration(milliseconds: delay));
      if (!mounted ||
          _onboardingRequest != request ||
          _onboardingIndex != stepIndex)
        return;
      await _TutorialTargetRegistry.ensureVisible(
        step.targetId,
        MediaQuery.sizeOf(context),
      );
      if (mounted) setState(() {});
    }
  }

  Future<void> _advanceOnboarding(int next) async {
    final request = _onboardingRequest;
    if (request == null) return;
    final steps = _shellOnboardingSteps(context.readStore);
    if (next < 0) return;
    if (next >= steps.length) {
      await _closeOnboarding(completed: true);
      return;
    }
    selectionHaptic();
    setState(() => _onboardingIndex = next);
    await _settleShellOnboardingTarget();
  }

  Future<void> _closeOnboarding({required bool completed}) async {
    final request = _onboardingRequest;
    if (request == null) return;
    if (request.markSeen && completed) {
      final store = context.readStore;
      await store.updateSettings(
        store.settings.copyWith(onboardingCompleted: true),
      );
    }
    if (!mounted) return;
    setState(() {
      _onboardingRequest = null;
    });
    if (!request.completer.isCompleted) request.completer.complete();
  }

  void _setDockMagicActive(bool active) {
    if (_dockMagicActive == active || !mounted) return;
    if (active && valoraMotionTier(context) != ValoraMotionTier.full) return;
    setState(() => _dockMagicActive = active);
  }

  @override
  Widget build(BuildContext context) {
    final store = context.readStore;
    final pages = const [
      AssetHomePage(),
      WishHomePage(),
      AnalyticsHomePage(),
      SettingsHomePage(),
    ];
    final safe = MediaQuery.viewPaddingOf(context);
    final screen = MediaQuery.sizeOf(context);
    final showRail = valoraUsesNavigationRail(context);
    final dockWidth = math
        .min(screen.width - 124, 404.0)
        .clamp(192.0, 404.0)
        .toDouble();
    final fullMotion = valoraMotionTier(context) == ValoraMotionTier.full;
    final dockEngaged = fullMotion && _dockMagicActive;
    final dockMagicScale = dockEngaged ? 1.04 : 1.0;
    final dockGlassWidth = dockWidth * dockMagicScale;
    final dockGlassHeight = _dockHeight * (dockEngaged ? 1.06 : 1.0);
    final dockGlassLeft = math.max(14.0, 24 - (dockGlassWidth - dockWidth) / 2);
    final dockGlassBottom =
        _dockBottomGap + safe.bottom - (dockGlassHeight - _dockHeight) * .18;
    const addSize = 58.0;

    final shellBackground = Stack(
      children: [
        Positioned(
          left: 0,
          right: 0,
          top: 0,
          height: 380,
          child: AnimatedBuilder(
            animation: _pageController,
            child: const HomeTopGradientWash(),
            builder: (context, background) {
              final page = _pageController.positions.length == 1
                  ? _pageController.page ?? index.toDouble()
                  : index.toDouble();
              final distance = math.min(page.abs(), math.max(0.0, 2 - page));
              final opacity = fullMotion
                  ? (1 - distance).clamp(0.0, 1.0).toDouble()
                  : (index == 0 || index >= 2 ? 1.0 : 0.0);
              return opacity == 0
                  ? const SizedBox.shrink()
                  : Opacity(opacity: opacity, child: background);
            },
          ),
        ),
        SafeArea(
          bottom: false,
          child: PageView(
            key: _pageViewKey,
            controller: _pageController,
            clipBehavior: Clip.hardEdge,
            pageSnapping: true,
            allowImplicitScrolling: false,
            physics: const BouncingScrollPhysics(),
            onPageChanged: (v) {
              if (v == 2 || v == 3) _prewarmAnalyticsSnapshot();
              if (v != index) {
                lightHaptic();
                setState(() => index = v);
              }
            },
            children: pages,
          ),
        ),
      ],
    );

    final useLiquidGlass = valoraUseSceneLiquidGlass(context);
    final dock = LiquidDock(
      index: index,
      onChanged: _goToTab,
      useLiquidGlass: useLiquidGlass,
      onInteractionChanged: _setDockMagicActive,
    );
    final addButton = TutorialTargetAnchor(
      id: 'shell.addButton',
      child: _QuickAddAnchor(
        child: GlassAddButton(
          onTap: () => openCompose(
            context,
            index == 1 ? ComposeTab.wish : ComposeTab.asset,
          ),
        ),
      ),
    );

    Widget shellLayer;
    if (showRail) {
      shellLayer = SafeArea(
        right: false,
        top: false,
        bottom: false,
        child: Row(
          children: [
            SafeArea(
              left: false,
              right: false,
              child: TutorialTargetAnchor(
                id: 'shell.dock',
                child: NavigationRail(
                  scrollable: true,
                  backgroundColor: Theme.of(context).colorScheme.surface,
                  labelType: NavigationRailLabelType.all,
                  leading: TutorialTargetAnchor(
                    id: 'shell.addButton',
                    child: _QuickAddAnchor(
                      child: FloatingActionButton.small(
                        heroTag: null,
                        tooltip: tr('common.add'),
                        onPressed: () => openCompose(
                          context,
                          index == 1 ? ComposeTab.wish : ComposeTab.asset,
                        ),
                        child: const Icon(Icons.add_rounded),
                      ),
                    ),
                  ),
                  selectedIndex: index,
                  onDestinationSelected: _goToTab,
                  destinations: [
                    for (final item in _dockItems())
                      NavigationRailDestination(
                        icon: Icon(item.icon),
                        label: Text(item.label),
                      ),
                  ],
                ),
              ),
            ),
            const VerticalDivider(width: 1),
            Expanded(
              child: ValoraAdaptiveContent(
                maxWidth: 1040,
                child: shellBackground,
              ),
            ),
          ],
        ),
      );
    } else if (useLiquidGlass) {
      shellLayer = lge.LiquidGlassView(
        realTimeCapture: valoraLiquidGlassRealtimeCapture(context),
        useSync: valoraLiquidGlassUseSync(context),
        refreshRate: valoraLiquidGlassRefreshRate(context),
        pixelRatio: liquidGlassCapturePixelRatio(context),
        backgroundWidget: ValoraGlassSceneBackground(
          child: RepaintBoundary(child: shellBackground),
        ),
        child: ValoraGlassNavigation(
          index: index,
          onChanged: _goToTab,
          onAdd: () => openCompose(
            context,
            index == 1 ? ComposeTab.wish : ComposeTab.asset,
          ),
          dockWidth: dockWidth,
          dockHeight: _dockHeight,
          addSize: addSize,
          safeBottom: safe.bottom,
        ),
      );
    } else {
      shellLayer = Stack(
        children: [
          shellBackground,
          AnimatedPositioned(
            duration: _ValoraMotion.spatial(context, _ValoraMotion.control),
            curve: _ValoraMotion.spring,
            left: dockGlassLeft,
            bottom: dockGlassBottom,
            width: dockGlassWidth,
            height: dockGlassHeight,
            child: ValoraLiquidGlassSurface(
              height: dockGlassHeight,
              radius: 999,
              tintOpacity: .14,
              blurSigma: .42,
              child: dock,
            ),
          ),
          Positioned(
            right: 24,
            bottom: _dockBottomGap + safe.bottom + (_dockHeight - addSize) / 2,
            width: addSize,
            height: addSize,
            child: ValoraLiquidGlassSurface(
              height: addSize,
              radius: 999,
              circular: true,
              tintOpacity: .16,
              blurSigma: .52,
              child: addButton,
            ),
          ),
        ],
      );
    }

    return GradientScaffold(
      child: Stack(
        children: [
          shellLayer,
          if (_onboardingRequest != null)
            Builder(
              builder: (context) {
                final tutorialSteps = _shellOnboardingSteps(store);
                final safeIndex = _onboardingIndex
                    .clamp(0, math.max(0, tutorialSteps.length - 1))
                    .toInt();
                return Positioned.fill(
                  child: _ShellOnboardingOverlay(
                    step: tutorialSteps[safeIndex],
                    index: safeIndex,
                    total: tutorialSteps.length,
                    onPrevious: safeIndex == 0
                        ? null
                        : () => _advanceOnboarding(safeIndex - 1),
                    onNext: () => _advanceOnboarding(safeIndex + 1),
                    onSkip: () => _closeOnboarding(completed: false),
                  ),
                );
              },
            ),
          StoreSelector<PersistenceSaveState>(
            store: store,
            selector: (store) => store.persistenceState,
            builder: (context, state) {
              if (!state.isSaving && !state.isFailed) {
                return const SizedBox.shrink();
              }
              return Positioned(
                left: 14,
                right: 14,
                bottom: safe.bottom + (showRail ? 16 : 100),
                child: PersistenceStatusBanner(store: store, state: state),
              );
            },
          ),
        ],
      ),
    );
  }

  void openCompose(
    BuildContext context,
    ComposeTab tab, {
    String? initialName,
    String? initialIcon,
  }) {
    final navigator = Navigator.of(context);
    if (ModalRoute.isCurrentOf(context) != true ||
        navigator.userGestureInProgress)
      return;
    mediumHaptic();
    navigator.push(
      valoraSharedRoute<void>(
        context,
        ComposePage(
          initialTab: tab,
          initialName: initialName,
          initialIcon: initialIcon,
          entryMotionTag: _quickAddMotionTag,
        ),
      ),
    );
  }
}

class PersistenceStatusBanner extends StatelessWidget {
  final AppStore store;
  final PersistenceSaveState state;

  const PersistenceStatusBanner({
    super.key,
    required this.store,
    required this.state,
  });

  @override
  Widget build(BuildContext context) {
    final failed = state.isFailed;
    final scheme = Theme.of(context).colorScheme;
    final message = tr(
      failed ? 'store.persistence.failed' : 'store.persistence.saving',
    );
    return Semantics(
      container: true,
      liveRegion: true,
      label: message,
      child: Material(
        elevation: 4,
        color: failed ? scheme.errorContainer : scheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(kRadiusMd),
        clipBehavior: Clip.antiAlias,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 10, 8, 10),
          child: Row(
            children: [
              failed
                  ? Icon(
                      Icons.warning_amber_rounded,
                      color: scheme.onErrorContainer,
                    )
                  : SizedBox(
                      width: 18,
                      height: 18,
                      child: _ValoraBusyIndicator(
                        strokeWidth: 2,
                        color: scheme.primary,
                      ),
                    ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  message,
                  style: TextStyle(
                    color: failed ? scheme.onErrorContainer : scheme.onSurface,
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                  ),
                ),
              ),
              if (failed)
                Semantics(
                  button: true,
                  label: tr('store.persistence.retry'),
                  child: TextButton(
                    onPressed: () async {
                      try {
                        await store.retryPersistence();
                        if (!context.mounted) return;
                        showNativeSnack(
                          context,
                          tr('store.persistence.retryDone'),
                        );
                      } catch (_) {
                        if (!context.mounted) return;
                        showNativeSnack(
                          context,
                          tr('store.persistence.retryFailed'),
                        );
                      }
                    },
                    child: Text(tr('store.persistence.retry')),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ShellOnboardingOverlay extends StatelessWidget {
  final _TutorialStepData step;
  final int index;
  final int total;
  final VoidCallback? onPrevious;
  final VoidCallback onNext;
  final VoidCallback onSkip;

  const _ShellOnboardingOverlay({
    required this.step,
    required this.index,
    required this.total,
    required this.onPrevious,
    required this.onNext,
    required this.onSkip,
  });

  @override
  Widget build(BuildContext context) {
    return _MeasuredTutorialOverlay(
      step: step,
      index: index,
      total: total,
      onPrevious: onPrevious,
      onNext: onNext,
      onSkip: onSkip,
    );
  }
}

/// Library-backed navigation and action, layered over a LiquidGlassView.
class ValoraGlassNavigation extends StatefulWidget {
  const ValoraGlassNavigation({
    super.key,
    required this.index,
    required this.onChanged,
    required this.onAdd,
    required this.dockWidth,
    required this.dockHeight,
    required this.addSize,
    required this.safeBottom,
  });

  final int index;
  final ValueChanged<int> onChanged;
  final VoidCallback onAdd;
  final double dockWidth, dockHeight, addSize, safeBottom;

  @override
  State<ValoraGlassNavigation> createState() => _ValoraGlassNavigationState();
}

class _ValoraGlassNavigationState extends State<ValoraGlassNavigation> {
  int? _dragIndex;
  int? _pointer;

  void _previewDrag(double x) {
    final next = (x / (widget.dockWidth / 4)).floor().clamp(0, 3);
    if (_dragIndex != next) {
      setState(() => _dragIndex = next);
      selectionHaptic();
    }
  }

  void _finishDrag(int pointer, {required bool commit}) {
    if (pointer != _pointer) return;
    _pointer = null;
    final target = _dragIndex;
    if (target == null) return;
    setState(() => _dragIndex = null);
    if (commit) widget.onChanged(target);
  }

  @override
  Widget build(BuildContext context) {
    final dark = context.isDark;
    final fullMotion = valoraMotionTier(context) == ValoraMotionTier.full;
    // On a live shader backend the library places its morphing bar itself.
    // In its capture fallback (and in reduced motion), place the plain bar.
    final morph = fullMotion && ui.ImageFilter.isShaderFilterSupported;
    final items = _dockItems();
    final glass = valoraFloatingGlass(context);
    final adaptive = lge.LiquidGlassAdaptivity(
      glassColorOnLight: Colors.white.withValues(
        alpha: .28 + .20 * context.store.settings.liquidGlassSoftness,
      ),
      glassColorOnDark: const Color(0xFF15171C).withValues(
        alpha: .44 + .14 * context.store.settings.liquidGlassSoftness,
      ),
      darkBelow: .43,
      lightAbove: .60,
      continuousGlassColor: true,
    );
    final bar = lge.LiquidGlassTabBar(
      key: const ValueKey('valora.shell.library-tab-bar'),
      items: [
        for (final item in items) lge.LiquidGlassTabBarItem(icon: item.icon),
      ],
      selectedIndex: _dragIndex ?? widget.index,
      onChanged: widget.onChanged,
      width: widget.dockWidth,
      height: widget.dockHeight,
      alignment: Alignment.bottomLeft,
      margin: const EdgeInsets.only(left: 24, bottom: _dockBottomGap),
      itemPadding: 6,
      itemStyle: lge.LiquidGlassTabItemStyle(
        selectedColor: dark ? Colors.white : kText,
        unselectedColor: dark
            ? const Color(0xFFA8B5C4)
            : const Color(0xFF748391),
        iconSize: 23,
        underGlassIconSize: 27,
      ),
      style: glass.copyWith(adaptivity: adaptive),
      pillStyle: lge.LiquidGlassTabPillStyle(
        mode: morph
            ? lge.LiquidGlassPillMode.both
            : lge.LiquidGlassPillMode.none,
        animated: morph && _dragIndex == null,
        animationDuration: _ValoraMotion.spatial(
          context,
          _ValoraMotion.selection,
        ),
        confineToBar: true,
        color: dark ? const Color(0x44FFFFFF) : const Color(0x77FFFFFF),
        glassStyle: lge.LiquidGlassStyle(
          shape: const lge.LiquidGlassShape.continuousRoundedRectangle(
            cornerRadius: 999,
          ),
          color: dark ? const Color(0x1FFFFFFF) : const Color(0x30FFFFFF),
          blur: 1.5,
          refractionIndex: 1.18,
          refractionWidth: 9,
          specular: _glassRim,
        ),
      ),
    );
    final Widget positionedBar = morph
        ? Positioned.fill(child: ExcludeSemantics(child: bar))
        : Positioned(
            left: 24,
            bottom: widget.safeBottom + _dockBottomGap,
            width: widget.dockWidth,
            height: widget.dockHeight,
            child: ExcludeSemantics(
              child: Listener(
                behavior: HitTestBehavior.translucent,
                onPointerDown: (event) => _pointer ??= event.pointer,
                onPointerUp: (event) =>
                    _finishDrag(event.pointer, commit: true),
                onPointerCancel: (event) =>
                    _finishDrag(event.pointer, commit: false),
                child: GestureDetector(
                  behavior: HitTestBehavior.translucent,
                  onHorizontalDragStart: (d) =>
                      _previewDrag(d.localPosition.dx),
                  onHorizontalDragUpdate: (d) =>
                      _previewDrag(d.localPosition.dx),
                  child: bar,
                ),
              ),
            ),
          );
    return Stack(
      children: [
        positionedBar,
        // The library's animated bar uses a raw pointer listener, so provide
        // explicit, individually actionable accessibility nodes as well.
        Positioned(
          left: 24,
          bottom: widget.safeBottom + _dockBottomGap,
          width: widget.dockWidth,
          height: widget.dockHeight,
          child: TutorialTargetAnchor(
            id: 'shell.dock',
            child: Row(
              children: [
                for (var i = 0; i < items.length; i++)
                  Expanded(
                    child: Semantics(
                      container: true,
                      button: true,
                      label: items[i].label,
                      selected: i == widget.index,
                      onTap: () => widget.onChanged(i),
                      child: const SizedBox.expand(),
                    ),
                  ),
              ],
            ),
          ),
        ),
        Positioned(
          right: 24,
          bottom:
              widget.safeBottom +
              _dockBottomGap +
              (widget.dockHeight - widget.addSize) / 2,
          width: widget.addSize,
          height: widget.addSize,
          child: TutorialTargetAnchor(
            id: 'shell.addButton',
            child: _QuickAddAnchor(
              child: Semantics(
                button: true,
                label: tr('common.add'),
                onTap: widget.onAdd,
                child: ExcludeSemantics(
                  child: lge.LiquidGlassBatch.exclude(
                    child: lge.LiquidGlassTabBarAction(
                      key: const ValueKey('valora.shell.library-add'),
                      icon: Icons.add_rounded,
                      onTap: widget.onAdd,
                      size: widget.addSize,
                      foregroundColor: dark ? Colors.white : kText,
                      touch: fullMotion
                          ? const lge.LiquidGlassTouch.flexing(
                              lge.LiquidGlassFlex(),
                            )
                          : null,
                      style: glass.copyWith(adaptivity: adaptive),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class LiquidDock extends StatefulWidget {
  final int index;
  final ValueChanged<int> onChanged;
  final bool useLiquidGlass;
  final ValueChanged<bool>? onInteractionChanged;
  const LiquidDock({
    super.key,
    required this.index,
    required this.onChanged,
    this.useLiquidGlass = true,
    this.onInteractionChanged,
  });

  @override
  State<LiquidDock> createState() => _LiquidDockState();
}

class _LiquidDockState extends State<LiquidDock> {
  bool _dragging = false;
  bool _fingerDown = false;
  int? _previewIndex;
  double _fingerX = 0;
  int? _pointer;

  void _setInteractionActive(bool active) {
    widget.onInteractionChanged?.call(active);
  }

  int _indexFromLocalX(double x, double width) {
    final itemWidth = math.max(width / 4, 1.0);
    return _physicalIndex((x / itemWidth).floor().clamp(0, 3).toInt());
  }

  int _physicalIndex(int logical) =>
      Directionality.of(context) == TextDirection.rtl ? 3 - logical : logical;

  void _setFinger(double x, double width, {bool preview = false}) {
    final next = _indexFromLocalX(x, width);
    _fingerX = x.clamp(0.0, width).toDouble();
    if (preview && next != _previewIndex) {
      _previewIndex = next;
      selectionHaptic();
    }
  }

  void _startDockSlide(DragStartDetails details, double width) {
    _dragging = true;
    _fingerDown = true;
    _setInteractionActive(true);
    _setFinger(details.localPosition.dx, width, preview: true);
    setState(() {});
  }

  void _updateDockSlide(DragUpdateDetails details, double width) {
    if (!_dragging) return;
    _setFinger(details.localPosition.dx, width, preview: true);
    setState(() {});
  }

  void _endDockSlide({required bool commit}) {
    if (!_dragging) return;
    final target = (_previewIndex ?? widget.index).clamp(0, 3).toInt();
    _dragging = false;
    _fingerDown = false;
    _setInteractionActive(false);
    _previewIndex = null;
    _fingerX = 0;
    setState(() {});
    if (commit && target != widget.index) {
      widget.onChanged(target);
    }
  }

  void _pointerDown(PointerDownEvent event, double width) {
    if (_pointer != null) return;
    _pointer = event.pointer;
    _fingerDown = true;
    _setInteractionActive(true);
    _setFinger(event.localPosition.dx, width, preview: true);
    setState(() {});
  }

  void _pointerMove(PointerMoveEvent event, double width) {
    if (event.pointer != _pointer) return;
    _fingerX = event.localPosition.dx.clamp(0.0, width).toDouble();
    setState(() {});
  }

  void _pointerFinished(int pointer, {required bool commit}) {
    if (pointer != _pointer) return;
    _pointer = null;
    if (_dragging) {
      _endDockSlide(commit: commit);
      return;
    }
    _fingerDown = false;
    _setInteractionActive(false);
    _previewIndex = null;
    _fingerX = 0;
    setState(() {});
  }

  double _dockLift() {
    if (!_fingerDown && !_dragging) return 0.0;
    return -6.0;
  }

  double _macScaleFor(int index, double itemWidth) {
    final visualIndex = (_dragging || _fingerDown)
        ? (_previewIndex ?? widget.index)
        : widget.index;
    final selectedBase = index == visualIndex ? 1.030 : .985;
    if (!_fingerDown && !_dragging) return selectedBase;
    final center = itemWidth * (_physicalIndex(index) + .5);
    final distance = (center - _fingerX).abs();
    final raw = (1.0 - distance / (itemWidth * 1.55))
        .clamp(0.0, 1.0)
        .toDouble();
    final curved = _ValoraMotion.ease.transform(raw);
    return selectedBase + curved * .075;
  }

  @override
  Widget build(BuildContext context) {
    final items = _dockItems();
    final fullMotion = valoraMotionTier(context) == ValoraMotionTier.full;
    final tracking = _fingerDown || _dragging;
    final indicatorIndex =
        (_dragging ? (_previewIndex ?? widget.index) : widget.index)
            .clamp(0, 3)
            .toInt();
    return TutorialTargetAnchor(
      id: 'shell.dock',
      child: AnimatedSlide(
        duration: _ValoraMotion.spatial(
          context,
          tracking ? _ValoraMotion.press : _ValoraMotion.control,
        ),
        curve: _ValoraMotion.spring,
        offset: Offset(0, fullMotion ? _dockLift() / _dockHeight : 0),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
          child: LayoutBuilder(
            builder: (context, c) {
              final w = c.maxWidth;
              final itemW = w / 4;
              final thumbW = math.max(itemW - 6, 48).toDouble();
              final thumbLeft = (_fingerDown || _dragging)
                  ? (_fingerX - thumbW / 2)
                        .clamp(5.0, math.max(5.0, w - thumbW - 5))
                        .toDouble()
                  : itemW * _physicalIndex(indicatorIndex) + 5;
              return Listener(
                behavior: HitTestBehavior.translucent,
                onPointerDown: (event) => _pointerDown(event, w),
                onPointerMove: (event) => _pointerMove(event, w),
                onPointerUp: (event) =>
                    _pointerFinished(event.pointer, commit: true),
                onPointerCancel: (event) =>
                    _pointerFinished(event.pointer, commit: false),
                child: GestureDetector(
                  behavior: HitTestBehavior.translucent,
                  onHorizontalDragStart: (d) => _startDockSlide(d, w),
                  onHorizontalDragUpdate: (d) => _updateDockSlide(d, w),
                  child: Stack(
                    children: [
                      _ValoraGlidingIndicator(
                        key: const ValueKey('valora.dock.selection'),
                        duration: tracking
                            ? Duration.zero
                            : _ValoraMotion.spatial(
                                context,
                                _ValoraMotion.selection,
                              ),
                        bounds: Rect.fromLTWH(thumbLeft, 3, thumbW, 60),
                        child: Stack(
                          clipBehavior: Clip.none,
                          children: [
                            Positioned(
                              left: -8,
                              right: -8,
                              top: -2,
                              bottom: -2,
                              child: _DockLiquidHalo(
                                active: fullMotion && tracking,
                                useLiquidGlass: widget.useLiquidGlass,
                              ),
                            ),
                            Positioned.fill(
                              child: _DockLiquidThumb(
                                dragging: fullMotion && tracking,
                                useLiquidGlass: widget.useLiquidGlass,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Row(
                        children: List.generate(items.length, (i) {
                          final visualIndex = (_dragging || _fingerDown)
                              ? (_previewIndex ?? widget.index)
                              : widget.index;
                          final active = i == visualIndex;
                          final scale = fullMotion
                              ? _macScaleFor(i, itemW)
                              : 1.0;
                          void selectItem() {
                            widget.onChanged(i);
                          }

                          return Expanded(
                            child: Semantics(
                              button: true,
                              container: true,
                              label: items[i].label,
                              selected: i == widget.index,
                              onTap: selectItem,
                              child: GestureDetector(
                                behavior: HitTestBehavior.opaque,
                                onTap: selectItem,
                                child: AnimatedScale(
                                  duration: _ValoraMotion.spatial(
                                    context,
                                    tracking
                                        ? _ValoraMotion.press
                                        : _ValoraMotion.control,
                                  ),
                                  curve: _ValoraMotion.spring,
                                  scale: scale,
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 8,
                                    ),
                                    child: Column(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        Icon(
                                          items[i].icon,
                                          size: active ? 24 : 22,
                                          color: active
                                              ? (context.isDark
                                                    ? Colors.white.withOpacity(
                                                        .95,
                                                      )
                                                    : kText.withOpacity(.94))
                                              : kMuted.withOpacity(
                                                  context.isDark ? .62 : .56,
                                                ),
                                        ),
                                        const SizedBox(height: 3),
                                        AnimatedContainer(
                                          duration: valoraMotionDuration(
                                            context,
                                            _ValoraMotion.control,
                                          ),
                                          curve: _ValoraMotion.ease,
                                          width: 18,
                                          height: 3,
                                          decoration: BoxDecoration(
                                            color: active
                                                ? (context.isDark
                                                      ? Colors.white
                                                            .withOpacity(.82)
                                                      : kText.withOpacity(.70))
                                                : Colors.transparent,
                                            borderRadius: BorderRadius.circular(
                                              999,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          );
                        }),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _DockLiquidHalo extends StatelessWidget {
  final bool active;
  final bool useLiquidGlass;
  const _DockLiquidHalo({required this.active, required this.useLiquidGlass});

  @override
  Widget build(BuildContext context) {
    if (!useLiquidGlass) return const SizedBox.shrink();
    final dark = context.isDark;
    return IgnorePointer(
      child: AnimatedOpacity(
        duration: valoraMotionDuration(context, _ValoraMotion.control),
        curve: _ValoraMotion.ease,
        opacity: active ? .22 : .06,
        child: CustomPaint(
          painter: _DockHaloPainter(
            dark: dark,
            active: active,
            useLiquidGlass: useLiquidGlass,
          ),
        ),
      ),
    );
  }
}

class _DockHaloPainter extends CustomPainter {
  final bool dark;
  final bool active;
  final bool useLiquidGlass;
  const _DockHaloPainter({
    required this.dark,
    required this.active,
    required this.useLiquidGlass,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final rect = Offset.zero & size;
    final rr = RRect.fromRectAndRadius(
      rect.deflate(2),
      const Radius.circular(999),
    );
    final body = Paint()
      ..shader = RadialGradient(
        center: const Alignment(-.20, -.55),
        radius: 1.12,
        colors: useLiquidGlass
            ? (dark
                  ? [
                      Colors.white.withOpacity(active ? .11 : .055),
                      Colors.white.withOpacity(.018),
                      Colors.transparent,
                    ]
                  : [
                      Colors.white.withOpacity(active ? .32 : .18),
                      const Color(0xFFBDEFFF).withOpacity(active ? .10 : .04),
                      Colors.transparent,
                    ])
            : (dark
                  ? [
                      Colors.white.withOpacity(active ? .20 : .12),
                      Colors.white.withOpacity(.035),
                      Colors.transparent,
                    ]
                  : [
                      Colors.white.withOpacity(active ? .70 : .42),
                      const Color(0xFFBDEFFF).withOpacity(active ? .18 : .10),
                      Colors.transparent,
                    ]),
        stops: const [0, .48, 1],
      ).createShader(rect);
    canvas.drawRRect(rr, body);

    final edge = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = active ? 1.1 : .75
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          Colors.white.withOpacity(dark ? .20 : .46),
          const Color(0xFF7CC6F2).withOpacity(dark ? .05 : .12),
          Colors.white.withOpacity(dark ? .10 : .34),
        ],
      ).createShader(rect);
    canvas.drawRRect(rr, edge);
  }

  @override
  bool shouldRepaint(covariant _DockHaloPainter oldDelegate) =>
      oldDelegate.dark != dark ||
      oldDelegate.active != active ||
      oldDelegate.useLiquidGlass != useLiquidGlass;
}

class _DockLiquidThumb extends StatelessWidget {
  final bool dragging;
  final bool useLiquidGlass;
  const _DockLiquidThumb({
    required this.dragging,
    required this.useLiquidGlass,
  });

  @override
  Widget build(BuildContext context) {
    final dark = context.isDark;
    if (!useLiquidGlass) {
      return IgnorePointer(
        child: ClipRRect(
          borderRadius: BorderRadius.circular(999),
          child: Stack(
            children: [
              DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(999),
                  color: dark
                      ? kDarkBlueSoft.withOpacity(.42)
                      : Colors.white.withOpacity(.26),
                  border: Border.all(
                    color: (dark ? kBrand : Colors.white).withOpacity(
                      dark ? .24 : .56,
                    ),
                    width: 1,
                  ),
                  boxShadow: [
                    if (!dark)
                      BoxShadow(
                        color: Colors.white.withOpacity(.38),
                        blurRadius: dragging ? 20 : 14,
                        spreadRadius: -8,
                        offset: const Offset(-3, -4),
                      ),
                    BoxShadow(
                      color: Colors.black.withOpacity(dark ? .18 : .045),
                      blurRadius: dragging ? 20 : 14,
                      spreadRadius: -8,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
              ),
              Positioned(
                right: 8,
                bottom: 8,
                width: 28,
                height: 18,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(999),
                    gradient: RadialGradient(
                      colors: [
                        kBrand.withOpacity(dark ? .14 : .18),
                        Colors.white.withOpacity(0),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }
    return AnimatedOpacity(
      duration: valoraMotionDuration(context, _ValoraMotion.control),
      curve: _ValoraMotion.ease,
      opacity: dragging ? .42 : .24,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(999),
        child: CustomPaint(
          painter: _DockThumbPainter(
            dark: dark,
            active: dragging,
            useLiquidGlass: useLiquidGlass,
          ),
          child: const SizedBox.expand(),
        ),
      ),
    );
  }
}

class _DockThumbPainter extends CustomPainter {
  final bool dark;
  final bool active;
  final bool useLiquidGlass;
  const _DockThumbPainter({
    required this.dark,
    required this.active,
    required this.useLiquidGlass,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final rect = Offset.zero & size;
    final rr = RRect.fromRectAndRadius(
      rect.deflate(.7),
      const Radius.circular(999),
    );
    final fill = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: useLiquidGlass
            ? (dark
                  ? [
                      Colors.white.withOpacity(.045),
                      Colors.white.withOpacity(.012),
                      Colors.white.withOpacity(.028),
                    ]
                  : [
                      Colors.white.withOpacity(.09),
                      const Color(0xFFEAF9FF).withOpacity(.035),
                      Colors.white.withOpacity(.055),
                    ])
            : (dark
                  ? [
                      Colors.white.withOpacity(.14),
                      Colors.white.withOpacity(.040),
                      Colors.white.withOpacity(.08),
                    ]
                  : [
                      Colors.white.withOpacity(.58),
                      const Color(0xFFEAF9FF).withOpacity(.24),
                      Colors.white.withOpacity(.34),
                    ]),
        stops: const [0, .56, 1],
      ).createShader(rect);
    canvas.drawRRect(rr, fill);

    final caustic = Paint()
      ..shader = RadialGradient(
        center: const Alignment(-.72, -.88),
        radius: .95,
        colors: useLiquidGlass
            ? [
                Colors.white.withOpacity(dark ? .045 : .075),
                Colors.white.withOpacity(dark ? .010 : .025),
                Colors.transparent,
              ]
            : [
                Colors.white.withOpacity(dark ? .28 : .82),
                Colors.white.withOpacity(dark ? .06 : .26),
                Colors.transparent,
              ],
        stops: const [0, .34, 1],
      ).createShader(rect);
    canvas.drawRRect(rr, caustic);

    final rim = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.05
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: useLiquidGlass
            ? (dark
                  ? [
                      Colors.white.withOpacity(.18),
                      Colors.white.withOpacity(.040),
                      Colors.white.withOpacity(.085),
                    ]
                  : [
                      Colors.white.withOpacity(.24),
                      const Color(0xFFC9F0FF).withOpacity(.08),
                      Colors.white.withOpacity(.16),
                    ])
            : (dark
                  ? [
                      Colors.white.withOpacity(.42),
                      Colors.white.withOpacity(.10),
                      Colors.white.withOpacity(.20),
                    ]
                  : [
                      Colors.white.withOpacity(.96),
                      const Color(0xFFC9F0FF).withOpacity(.56),
                      Colors.white.withOpacity(.82),
                    ]),
      ).createShader(rect);
    canvas.drawRRect(rr, rim);

    final specRect = Rect.fromLTWH(
      size.width * .20,
      3,
      size.width * .40,
      useLiquidGlass ? 1.4 : 3.0,
    );
    final shine = Paint()
      ..shader = LinearGradient(
        colors: [
          Colors.transparent,
          Colors.white.withOpacity(
            useLiquidGlass ? (dark ? .035 : .075) : (dark ? .16 : .54),
          ),
          Colors.transparent,
        ],
      ).createShader(specRect);
    canvas.drawRRect(
      RRect.fromRectAndRadius(specRect, const Radius.circular(999)),
      shine,
    );
  }

  @override
  bool shouldRepaint(covariant _DockThumbPainter oldDelegate) =>
      oldDelegate.dark != dark ||
      oldDelegate.active != active ||
      oldDelegate.useLiquidGlass != useLiquidGlass;
}

class GlassAddButton extends StatefulWidget {
  final VoidCallback onTap;
  final ValueChanged<bool>? onPressChanged;
  const GlassAddButton({super.key, required this.onTap, this.onPressChanged});

  @override
  State<GlassAddButton> createState() => _GlassAddButtonState();
}

class _GlassAddButtonState extends State<GlassAddButton> {
  bool down = false;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: tr('common.add'),
      onTap: widget.onTap,
      child: GestureDetector(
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
        onTap: widget.onTap,
        child: _ValoraPressFeedback(
          pressed: down,
          child: SizedBox(
            width: 58,
            height: 58,
            child: Center(
              child: Icon(
                Icons.add_rounded,
                size: 34,
                color: context.isDark
                    ? Colors.white.withOpacity(.94)
                    : kText.withOpacity(.92),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DockItem {
  final IconData icon;
  final String label;
  const _DockItem(this.icon, this.label);
}

List<_DockItem> _dockItems() => [
  _DockItem(Icons.home_rounded, tr('dock.assets')),
  _DockItem(Icons.shopping_bag_rounded, tr('dock.wishes')),
  _DockItem(Icons.pie_chart_rounded, tr('dock.analytics')),
  _DockItem(Icons.settings_rounded, tr('dock.settings')),
];

class PageFrame extends StatelessWidget {
  final List<Widget> children;
  final EdgeInsets? padding;
  const PageFrame({super.key, required this.children, this.padding});

  @override
  Widget build(BuildContext context) {
    return ListView(
      physics: const BouncingScrollPhysics(
        parent: AlwaysScrollableScrollPhysics(),
      ),
      padding:
          padding ??
          EdgeInsets.fromLTRB(16, 16, 16, valoraPageBottomInset(context)),
      children: children
          .map((child) => ValoraAdaptiveContent(child: child))
          .toList(growable: false),
    );
  }
}

class SliverPageFrame extends StatelessWidget {
  final List<WidgetBuilder> sections;
  final EdgeInsets? padding;
  final Key? scrollKey;

  const SliverPageFrame({
    super.key,
    required this.sections,
    this.padding,
    this.scrollKey,
  });

  @override
  Widget build(BuildContext context) {
    final contentPadding =
        padding ??
        EdgeInsets.fromLTRB(16, 16, 16, valoraPageBottomInset(context));
    return CustomScrollView(
      key: scrollKey,
      physics: const BouncingScrollPhysics(
        parent: AlwaysScrollableScrollPhysics(),
      ),
      slivers: [
        SliverPadding(
          padding: contentPadding,
          sliver: SliverList(
            delegate: SliverChildBuilderDelegate(
              (context, index) =>
                  ValoraAdaptiveContent(child: sections[index](context)),
              childCount: sections.length,
              addAutomaticKeepAlives: false,
            ),
          ),
        ),
      ],
    );
  }
}
