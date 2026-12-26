part of '../main.dart';

const Color kBg = Color(0xFFFFFFFF);
const Color kBgDark = Color(0xFF061522);
const Color kCard = Color(0xFFFFFFFF);
const Color kCardDark = Color(0xFF0D2434);
const Color kSoft = Color(0xFFF7F9FC);
const Color kSoftDark = Color(0xFF102D42);
const Color kText = Color(0xFF141518);
const Color kMuted = Color(0xFF8B8C92);
const Color kBrand = Color(0xFF7CC6F2);
const Color kBrandStrong = Color(0xFF48AEE9);
const Color kBrandInk = Color(0xFF071D2B);
const Color kDarkBlue = Color(0xFF0A324A);
const Color kDarkBlueSoft = Color(0xFF0E405D);
const Color kDanger = Color(0xFFFF674D);
const double kRadiusMd = 20;
const double kRadiusLg = 28;
const double kPagePad = 10;

String localizedAppName(Locale locale) {
  final key = _localeKey(locale);
  if (key == 'en') return 'Valora';
  if (key == 'zh_Hant') return '值譜';
  return '值谱';
}

Locale currentPlatformLocale() {
  final locales = WidgetsBinding.instance.platformDispatcher.locales;
  if (locales.isNotEmpty) return locales.first;
  return WidgetsBinding.instance.platformDispatcher.locale;
}

