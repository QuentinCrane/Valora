import 'dart:convert';
import 'dart:io';
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter/services.dart';
import 'package:valora_assets/main.dart';
import 'package:valora_assets/performance_dataset.dart';
import 'package:valora_assets/performance_metrics.dart';

void main() {
  definePerformanceBaselineTests();
}

void definePerformanceBaselineTests() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const storageChannel = MethodChannel('valora/local_store');
  var persistedJson = '';
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(storageChannel, (call) async {
        switch (call.method) {
          case 'saveJson':
            persistedJson =
                (call.arguments as Map<Object?, Object?>)['json'] as String;
            return true;
          case 'loadJson':
            return {
              'status': persistedJson.trim().isEmpty ? 'empty' : 'success',
              'json': persistedJson,
              if (persistedJson.trim().isNotEmpty)
                'lastValidatedJson': persistedJson,
            };
          case 'markValidated':
            return true;
        }
        return null;
      });
  const nativeChannel = MethodChannel('valora/native');
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(nativeChannel, (call) async {
        if (call.method == 'getInitialIntentInfo') {
          return <String, dynamic>{'status': 'success', 'data': ''};
        }
        return <String, dynamic>{'status': 'success', 'data': true};
      });

  testWidgets('Valora reproducible performance baseline', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final records = <Map<String, dynamic>>[];
    for (final scale in _selectedScales()) {
      final dataset = ValoraPerformanceDataset(scale: scale);
      final store = AppStore();
      store.importMap(dataset.toPersistedMap());
      store.settings = store.settings.copyWith(
        onboardingCompleted: true,
        glassEffectMode: GlassEffectMode.classic,
        language: AppLanguageSetting.zhHant,
      );
      configureRuntimeSettings(store.settings);

      await _measure(tester, dataset, 'cold_start', records, () async {
        await tester.pumpWidget(_harness(store));
        await _pumpStable(tester);
      });
      await _measure(
        tester,
        dataset,
        'home_scroll_list_grid_sticker',
        records,
        () => _scrollHomeModes(tester),
      );
      await _measure(
        tester,
        dataset,
        'continuous_search_and_clear',
        records,
        () => _searchAndClear(tester, store),
      );
      await _measure(
        tester,
        dataset,
        'tab_round_trip_x10',
        records,
        () => _roundTripTabs(tester),
      );
      await _measure(
        tester,
        dataset,
        'analytics_and_details',
        records,
        () => _openAnalyticsAndScroll(tester),
      );
      await _measure(
        tester,
        dataset,
        'settings_slider',
        records,
        () => _dragSettingsSliders(tester, store),
      );
      await _measure(
        tester,
        dataset,
        'asset_edit_delete_restore_and_save',
        records,
        () => _mutateAndPersist(store),
      );
      await _measure(
        tester,
        dataset,
        'archive_import_10mb_or_100mb',
        records,
        () => _importArchive(store, dataset),
      );
      await _measure(
        tester,
        dataset,
        'sticker_preview_parameter_adjustment',
        records,
        () => _adjustStickerParameters(store),
      );
    }
    expect(records, isNotEmpty);
    final failed = records.where((record) {
      final counters = record['counters'] as Map;
      return counters.containsKey('error') ||
          counters['frameworkExceptionCount'] != 0;
    });
    expect(failed, isEmpty, reason: 'Every benchmark interaction must run.');
  });
}

List<ValoraBenchmarkScale> _selectedScales() {
  final requested = Platform.environment['VALORA_BENCHMARK_SCALE'] ?? 'small';
  if (requested == 'all') return ValoraBenchmarkScale.values;
  final selected = ValoraBenchmarkScale.values
      .where((scale) => scale.name == requested)
      .toList();
  return selected.isEmpty ? [ValoraBenchmarkScale.small] : selected;
}

