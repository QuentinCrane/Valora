// Builds the real icon chooser around synthetic data. Profile mode only; no account/DB access.
import 'dart:async';
import 'dart:convert';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:valora_assets/main.dart';

Iterable<Element> walk(Element root) sync* {
  yield root;
  final children = <Element>[];
  root.visitChildren(children.add);
  for (final c in children) {
    yield* walk(c);
  }
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  for (final mode in [GlassEffectMode.classic, GlassEffectMode.liquid]) {
    final store = AppStore();
    store.settings = store.settings
        .copyWith(glassEffectMode: mode, motionMode: MotionMode.full);
    final nav = GlobalKey<NavigatorState>();
    runApp(AppScope(
        key: ValueKey(mode),
        store: store,
        child: MaterialApp(
            navigatorKey: nav,
            theme: buildAppTheme(Brightness.light),
            supportedLocales: const [Locale('en')],
            locale: const Locale('en'),
            localizationsDelegates: const [
              AppLocalizationsDelegate(),
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate
            ],
            home: const Scaffold(
                body: Center(
                    child: Icon(Icons.inventory_2_outlined, size: 64))))));
    await Future<void>.delayed(const Duration(seconds: 2));
    unawaited(showModalBottomSheet<void>(
        context: nav.currentState!.overlay!.context,
        isScrollControlled: true,
        useSafeArea: true,
        backgroundColor: Colors.transparent,
        builder: (_) =>
            const SizedBox(height: 580, child: IconPickerSheet(initial: ''))));
    await Future<void>.delayed(const Duration(seconds: 2));
    final root = WidgetsBinding.instance.rootElement!;
    walk(root)
        .map((e) => e.widget)
        .whereType<IconSourceTabs>()
        .single
        .onChanged(2);
    await Future<void>.delayed(const Duration(seconds: 1));
    ScrollPosition? found;
    for (var attempt = 0; attempt < 80 && found == null; attempt++) {
      final scrolls = walk(root)
          .whereType<StatefulElement>()
          .map((e) => e.state)
          .whereType<ScrollableState>()
          .where((s) => s.mounted)
          .map((s) => s.position)
          .where((p) =>
              p.hasContentDimensions &&
              axisDirectionToAxis(p.axisDirection) == Axis.vertical)
          .toList();
      for (final p in scrolls) {
        if (p.maxScrollExtent >= 320) {
          found = p;
          break;
        }
      }
      if (found == null && attempt % 15 == 0) {
        debugPrint(
            'VALORA_ICON_WAIT mode=${mode.name} extents=${scrolls.map((p) => p.maxScrollExtent).toList()}');
      }
      if (found == null)
        await Future<void>.delayed(const Duration(milliseconds: 250));
    }
    if (found == null) throw StateError('3D grid lacks 320 dp of travel');
    final pos = found;
    Future<void> sweep() async {
      await pos.animateTo(320,
          duration: const Duration(milliseconds: 300), curve: Curves.easeOut);
      await pos.animateTo(0,
          duration: const Duration(milliseconds: 300), curve: Curves.easeOut);
    }

    await sweep();
    await Future<void>.delayed(const Duration(seconds: 1));
    final frames = <FrameTiming>[];
    void record(List<FrameTiming> f) => frames.addAll(f);
    WidgetsBinding.instance.addTimingsCallback(record);
    for (var i = 0; i < 10; i++) {
      await sweep();
    }
    await Future<void>.delayed(const Duration(seconds: 1));
    WidgetsBinding.instance.removeTimingsCallback(record);
    if (frames.isEmpty) {
      throw StateError('No FrameTiming samples');
    }
    int pct(List<int> a, double q) {
      a.sort();
      return a[((a.length - 1) * q).round()];
    }

    final build = frames.map((f) => f.buildDuration.inMicroseconds).toList();
    final raster = frames.map((f) => f.rasterDuration.inMicroseconds).toList();
    int over(int us) => frames
        .where((f) =>
            f.buildDuration.inMicroseconds > us ||
            f.rasterDuration.inMicroseconds > us)
        .length;
    debugPrint('VALORA_ICON_BENCH ' +
        jsonEncode({
          'glass': mode.name,
          'frames': frames.length,
          'distanceDp': 320,
          'sweeps': 20,
          'buildP50ms': pct(build, .50) / 1000,
          'buildP95ms': pct(build, .95) / 1000,
          'rasterP50ms': pct(raster, .50) / 1000,
          'rasterP95ms': pct(raster, .95) / 1000,
          'over8ms': over(8333),
          'over16ms': over(16667)
        }));
    nav.currentState!.pop();
    await Future<void>.delayed(const Duration(seconds: 1));
  }
}