String appDisplayName(BuildContext context) {
  return localizedAppName(Localizations.localeOf(context));
}

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  NativeBridge.configureSystemUi();
  ErrorWidget.builder = (details) => Material(
    color: kBg,
    child: SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const LogoMark(size: 64),
            const SizedBox(height: 14),
            Text(
              tr('error.title'),
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.normal,
              ),
            ),
            const SizedBox(height: 8),
            Text(tr('error.description')),
            const SizedBox(height: 12),
            Expanded(
              child: SingleChildScrollView(
                child: Text(
                  details.exceptionAsString(),
                  style: const TextStyle(fontSize: 12),
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
  runApp(const ValoraApp());
}

class ValoraApp extends StatefulWidget {
  const ValoraApp({super.key});

  @override
  State<ValoraApp> createState() => _ValoraAppState();
}

class _ValoraAppState extends State<ValoraApp> {
  late final AppStore store;
  late Future<void> boot;

  @override
  void initState() {
    super.initState();
    store = AppStore();
    _startBoot();
  }

  void _startBoot() {
    boot = store.load().then<void>((result) async {
      if (result.isFailure) return;
      configureRuntimeSettings(store.settings);
      await NativeBridge.setStickerEngineConfig(
        mode: store.settings.stickerEngineMode.name,
        keepCandidates: store.settings.keepStickerCandidates,
      );
    });
  }

  void _retryBoot() {
    setState(_startBoot);
  }

  bool shouldShowWelcomeFlow(StorageLoadResult loadResult) {
    // Fresh installs have an unset completion flag; saved settings from older
    // versions are migrated as completed, including stores with no assets.
    return !store.settings.welcomeCompleted &&
        !loadResult.isFailure &&
        store.assets.isEmpty &&
        store.wishes.isEmpty;
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<void>(
      future: boot,
      builder: (context, snapshot) {
        final loadResult = snapshot.hasError
            ? const StorageLoadResult.fatalFailure(
                errorCode: 'storage_boot_failed',
              )
            : store.storageLoadResult;
        return AppScope(
          store: store,
          child: StoreSelector<AppSettings>(
            store: store,
            selector: (store) => store.settings,
            equals: identical,
            builder: (context, settings) {
              return MaterialApp(
                debugShowCheckedModeBanner: false,
                themeAnimationDuration: valoraMotionDuration(
                  context,
                  _ValoraMotion.control,
                  reduced: Duration.zero,
                ),
                themeAnimationCurve: _ValoraMotion.ease,
                onGenerateTitle: (context) => appDisplayName(context),
                locale: settings.language.locale,
                localeResolutionCallback: resolveAppLocale,
                theme: buildAppTheme(Brightness.light),
                darkTheme: buildAppTheme(Brightness.dark),
                themeMode: switch (settings.theme) {
                  ThemeSetting.dark => ThemeMode.dark,
                  ThemeSetting.system => ThemeMode.system,
                  ThemeSetting.light => ThemeMode.light,
                },
                localizationsDelegates: const [
                  ValoraLocalizations.delegate,
                  AppLocalizationsDelegate(),
                  GlobalMaterialLocalizations.delegate,
                  GlobalWidgetsLocalizations.delegate,
                  GlobalCupertinoLocalizations.delegate,
                ],
                supportedLocales: const [
                  Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hans'),
                  Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hant'),
                  Locale('en'),
                ],
                builder: (context, child) {
                  final media = MediaQuery.maybeOf(context);
                  if (media == null) return child ?? const SizedBox.shrink();
                  return MediaQuery(
                    data: media.copyWith(
                      disableAnimations:
                          media.disableAnimations ||
                          settings.motionMode == MotionMode.off,
                    ),
                    child: child ?? const SizedBox.shrink(),
                  );
                },
                home: snapshot.connectionState != ConnectionState.done
                    ? const BootPage()
                    : loadResult.isFailure
                    ? StorageRecoveryPage(
                        result: loadResult,
                        onRetry: _retryBoot,
                      )
                    : shouldShowWelcomeFlow(loadResult)
                    ? const OnboardingFlowPage()
                    : const ShellPage(),
              );
            },
          ),
        );
      },
    );
  }
}

ThemeData buildAppTheme(Brightness brightness) {
  final dark = brightness == Brightness.dark;
  final scheme = ColorScheme.fromSeed(seedColor: kBrand, brightness: brightness)
      .copyWith(
        surface: dark ? kCardDark : Colors.white,
        onSurface: dark ? Colors.white.withOpacity(.94) : kText,
        surfaceContainerHighest: dark ? kSoftDark : kSoft,
        primary: dark ? const Color(0xFF8FD4FF) : kBrand,
        onPrimary: dark ? const Color(0xFF062033) : kBrandInk,
        secondary: dark ? const Color(0xFF4DAEE2) : kBrandStrong,
        onSecondary: dark ? Colors.white.withOpacity(.94) : kText,
        outline: dark
            ? const Color(0xFF7CC6F2).withOpacity(.20)
            : Colors.black.withOpacity(.08),
      );
  final theme = ThemeData(
    useMaterial3: true,
    brightness: brightness,
    colorScheme: scheme,
    scaffoldBackgroundColor: dark ? kBgDark : kSoft,
    fontFamily: 'sans-serif',
    fontFamilyFallback: const [
      'SF Pro Text',
      '.SF Pro Text',
      'PingFang SC',
      'Noto Sans CJK SC',
      'HarmonyOS Sans SC',
      'MiSans',
      'Roboto',
      'sans-serif',
    ],
    visualDensity: VisualDensity.standard,
    pageTransitionsTheme: const PageTransitionsTheme(
      builders: {
        TargetPlatform.android: PredictiveBackPageTransitionsBuilder(),
      },
    ),
  );
  return theme.copyWith(
    textTheme: theme.textTheme.copyWith(
      displaySmall: theme.textTheme.displaySmall?.copyWith(
        fontSize: 28,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.65,
        height: 1.15,
      ),
      headlineMedium: theme.textTheme.headlineMedium?.copyWith(
        fontSize: 19,
        fontWeight: FontWeight.normal,
        letterSpacing: -0.2,
        height: 1.12,
      ),
      headlineSmall: theme.textTheme.headlineSmall?.copyWith(
        fontSize: 17,
        fontWeight: FontWeight.normal,
        letterSpacing: -0.12,
        height: 1.16,
      ),
      titleLarge: theme.textTheme.titleLarge?.copyWith(
        fontSize: 17,
        fontWeight: FontWeight.normal,
        letterSpacing: -0.12,
        height: 1.18,
      ),
      titleMedium: theme.textTheme.titleMedium?.copyWith(
        fontSize: 15,
        fontWeight: FontWeight.normal,
        letterSpacing: -0.06,
        height: 1.2,
      ),
      titleSmall: theme.textTheme.titleSmall?.copyWith(
        fontSize: 13.5,
        fontWeight: FontWeight.normal,
        letterSpacing: 0,
        height: 1.18,
      ),
      bodyLarge: theme.textTheme.bodyLarge?.copyWith(
        fontSize: 14.2,
        fontWeight: FontWeight.normal,
        height: 1.36,
      ),
      bodyMedium: theme.textTheme.bodyMedium?.copyWith(
        fontSize: 13.2,
        fontWeight: FontWeight.normal,
        height: 1.34,
      ),
      bodySmall: theme.textTheme.bodySmall?.copyWith(
        fontSize: 11.8,
        fontWeight: FontWeight.normal,
        height: 1.28,
      ),
      labelLarge: theme.textTheme.labelLarge?.copyWith(
        fontSize: 13,
        fontWeight: FontWeight.normal,
        letterSpacing: .02,
      ),
      labelMedium: theme.textTheme.labelMedium?.copyWith(
        fontSize: 11.8,
        fontWeight: FontWeight.normal,
        letterSpacing: .02,
      ),
    ),
    appBarTheme: AppBarTheme(
      elevation: 0,
      centerTitle: false,
      scrolledUnderElevation: 0,
      backgroundColor: Colors.transparent,
      foregroundColor: dark ? Colors.white : kText,
      systemOverlayStyle: SystemUiOverlayStyle(
        statusBarIconBrightness: dark ? Brightness.light : Brightness.dark,
        statusBarBrightness: dark ? Brightness.dark : Brightness.light,
      ),
      titleTextStyle: TextStyle(
        color: dark ? Colors.white.withOpacity(.94) : kText,
        fontSize: 18,
        fontWeight: FontWeight.normal,
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: dark ? kSoftDark.withOpacity(.88) : Colors.white,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(18),
        borderSide: BorderSide.none,
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(18),
        borderSide: BorderSide.none,
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(18),
        borderSide: const BorderSide(color: kBrandStrong, width: 1.2),
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        elevation: 0,
        backgroundColor: kBrand,
        foregroundColor: kBrandInk,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
        textStyle: const TextStyle(fontWeight: FontWeight.normal),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: dark ? Colors.white : kText,
        side: BorderSide(
          color: (dark ? Colors.white : kText).withOpacity(0.08),
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
      ),
    ),
    chipTheme: theme.chipTheme.copyWith(
      showCheckmark: false,
      selectedColor: kBrand,
      backgroundColor: dark ? kSoftDark.withOpacity(.84) : kSoft,
      labelStyle: TextStyle(
        color: dark ? Colors.white : kText,
        fontWeight: FontWeight.normal,
      ),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
      side: BorderSide.none,
    ),
    dropdownMenuTheme: DropdownMenuThemeData(
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: dark ? kSoftDark.withOpacity(.88) : Colors.white,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(22),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(22),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(22),
          borderSide: const BorderSide(color: kBrandStrong, width: 1.1),
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 12,
        ),
      ),
      menuStyle: MenuStyle(
        elevation: const MaterialStatePropertyAll(0),
        backgroundColor: MaterialStatePropertyAll(
          dark ? kCardDark.withOpacity(.98) : Colors.white,
        ),
        shape: MaterialStatePropertyAll(
          RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        ),
        padding: const MaterialStatePropertyAll(
          EdgeInsets.symmetric(vertical: 8),
        ),
      ),
    ),
    menuTheme: MenuThemeData(
      style: MenuStyle(
        elevation: const MaterialStatePropertyAll(0),
        backgroundColor: MaterialStatePropertyAll(
          dark ? kCardDark.withOpacity(.98) : Colors.white,
        ),
        shape: MaterialStatePropertyAll(
          RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        ),
        side: MaterialStatePropertyAll(
          BorderSide(
            color: (dark ? Colors.white : Colors.black).withOpacity(.06),
          ),
        ),
        padding: const MaterialStatePropertyAll(
          EdgeInsets.symmetric(vertical: 8),
        ),
      ),
    ),
    popupMenuTheme: PopupMenuThemeData(
      elevation: 0,
      color: dark ? kCardDark.withOpacity(.98) : Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: BorderSide(
          color: (dark ? Colors.white : Colors.black).withOpacity(.06),
        ),
      ),
      textStyle: TextStyle(
        color: dark ? Colors.white : kText,
        fontSize: 14,
        fontWeight: FontWeight.normal,
      ),
    ),
    dialogTheme: DialogThemeData(
      elevation: 0,
      backgroundColor: dark ? kCardDark.withOpacity(.98) : Colors.white,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
      titleTextStyle: TextStyle(
        color: dark ? Colors.white : kText,
        fontSize: 18,
        fontWeight: FontWeight.normal,
      ),
    ),
    datePickerTheme: DatePickerThemeData(
      backgroundColor: dark ? kCardDark : Colors.white,
      surfaceTintColor: Colors.transparent,
      headerBackgroundColor: dark ? kDarkBlueSoft : const Color(0xFFDFF3FF),
      headerForegroundColor: dark ? Colors.white : kBrandInk,
      dayForegroundColor: MaterialStateProperty.resolveWith(
        (states) => states.contains(MaterialState.selected)
            ? kBrandInk
            : (dark ? Colors.white.withOpacity(.92) : kBrandInk),
      ),
      dayBackgroundColor: MaterialStateProperty.resolveWith(
        (states) => states.contains(MaterialState.selected)
            ? kBrand
            : states.contains(MaterialState.disabled)
            ? Colors.transparent
            : null,
      ),
      todayForegroundColor: MaterialStatePropertyAll(
        dark ? Colors.white : kBrandInk,
      ),
      todayBackgroundColor: MaterialStatePropertyAll(
        kBrand.withOpacity(dark ? .18 : .22),
      ),
      todayBorder: const BorderSide(color: kBrandStrong, width: 1),
      yearForegroundColor: MaterialStateProperty.resolveWith(
        (states) => states.contains(MaterialState.selected)
            ? kBrandInk
            : (dark ? Colors.white.withOpacity(.92) : kBrandInk),
      ),
      yearBackgroundColor: MaterialStateProperty.resolveWith(
        (states) => states.contains(MaterialState.selected) ? kBrand : null,
      ),
      dayShape: MaterialStatePropertyAll(
        RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      yearShape: MaterialStatePropertyAll(
        RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: Colors.transparent,
      modalBackgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(34)),
      ),
      clipBehavior: Clip.antiAlias,
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      backgroundColor: dark
          ? kCardDark.withOpacity(.96)
          : const Color(0xFF111214),
      contentTextStyle: TextStyle(
        color: Colors.white.withOpacity(.94),
        fontWeight: FontWeight.normal,
      ),
    ),
    switchTheme: SwitchThemeData(
      trackOutlineColor: const MaterialStatePropertyAll(Colors.transparent),
      thumbColor: MaterialStateProperty.resolveWith(
        (states) => states.contains(MaterialState.selected)
            ? (dark ? Colors.white : kBrandInk)
            : Colors.white,
      ),
      trackColor: MaterialStateProperty.resolveWith(
        (states) => states.contains(MaterialState.selected)
            ? kBrand
            : (dark ? Colors.white12 : const Color(0xFFE6E7EA)),
      ),
    ),
  );
}