Widget _harness(AppStore store) => AppScope(
  store: store,
  child: MaterialApp(
    debugShowCheckedModeBanner: false,
    locale: const Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hant'),
    localizationsDelegates: const [
      AppLocalizationsDelegate(),
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
    supportedLocales: const [
      Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hant'),
      Locale('en'),
    ],
    theme: buildAppTheme(Brightness.light),
    home: const ShellPage(),
  ),
);

Future<void> _measure(
  WidgetTester tester,
  ValoraPerformanceDataset dataset,
  String scenario,
  List<Map<String, dynamic>> records,
  Future<void> Function() action,
) async {
  final frames = <FrameTiming>[];
  final callback = frames.addAll;
  WidgetsBinding.instance.addTimingsCallback(callback);
  final beforeMemory = ProcessInfo.currentRss;
  final stopwatch = Stopwatch()..start();
  final frameworkExceptions = <String>[];
  Object? error;
  try {
    _drainFrameworkExceptions(tester, frameworkExceptions);
    await action();
    await tester.pump(const Duration(milliseconds: 200));
    _drainFrameworkExceptions(tester, frameworkExceptions);
  } catch (caught) {
    error = caught;
  } finally {
    _drainFrameworkExceptions(tester, frameworkExceptions);
    stopwatch.stop();
    WidgetsBinding.instance.removeTimingsCallback(callback);
  }
  final afterMemory = ProcessInfo.currentRss;
  final ui = frames
      .map((timing) => timing.buildDuration.inMicroseconds / 1000)
      .toList();
  final raster = frames
      .map((timing) => timing.rasterDuration.inMicroseconds / 1000)
      .toList();
  final missed = frames
      .where(
        (timing) =>
            timing.buildDuration.inMicroseconds > 16667 ||
            timing.rasterDuration.inMicroseconds > 16667,
      )
      .length;
  final record = ValoraBenchmarkRecord(
    scenario: scenario,
    dataset: dataset.scale.name,
    metrics: {
      'wall_ms': ValoraBenchmarkSummary.fromValues([
        stopwatch.elapsedMicroseconds / 1000,
      ]),
      'ui_ms': ValoraBenchmarkSummary.fromValues(ui),
      'raster_ms': ValoraBenchmarkSummary.fromValues(raster),
    },
    counters: {
      'frameCount': frames.length,
      'missedFrameBudget': missed,
      'memoryBeforeMb': beforeMemory / (1024 * 1024),
      'memoryAfterMb': afterMemory / (1024 * 1024),
      'buildLayoutPaint': 'timeline_required_for_breakdown',
      'gc': 'timeline_required_for_breakdown',
      'frameworkExceptionCount': frameworkExceptions.length,
      if (frameworkExceptions.isNotEmpty)
        'frameworkExceptions': frameworkExceptions,
      if (error != null) 'error': error.toString(),
    },
  );
  final map = record.toMap();
  records.add(map);
  // JSONL output is intentionally easy to pipe into performance_report.dart.
  // ignore: avoid_print
  print(jsonEncode(map));
}

void _drainFrameworkExceptions(WidgetTester tester, List<String> destination) {
  for (var index = 0; index < 64; index++) {
    final exception = tester.takeException();
    if (exception == null) return;
    final summary = exception.toString().split('\n').first.trim();
    destination.add(summary);
  }
}

Future<void> _scrollHomeModes(WidgetTester tester) async {
  for (final mode in [
    'HomeViewMode.grid',
    'HomeViewMode.list',
    'HomeViewMode.sticker',
  ]) {
    final scrollable = find
        .descendant(
          of: find.byKey(const PageStorageKey<String>('valora.home')),
          matching: find.byType(Scrollable),
        )
        .first;
    final position = tester.state<ScrollableState>(scrollable).position;
    position.jumpTo(position.minScrollExtent);
    await _pumpStable(tester);
    final sort = find.byTooltip(tr('home.sortAndDisplayStyle'));
    await tester.ensureVisible(sort);
    await tester.tap(sort);
    await _pumpStable(tester, frames: 8);
    final choice = find.widgetWithText(ChoiceChip, tr(mode));
    await tester.ensureVisible(choice);
    await tester.tap(choice);
    await tester.pump();
    expect(tester.widget<ChoiceChip>(choice).selected, isTrue);
    final done = find.widgetWithText(FilledButton, tr('common.done'));
    await tester.ensureVisible(done);
    await tester.tap(done);
    await _pumpStable(tester, frames: 8);
    for (var index = 0; index < 6; index++) {
      await tester.fling(
        scrollable,
        const Offset(0, -480),
        1000,
        warnIfMissed: false,
      );
      await tester.pump(const Duration(milliseconds: 80));
    }
    position.jumpTo(position.minScrollExtent);
    await _pumpStable(tester);
  }
}

Future<void> _pumpStable(WidgetTester tester, {int frames = 4}) async {
  for (var index = 0; index < frames; index++) {
    await tester.pump(const Duration(milliseconds: 80));
  }
}

Future<void> _searchAndClear(WidgetTester tester, AppStore store) async {
  final search = find.byTooltip(tr('home.searchTitle'));
  await tester.tap(search);
  await _pumpStable(tester, frames: 8);
  final field = find.byType(TextField).last;
  await tester.enterText(field, 'benchmark');
  await tester.enterText(field, 'benchmark asset 1');
  await tester.testTextInput.receiveAction(TextInputAction.done);
  await _pumpStable(tester, frames: 8);
  expect(store.query, 'benchmark asset 1');

  await tester.tap(search);
  await _pumpStable(tester, frames: 8);
  await tester.enterText(field, '');
  await tester.testTextInput.receiveAction(TextInputAction.done);
  await _pumpStable(tester, frames: 8);
  expect(store.query, isEmpty);
}

Future<void> _tapDockTab(WidgetTester tester, String labelKey) {
  final label = tr(labelKey);
  final item = find.byWidgetPredicate(
    (widget) => widget is Semantics && widget.properties.label == label,
  );
  expect(item, findsOneWidget);
  return tester.tapAt(tester.getCenter(item));
}

Future<void> _roundTripTabs(WidgetTester tester) async {
  const tabs = [
    'dock.wishes',
    'dock.analytics',
    'dock.settings',
    'dock.assets',
  ];
  for (var cycle = 0; cycle < 10; cycle++) {
    for (final tab in tabs) {
      await _tapDockTab(tester, tab);
      await tester.pump(const Duration(milliseconds: 90));
    }
  }
  await _pumpStable(tester, frames: 8);
  final page = tester.widget<PageView>(find.byType(PageView)).controller!.page;
  expect(page, 0);
}

Future<void> _openAnalyticsAndScroll(WidgetTester tester) async {
  await _tapDockTab(tester, 'dock.analytics');
  await _pumpStable(tester, frames: 8);
  if (find.text(tr('analytics.noAssets')).evaluate().isNotEmpty) {
    expect(find.text(tr('home.addAsset')), findsOneWidget);
    await _tapDockTab(tester, 'dock.assets');
    return;
  }
  await tester.tap(find.text(tr('analytics.netCost')));
  await _pumpStable(tester, frames: 8);
  expect(find.text(tr('analytics.coreMetricsDetail')), findsOneWidget);
  await tester.binding.handlePopRoute();
  await _pumpStable(tester, frames: 8);

  final scrollable = find
      .descendant(
        of: find.byKey(const PageStorageKey<String>('valora.analytics')),
        matching: find.byType(Scrollable),
      )
      .first;
  for (var index = 0; index < 8; index++) {
    await tester.fling(scrollable, const Offset(0, -420), 900);
    await tester.pump(const Duration(milliseconds: 100));
  }
  await _tapDockTab(tester, 'dock.assets');
  await _pumpStable(tester, frames: 8);
}

Future<void> _dragSettingsSliders(WidgetTester tester, AppStore store) async {
  await _tapDockTab(tester, 'dock.settings');
  await _pumpStable(tester, frames: 8);
  await tester.tap(find.byKey(const ValueKey('settings.appearance')));
  await _pumpStable(tester, frames: 8);

  final mode = find.widgetWithText(SettingRow, tr('settings.glassEffect'));
  Future<void> chooseGlassMode(GlassEffectMode value) async {
    await tester.ensureVisible(mode);
    await _pumpStable(tester, frames: 8);
    await tester.tap(mode);
    await _pumpStable(tester, frames: 8);
    await tester.tap(find.text(value.localizedLabel).last);
    await _pumpStable(tester, frames: 8);
    expect(store.settings.glassEffectMode, value);
  }

  await chooseGlassMode(GlassEffectMode.liquid);
  final slider = find.byType(Slider);
  expect(slider, findsOneWidget);
  final initial = store.settings.liquidGlassSoftness;
  await tester.ensureVisible(slider);
  await _pumpStable(tester, frames: 8);
  await tester.drag(slider, Offset(initial < .8 ? 80 : -80, 0));
  await tester.pump(const Duration(milliseconds: 60));
  expect(store.settings.liquidGlassSoftness, isNot(initial));

  await chooseGlassMode(GlassEffectMode.classic);
  await tester.binding.handlePopRoute();
  await _pumpStable(tester, frames: 8);
  await _tapDockTab(tester, 'dock.assets');
  await _pumpStable(tester, frames: 8);
}

Future<void> _mutateAndPersist(AppStore store) async {
  if (store.assets.isNotEmpty) {
    final original = store.assets.first;
    await store.upsertAsset(original.copyWith(name: '${original.name} edited'));
    await store.deleteAssetWithUndo(original.id);
    await store.undoLastAction();
  }
  await store.save();
}

Future<void> _importArchive(
  AppStore store,
  ValoraPerformanceDataset dataset,
) async {
  final json = dataset.toJson(
    targetBytes: dataset.scale.archiveTargetBytes ?? 10 * 1024 * 1024,
  );
  store.importMap(Map<String, dynamic>.from(jsonDecode(json) as Map));
}

Future<void> _adjustStickerParameters(AppStore store) async {
  for (var index = 0; index < 80; index++) {
    store.settings = store.settings.copyWith(
      liquidGlassSoftness: (index % 100) / 100,
      homeMetaFontScale: 1 + (index % 10) / 100,
    );
    store.notifyListeners();
  }
}