class AppScope extends InheritedNotifier<AppStore> {
  const AppScope({super.key, required AppStore store, required Widget child})
    : super(notifier: store, child: child);

  static AppStore of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<AppScope>();
    assert(scope != null, 'AppScope not found');
    return scope!.notifier!;
  }

  static AppStore read(BuildContext context) {
    final scope = context.getInheritedWidgetOfExactType<AppScope>();
    assert(scope != null, 'AppScope not found');
    return scope!.notifier!;
  }
}

extension StoreContext on BuildContext {
  AppStore get store => AppScope.of(this);
  AppStore get readStore => AppScope.read(this);
  bool get isDark => Theme.of(this).brightness == Brightness.dark;
}

class StoreSelector<T> extends StatefulWidget {
  final AppStore store;
  final T Function(AppStore store) selector;
  final Widget Function(BuildContext context, T value) builder;
  final bool Function(T previous, T next) equals;

  StoreSelector({
    super.key,
    required this.store,
    required this.selector,
    required this.builder,
    bool Function(T previous, T next)? equals,
  }) : equals = equals ?? _defaultStoreSelectorEquals;

  @override
  State<StoreSelector<T>> createState() => _StoreSelectorState<T>();
}

bool _defaultStoreSelectorEquals<T>(T previous, T next) => previous == next;

class _StoreSelectorState<T> extends State<StoreSelector<T>> {
  late T _value;

  @override
  void initState() {
    super.initState();
    _value = widget.selector(widget.store);
    widget.store.addListener(_handleStoreChanged);
  }

  @override
  void didUpdateWidget(covariant StoreSelector<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.store != widget.store) {
      oldWidget.store.removeListener(_handleStoreChanged);
      widget.store.addListener(_handleStoreChanged);
    }
    final next = widget.selector(widget.store);
    if (!widget.equals(_value, next)) _value = next;
  }

  void _handleStoreChanged() {
    if (!mounted) return;
    final next = widget.selector(widget.store);
    if (widget.equals(_value, next)) return;
    setState(() => _value = next);
  }

  @override
  void dispose() {
    widget.store.removeListener(_handleStoreChanged);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _value);
}

class BootPage extends StatelessWidget {
  const BootPage({super.key});

  @override
  Widget build(BuildContext context) {
    return GradientScaffold(
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const LogoMark(size: 72),
            const SizedBox(height: 16),
            Text(tr('boot.loading')),
          ],
        ),
      ),
    );
  }
}

class StorageRecoveryPage extends StatefulWidget {
  final StorageLoadResult result;
  final VoidCallback onRetry;

  const StorageRecoveryPage({
    super.key,
    required this.result,
    required this.onRetry,
  });

  @override
  State<StorageRecoveryPage> createState() => _StorageRecoveryPageState();
}

class _StorageRecoveryPageState extends State<StorageRecoveryPage> {
  bool _busy = false;
  String? _errorKey;

  Future<void> _restoreSnapshot() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _errorKey = null;
    });
    final confirmed = await showDialog<bool>(
      context: context,
      animationStyle: _valoraDialogAnimationStyle(context),
      builder: (dialogContext) => AlertDialog(
        title: Text(tr('store.recovery.confirmTitle')),
        content: Text(tr('store.recovery.confirmMessage')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(tr('common.cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(tr('common.confirm')),
          ),
        ],
      ),
    );
    if (!mounted) return;
    if (confirmed != true) {
      setState(() => _busy = false);
      return;
    }
    final outcome = await context.readStore.restoreValidatedSnapshot();
    if (!mounted) return;
    if (outcome == StorageRecoveryOutcome.success) {
      widget.onRetry();
      return;
    }
    setState(() {
      _busy = false;
      _errorKey = switch (outcome) {
        StorageRecoveryOutcome.invalidSnapshot =>
          'store.recovery.invalidSnapshot',
        StorageRecoveryOutcome.dataChanged => 'store.recovery.dataChanged',
        StorageRecoveryOutcome.unavailable => 'store.recovery.unavailable',
        _ => 'store.recovery.restoreFailed',
      };
    });
  }

  @override
  Widget build(BuildContext context) {
    final result = widget.result;
    final fatal = result.status == StorageLoadStatus.fatalFailure;
    return GradientScaffold(
      child: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const LogoMark(size: 72),
                  const SizedBox(height: 22),
                  Text(
                    tr(
                      fatal
                          ? 'store.recovery.fatalTitle'
                          : 'store.recovery.title',
                    ),
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    tr('store.recovery.description'),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 18),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Theme.of(context)
                          .colorScheme
                          .surfaceContainerHighest
                          .withOpacity(.72),
                      borderRadius: BorderRadius.circular(kRadiusMd),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(tr('store.recovery.readOnly')),
                        const SizedBox(height: 10),
                        Text(
                          '${tr('store.recovery.code')}: ${result.errorCode ?? 'storage_unknown'}',
                          style: const TextStyle(fontSize: 12),
                        ),
                        if (result.errorMessage?.trim().isNotEmpty ??
                            false) ...[
                          const SizedBox(height: 8),
                          Text(
                            result.errorMessage!,
                            style: const TextStyle(fontSize: 12),
                          ),
                        ],
                        if (result.hasValidatedSnapshot) ...[
                          const SizedBox(height: 10),
                          Text(tr('store.recovery.snapshot')),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 22),
                  FilledButton.icon(
                    onPressed: _busy ? null : widget.onRetry,
                    icon: const Icon(Icons.refresh),
                    label: Text(tr('store.recovery.retry')),
                  ),
                  if (!fatal &&
                      result.hasValidatedSnapshot &&
                      result.payload != null) ...[
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                      onPressed: _busy ? null : _restoreSnapshot,
                      icon: const Icon(Icons.restore),
                      label: Text(tr('store.recovery.restore')),
                    ),
                  ],
                  if (_errorKey != null) ...[
                    const SizedBox(height: 12),
                    Text(
                      tr(_errorKey!),
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class GradientScaffold extends StatelessWidget {
  final Widget child;
  const GradientScaffold({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    final dark = context.isDark;
    final scaffold = Scaffold(
      body: DecoratedBox(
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
                : const [kSoft, kSoft, kSoft],
            stops: dark ? const [0, .42, .76, 1] : null,
          ),
        ),
        child: _ValoraMotion.stageContent(context, child),
      ),
    );
    // Only the foreground route should resize for the keyboard. Keep the
    // covered route's grid, charts and glass at their resting dimensions.
    return Builder(
      builder: (context) {
        final media = MediaQuery.of(context);
        final covered = ModalRoute.isCurrentOf(context) == false;
        return MediaQuery(
          data: covered && media.viewInsets.bottom > 0
              ? media.copyWith(
                  viewInsets: media.viewInsets.copyWith(bottom: 0),
                  padding: media.padding.copyWith(
                    bottom: media.viewPadding.bottom,
                  ),
                )
              : media,
          child: scaffold,
        );
      },
    );
  }
}

String newId(String prefix) =>
    '${prefix}_${DateTime.now().microsecondsSinceEpoch}_${math.Random().nextInt(99999)}';

bool _valoraHapticsEnabled = true;
bool _valoraNativeHapticsEnabled = true;
bool _valoraCompactSnackbars = true;

void configureRuntimeSettings(AppSettings settings) {
  _valoraHapticsEnabled = settings.hapticsEnabled;
  _valoraNativeHapticsEnabled = settings.nativeHapticsEnabled;
  _valoraCompactSnackbars = settings.compactSnackbars;
}

bool get valoraCompactSnackbars => _valoraCompactSnackbars;

Future<void> _emitNativeHaptic(String style) async {
  if (!_valoraNativeHapticsEnabled) return;
  await NativeBridge.haptic(style);
}

void tapHaptic() {
  if (!_valoraHapticsEnabled) return;
  _emitNativeHaptic('selection');
  HapticFeedback.selectionClick();
}

void selectionHaptic() {
  if (!_valoraHapticsEnabled) return;
  _emitNativeHaptic('selection');
  HapticFeedback.selectionClick();
}

void lightHaptic() {
  if (!_valoraHapticsEnabled) return;
  _emitNativeHaptic('light');
  HapticFeedback.lightImpact();
}

void mediumHaptic() {
  if (!_valoraHapticsEnabled) return;
  _emitNativeHaptic('medium');
  HapticFeedback.mediumImpact();
}

void successHaptic() {
  if (!_valoraHapticsEnabled) return;
  _emitNativeHaptic('success');
  HapticFeedback.mediumImpact();
}

void warningHaptic() {
  if (!_valoraHapticsEnabled) return;
  _emitNativeHaptic('warning');
  HapticFeedback.heavyImpact();
}

Route<T> softRoute<T>(
  Widget page, {
  ValoraRouteStyle style = ValoraRouteStyle.auto,
}) {
  final resolved = style == ValoraRouteStyle.auto
      ? valoraRouteStyleFor(page)
      : style;

  return _valoraFocusedRoute<T>(
    page,
    'valora:${resolved.name}:${page.runtimeType}',
    style: resolved,
    allowSnapshotting: true,
  );
}

bool _chartValuesRepresentable(Iterable<double> values) {
  var minValue = double.infinity;
  var maxValue = double.negativeInfinity;
  var hasValues = false;
  for (final value in values) {
    if (!value.isFinite) return false;
    minValue = math.min(minValue, value);
    maxValue = math.max(maxValue, value);
    hasValues = true;
  }
  return !hasValues || (math.max(maxValue, 1.0) - minValue).isFinite;
}

Path smoothPathFromValues(
  List<double> values,
  Size size, {
  double topPadding = 0,
  double bottomPadding = 0,
}) {
  final path = Path();
  if (values.isEmpty ||
      !_chartValuesRepresentable(values) ||
      size.width <= 0 ||
      size.height <= 0)
    return path;
  final maxV = math.max(values.reduce(math.max), 1.0);
  final minV = values.reduce(math.min);
  final range = math.max(maxV - minV, 1.0);
  final chartHeight = math.max(1.0, size.height - topPadding - bottomPadding);
  Offset pointAt(int i) {
    final x = size.width * i / math.max(values.length - 1, 1);
    final y =
        topPadding + chartHeight - ((values[i] - minV) / range) * chartHeight;
    return Offset(x, y);
  }

  path.moveTo(pointAt(0).dx, pointAt(0).dy);
  if (values.length == 1) return path;
  for (var i = 0; i < values.length - 1; i++) {
    final p0 = pointAt(i);
    final p1 = pointAt(i + 1);
    final midX = (p0.dx + p1.dx) / 2;
    path.cubicTo(midX, p0.dy, midX, p1.dy, p1.dx, p1.dy);
  }
  return path;
}

DateTime dateOnly(DateTime value) =>
    DateTime(value.year, value.month, value.day);

final RegExp _isoDatePrefix = RegExp(r'^(\d{4})-?(\d{2})-?(\d{2})(?=$|[Tt\s])');
final RegExp _isoTimePrefix = RegExp(
  r'^\d{4}-?\d{2}-?\d{2}[Tt\s](\d{2})(?::?(\d{2}))?(?::?(\d{2}))?',
);
final RegExp _isoTimezoneOffset = RegExp(r'[+-](\d{2})(?::?(\d{2}))?$');

bool _hasInvalidIsoComponents(String value) {
  final date = _isoDatePrefix.firstMatch(value);
  if (date == null) return false;
  final year = int.parse(date.group(1)!);
  final month = int.parse(date.group(2)!);
  final day = int.parse(date.group(3)!);
  final normalized = DateTime.utc(year, month, day);
  if (normalized.year != year ||
      normalized.month != month ||
      normalized.day != day)
    return true;

  final time = _isoTimePrefix.firstMatch(value);
  if (time == null) return false;
  final hour = int.parse(time.group(1)!);
  final minute = int.tryParse(time.group(2) ?? '') ?? 0;
  final second = int.tryParse(time.group(3) ?? '') ?? 0;
  if (hour > 23 || minute > 59 || second > 59) return true;
  final offset = _isoTimezoneOffset.firstMatch(value);
  if (offset == null) return false;
  return int.parse(offset.group(1)!) > 23 ||
      (int.tryParse(offset.group(2) ?? '') ?? 0) > 59;
}

DateTime? parseFlexibleDate(String raw) {
  var value = raw.trim();
  if (value.isEmpty) return null;
  if (_hasInvalidIsoComponents(value)) return null;
  final now = DateTime.now();
  final lower = value.toLowerCase().replaceAll(' ', '');
  if (['今天', '今日', 'today', 'td'].contains(lower)) return dateOnly(now);
  if (['昨天', '昨日', 'yesterday', 'yd'].contains(lower))
    return DateTime(now.year, now.month, now.day - 1);
  if (['前天'].contains(lower)) return DateTime(now.year, now.month, now.day - 2);
  if (['明天', 'tomorrow', 'tm'].contains(lower))
    return DateTime(now.year, now.month, now.day + 1);
  final daysAgo = RegExp(r'^(\d{1,3})天前$').firstMatch(lower);
  if (daysAgo != null)
    return DateTime(
      now.year,
      now.month,
      now.day - int.parse(daysAgo.group(1)!),
    );
  final daysLater = RegExp(r'^(\d{1,3})天后$').firstMatch(lower);
  if (daysLater != null)
    return DateTime(
      now.year,
      now.month,
      now.day + int.parse(daysLater.group(1)!),
    );

  value = value
      .replaceAll('年', '-')
      .replaceAll('月', '-')
      .replaceAll('日', '')
      .replaceAll('号', '')
      .replaceAll('/', '-')
      .replaceAll('.', '-')
      .replaceAll('_', '-')
      .replaceAll(' ', '');
  while (value.contains('--')) {
    value = value.replaceAll('--', '-');
  }
  value = value.replaceAll(RegExp(r'^-|-$'), '');
  if (_hasInvalidIsoComponents(value)) return null;

  final direct = DateTime.tryParse(value);
  if (direct != null) return dateOnly(direct);

  DateTime? safeDate(int year, int month, int day) {
    if (year < 1900 ||
        year > 2100 ||
        month < 1 ||
        month > 12 ||
        day < 1 ||
        day > 31)
      return null;
    final d = DateTime(year, month, day);
    if (d.year == year && d.month == month && d.day == day) return dateOnly(d);
    return null;
  }

  final parts = value.split('-').where((e) => e.isNotEmpty).toList();
  if (parts.length == 3) {
    final y = int.tryParse(parts[0]);
    final m = int.tryParse(parts[1]);
    final d = int.tryParse(parts[2]);
    if (y != null && m != null && d != null)
      return safeDate(y < 100 ? 2000 + y : y, m, d);
  }
  if (parts.length == 2) {
    final m = int.tryParse(parts[0]);
    final d = int.tryParse(parts[1]);
    if (m != null && d != null) return safeDate(now.year, m, d);
  }

  final digits = value.replaceAll(RegExp(r'[^0-9]'), '');
  if (digits.length == 8) {
    final y = int.tryParse(digits.substring(0, 4));
    final m = int.tryParse(digits.substring(4, 6));
    final d = int.tryParse(digits.substring(6, 8));
    if (y != null && m != null && d != null) return safeDate(y, m, d);
  }
  if (digits.length == 6) {
    final y = int.tryParse(digits.substring(0, 2));
    final m = int.tryParse(digits.substring(2, 4));
    final d = int.tryParse(digits.substring(4, 6));
    if (y != null && m != null && d != null) return safeDate(2000 + y, m, d);
  }
  if (digits.length == 4) {
    final m = int.tryParse(digits.substring(0, 2));
    final d = int.tryParse(digits.substring(2, 4));
    if (m != null && d != null) return safeDate(now.year, m, d);
  }
  if (digits.length == 3) {
    final m = int.tryParse(digits.substring(0, 1));
    final d = int.tryParse(digits.substring(1, 3));
    if (m != null && d != null) return safeDate(now.year, m, d);
  }
  return null;
}

String dateText(DateTime value) =>
    '${value.year.toString().padLeft(4, '0')}-${value.month.toString().padLeft(2, '0')}-${value.day.toString().padLeft(2, '0')}';
String dateStorageText(DateTime value) => dateText(dateOnly(value));
String dateTimeStorageText(DateTime value) => value.toUtc().toIso8601String();

String persistedDateTimeTextOrNow(dynamic raw) =>
    dateTimeStorageText(parseOptionalPersistedDateTime(raw) ?? DateTime.now());

const List<String> _englishMonthNames = [
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];

const List<String> _englishMonthShortNames = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];

bool get _dateLocaleIsEnglish => _localeKey(_activeLocale) == 'en';

String datePickerYearWheelLabel(int year) =>
    _dateLocaleIsEnglish ? '$year' : '$year年';

String datePickerMonthWheelLabel(int month) => _dateLocaleIsEnglish
    ? _englishMonthNames[(month - 1).clamp(0, 11).toInt()]
    : '${month.toString().padLeft(2, '0')}月';

String datePickerMonthTitle(DateTime month) => _dateLocaleIsEnglish
    ? '${_englishMonthNames[(month.month - 1).clamp(0, 11).toInt()]} ${month.year}'
    : '${month.year}年 ${month.month.toString().padLeft(2, '0')}月';

String datePickerSelectedTitle(DateTime date) => _dateLocaleIsEnglish
    ? '${_englishMonthShortNames[(date.month - 1).clamp(0, 11).toInt()]} ${date.day}'
    : '${date.month.toString().padLeft(2, '0')}月${date.day.toString().padLeft(2, '0')}日';

int dateEpochDay(DateTime value) =>
    DateTime.utc(value.year, value.month, value.day).millisecondsSinceEpoch ~/
    Duration.millisecondsPerDay;
// The persisted date-only format accepts four-digit years up to 9999-12-31.
const int _maxPersistedEpochDay = 2932896;
const int _minPersistedEpochDay = -719528;

DateTime? _calendarDateOffset(DateTime date, int days) {
  final origin = dateEpochDay(date);
  if (days < _minPersistedEpochDay - origin ||
      days > _maxPersistedEpochDay - origin)
    return null;
  final target = DateTime.fromMillisecondsSinceEpoch(
    (origin + days) * Duration.millisecondsPerDay,
    isUtc: true,
  );
  return DateTime(target.year, target.month, target.day);
}

DateTime? dateFromEpochDay(dynamic raw) {
  final text = raw?.toString().trim() ?? '';
  if (text.isEmpty || text == 'null') return null;
  final day = int.tryParse(text);
  if (day == null || day <= 1 || day > _maxPersistedEpochDay) return null;
  final utc = DateTime.fromMillisecondsSinceEpoch(
    day * Duration.millisecondsPerDay,
    isUtc: true,
  );
  if (_looksLikeEpochDefault(utc)) return null;
  return DateTime(utc.year, utc.month, utc.day);
}

DateTime? parseUserDateOrNull(String raw) {
  final text = raw.trim();
  if (text.isEmpty) return null;
  final parsed = parseFlexibleDate(text);
  return parsed == null ? null : dateOnly(parsed);
}

bool _looksLikeEpochDefault(DateTime value) => value.year <= 1971;

DateTime? _persistedDateFromNumericTimestamp(int numeric) {
  if (numeric <= 0) return null;
  final millis = numeric > 100000000000 ? numeric : numeric * 1000;
  if (millis > 8640000000000000) return null;
  final date = DateTime.fromMillisecondsSinceEpoch(millis);
  return _looksLikeEpochDefault(date) ? null : date;
}

DateTime? parseOptionalPersistedDate(dynamic raw) {
  if (raw == null) return null;
  final text = raw.toString().trim();
  if (text.isEmpty || text == 'null') return null;

  if (RegExp(r'^\d{6}$|^\d{8}$').hasMatch(text)) {
    final compact = parseFlexibleDate(text);
    return compact != null && !_looksLikeEpochDefault(compact) ? compact : null;
  }

  // Some old bridge / JSON paths may accidentally persist milliseconds or seconds.
  // Treat 0 / 1 / epoch-like values as missing instead of converting them to 1970-01-01.
  final numeric = int.tryParse(text);
  if (numeric != null) {
    return _persistedDateFromNumericTimestamp(numeric);
  }

  final parsed = parseFlexibleDate(text);
  if (parsed == null || _looksLikeEpochDefault(parsed)) return null;
  return parsed;
}

DateTime? parseOptionalPersistedDateTime(dynamic raw) {
  if (raw == null) return null;
  final text = raw.toString().trim();
  if (text.isEmpty || text == 'null') return null;
  if (_hasInvalidIsoComponents(text)) return null;

  final numeric = int.tryParse(text);
  if (numeric != null) {
    return _persistedDateFromNumericTimestamp(numeric);
  }

  final direct =
      DateTime.tryParse(text) ?? DateTime.tryParse(text.replaceFirst(' ', 'T'));
  if (direct != null && !_looksLikeEpochDefault(direct)) return direct;

  final dateOnlyValue = parseFlexibleDate(text);
  if (dateOnlyValue == null || _looksLikeEpochDefault(dateOnlyValue))
    return null;
  return dateOnly(dateOnlyValue);
}

DateTime parsePersistedDateTime(dynamic raw, {DateTime? fallback}) {
  final parsed = parseOptionalPersistedDateTime(raw);
  if (parsed != null) return parsed;
  if (fallback != null && !_looksLikeEpochDefault(fallback)) return fallback;
  return DateTime.now();
}

DateTime parsePersistedRequiredDate(dynamic raw, {DateTime? fallback}) {
  final parsed = parseOptionalPersistedDate(raw);
  if (parsed != null) return dateOnly(parsed);
  if (fallback != null && !_looksLikeEpochDefault(fallback))
    return dateOnly(fallback);
  // Only used for genuinely missing legacy records. Normal save paths always
  // persist yyyy-MM-dd, so this fallback should not run after v28.
  return dateOnly(DateTime.now());
}

int diffDaysInclusive(DateTime start, DateTime end) {
  return math.max(1, dateEpochDay(end) - dateEpochDay(start) + 1);
}

String _normalizedNumericText(dynamic value) {
  final text = value?.toString().trim() ?? '';
  return text.replaceAll('，', ',').replaceAll(RegExp(r'[,¥￥元\s]'), '');
}

double? _parseFlexibleDouble(dynamic value) {
  if (value is num) return value.toDouble();
  final normalized = _normalizedNumericText(value);
  return double.tryParse(normalized) ??
      double.tryParse(normalized.replaceAll(RegExp(r'[^0-9+\-.]'), ''));
}

double asDouble(dynamic value, {double fallback = 0}) =>
    _parseFlexibleDouble(value) ?? fallback;

String _decimalInputText(double? value) {
  if (value == null) return '';
  final text = value.toString();
  final exponentAt = text.indexOf('e');
  if (exponentAt < 0) {
    return text.endsWith('.0') ? text.substring(0, text.length - 2) : text;
  }
  // The amount fields accept decimal notation.
  final sign = value.isNegative ? '-' : '';
  final mantissa = text.substring(sign.length, exponentAt);
  final dot = mantissa.indexOf('.');
  final digits = mantissa.replaceFirst('.', '');
  final point =
      (dot < 0 ? mantissa.length : dot) +
      int.parse(text.substring(exponentAt + 1));
  if (point <= 0) return '${sign}0.${'0' * -point}$digits';
  if (point >= digits.length) {
    return '$sign$digits${'0' * (point - digits.length)}';
  }
  return '$sign${digits.substring(0, point)}.${digits.substring(point)}';
}

double? parseUserDouble(dynamic value) {
  if (value is num) return value.toDouble();
  final text = value?.toString().trim() ?? '';
  if (text.isEmpty) return null;
  final normalized = text
      .replaceAll('，', ',')
      .replaceAll(RegExp(r'[,¥￥元\s]'), '');
  if (!RegExp(r'^[+-]?(?:\d+(?:\.\d*)?|\.\d+)$').hasMatch(normalized)) {
    return null;
  }
  return double.tryParse(normalized);
}

int? _parseFlexibleInt(dynamic value) {
  if (value is int) return value;
  if (value is! num) {
    final normalized = _normalizedNumericText(value);
    if (RegExp(r'^[+-]?\d+$').hasMatch(normalized)) {
      return int.tryParse(normalized);
    }
  }
  final parsed = _parseFlexibleDouble(value);
  const int64Limit = 9223372036854775808.0;
  if (parsed == null ||
      !parsed.isFinite ||
      parsed < -int64Limit ||
      parsed >= int64Limit)
    return null;
  return parsed.round();
}

int asInt(dynamic value, {int fallback = 0}) =>
    _parseFlexibleInt(value) ?? fallback;

List<String> splitTags(String raw) => raw
    .split(RegExp(r'[,，、\s]+'))
    .map((e) => e.trim())
    .where((e) => e.isNotEmpty)
    .toList();

Color parseColor(String raw, {Color fallback = kBrand}) {
  var value = raw.trim().replaceAll('#', '');
  if (value.length == 6) value = 'FF$value';
  final parsed = int.tryParse(value, radix: 16);
  if (parsed == null) return fallback;
  return Color(parsed);
}

// 每张资产卡片和滚动数字动画都会高频调用 money()，正则对象提前编译一次。
final RegExp _moneyThousandsPattern = RegExp(r'\B(?=(\d{3})+(?!\d))');

String money(double value, AppSettings settings) {
  if (!value.isFinite) return tr('common.valueOutOfRange');
  final fixed = value.toStringAsFixed(settings.decimalPlaces);
  if (fixed.contains('e') || fixed.contains('E')) {
    return '${settings.currencyUnit}$fixed';
  }
  final parts = fixed.split('.');
  var integer = parts.first;
  if (settings.useThousandsSeparator) {
    integer = integer.replaceAllMapped(_moneyThousandsPattern, (m) => ',');
  }
  if (settings.decimalPlaces == 0) return '${settings.currencyUnit}$integer';
  return '${settings.currencyUnit}$integer.${parts.length > 1 ? parts.last : ''.padRight(settings.decimalPlaces, '0')}';
}

String durationCalendarText(int days) {
  final safeDays = math.max(days, 0);
  if (safeDays < 30) return '$safeDays ${tr('time.day')}';
  final years = safeDays ~/ 365;
  final months = (safeDays % 365) ~/ 30;
  final restDays = (safeDays % 365) % 30;
  if (years > 0) {
    if (months > 0)
      return '$years ${tr('time.year')} $months ${tr('time.month')}';
    if (restDays > 0 && years == 0)
      return '$years ${tr('time.year')} $restDays ${tr('time.day')}';
    return '$years ${tr('time.year')}';
  }
  if (months > 0 && restDays > 0 && safeDays < 90)
    return '$months ${tr('time.month')} $restDays ${tr('time.day')}';
  return '$months ${tr('time.month')}';
}

String durationText(int days, DurationMode mode) {
  final safeDays = math.max(days, 0);
  if (mode == DurationMode.weeks)
    return '${(safeDays / 7).toStringAsFixed(safeDays >= 70 ? 0 : 1)} ${tr('time.week')}';
  if (mode == DurationMode.months)
    return '${(safeDays / 30).toStringAsFixed(safeDays >= 300 ? 0 : 1)} ${tr('time.month')}';
  if (mode == DurationMode.years) return durationCalendarText(safeDays);
  return '$safeDays ${tr('time.day')}';
}

String durationWithCalendarText(int days, DurationMode mode) {
  final base = durationText(days, mode);
  final calendar = durationCalendarText(days);
  if (base == calendar || days < 30) return base;
  return '$base · $calendar';
}

enum AssetStatus { serving, retired, sold, gifted }

enum AssetValueMode { priced, priceless }

enum TargetMode { none, daily, date, custom }

enum ThemeSetting { light, dark, system }

enum DurationMode { days, weeks, months, years }

enum HomeViewMode { grid, list, sticker }

enum StickerEngineMode { compact, balanced, quality, hqExperimental }

enum GlassEffectMode { classic, liquid }

enum MotionMode { full, reduced, off }

enum SortMode { dailyCost, price, days, recent }

extension AssetStatusX on AssetStatus {
  bool get noLongerOwned =>
      this == AssetStatus.sold || this == AssetStatus.gifted;
  bool get usesEndDate =>
      this == AssetStatus.retired || this == AssetStatus.gifted;
  String get label {
    switch (this) {
      case AssetStatus.serving:
        return '服役中';
      case AssetStatus.retired:
        return '退役';
      case AssetStatus.sold:
        return '卖出';
      case AssetStatus.gifted:
        return '送人';
    }
  }

  String get localizedLabel => tr('AssetStatus.$name');

  String get value => name;
  static AssetStatus fromValue(String? value) {
    return AssetStatus.values.firstWhere(
      (e) => e.name == value || e.label == value,
      orElse: () => AssetStatus.serving,
    );
  }
}

extension AssetValueModeX on AssetValueMode {
  String get label {
    switch (this) {
      case AssetValueMode.priced:
        return '普通资产';
      case AssetValueMode.priceless:
        return '无价之宝';
    }
  }

  String get localizedLabel => tr('AssetValueMode.$name');

  static AssetValueMode fromValue(String? value) {
    return AssetValueMode.values.firstWhere(
      (e) => e.name == value || e.label == value,
      orElse: () => AssetValueMode.priced,
    );
  }
}

extension TargetModeX on TargetMode {
  String get label {
    switch (this) {
      case TargetMode.none:
        return '无目标';
      case TargetMode.daily:
        return '日均';
      case TargetMode.date:
        return '日期';
      case TargetMode.custom:
        return '天数';
    }
  }

  String get localizedLabel => tr('TargetMode.$name');

  static TargetMode fromValue(String? value) {
    return TargetMode.values.firstWhere(
      (e) => e.name == value || e.label == value,
      orElse: () => TargetMode.none,
    );
  }
}

String assetDateLabel(Asset asset) =>
    asset.isPriceless ? tr('asset.recordDate') : tr('asset.purchaseDate');

String assetValueLabelText(Asset asset, AppSettings settings) =>
    asset.isPriceless ? '∞' : money(asset.totalDisplayValue, settings);

String assetBasePriceText(Asset asset, AppSettings settings) =>
    asset.isPriceless ? '∞' : money(asset.price, settings);

String assetMetricLabel(Asset asset) =>
    asset.isPriceless ? tr('asset.sinceLast') : tr('asset.dailyCost');

String assetMetricValueText(Asset asset, AppSettings settings) =>
    asset.isPriceless
    ? durationWithCalendarText(asset.serviceDays, settings.durationMode)
    : '${money(asset.dailyCost, settings)} ${tr('time.perDay')}';

String assetMetricCompactValue(Asset asset, AppSettings settings) =>
    asset.isPriceless
    ? '${asset.serviceDays}'
    : money(asset.dailyCost, settings);

String assetMetricCompactSuffix(Asset asset) =>
    asset.isPriceless ? ' ${tr('time.day')}' : tr('time.perDay');

extension StickerEngineModeX on StickerEngineMode {
  String get label {
    switch (this) {
      case StickerEngineMode.compact:
        return '轻量';
      case StickerEngineMode.balanced:
        return '均衡';
      case StickerEngineMode.quality:
        return '精细';
      case StickerEngineMode.hqExperimental:
        return '高质量实验';
    }
  }

  String get localizedLabel => tr('StickerEngineMode.$name');

  String get localizedDescription => tr('StickerEngineMode.$name.desc');

  String get description {
    switch (this) {
      case StickerEngineMode.compact:
        return '输入更小、候选更少，速度快且更省体积';
      case StickerEngineMode.balanced:
        return '日常默认，速度与效果平衡';
      case StickerEngineMode.quality:
        return '输入更大、候选更多，效果更稳但更慢';
      case StickerEngineMode.hqExperimental:
        return '更大的输入和更多候选，尽量提升抠图质量，但会更慢';
    }
  }

  static StickerEngineMode fromValue(String? value) {
    return StickerEngineMode.values.firstWhere(
      (e) => e.name == value || e.label == value,
      orElse: () => StickerEngineMode.balanced,
    );
  }
}

extension GlassEffectModeX on GlassEffectMode {
  String get label {
    switch (this) {
      case GlassEffectMode.classic:
        return '经典毛玻璃';
      case GlassEffectMode.liquid:
        return '液态玻璃';
    }
  }

  String get localizedLabel => tr('GlassEffectMode.$name');

  String get localizedDescription => tr('GlassEffectMode.$name.desc');

  String get description {
    switch (this) {
      case GlassEffectMode.classic:
        return '使用 0.79 风格的轻量高斯模糊，稳定、省电、清晰';
      case GlassEffectMode.liquid:
        return '使用场景级液态玻璃折射效果，Dock、加号和保存按钮更有流动质感';
    }
  }

  static GlassEffectMode fromValue(String? value) {
    return GlassEffectMode.values.firstWhere(
      (e) => e.name == value || e.label == value,
      orElse: () => GlassEffectMode.liquid,
    );
  }
}

extension MotionModeX on MotionMode {
  String get label {
    switch (this) {
      case MotionMode.full:
        return '完整动效';
      case MotionMode.reduced:
        return '减少动效';
      case MotionMode.off:
        return '关闭动效';
    }
  }

  String get localizedLabel => tr('MotionMode.$name');

  String get localizedDescription => tr('MotionMode.$name.desc');

  static MotionMode fromValue(String? value) {
    return MotionMode.values.firstWhere(
      (e) => e.name == value || e.label == value,
      orElse: () => MotionMode.full,
    );
  }
}

extension HomeViewModeX on HomeViewMode {
  String get label {
    switch (this) {
      case HomeViewMode.grid:
        return '卡片';
      case HomeViewMode.list:
        return '列表';
      case HomeViewMode.sticker:
        return '贴纸';
    }
  }

  String get localizedLabel => tr('HomeViewMode.$name');

  static HomeViewMode fromValue(String? value) {
    return HomeViewMode.values.firstWhere(
      (e) => e.name == value || e.label == value,
      orElse: () => HomeViewMode.grid,
    );
  }
}

extension SortModeX on SortMode {
  String get label {
    switch (this) {
      case SortMode.dailyCost:
        return '日均';
      case SortMode.price:
        return '价格';
      case SortMode.days:
        return '时长';
      case SortMode.recent:
        return '最新';
    }
  }

  String get localizedLabel => tr('SortMode.$name');
}
