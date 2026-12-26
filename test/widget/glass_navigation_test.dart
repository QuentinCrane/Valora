import 'dart:ui' show SemanticsAction;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_easy/liquid_glass_easy.dart' as lge;
import 'package:valora_assets/main.dart';

void main() {
  testWidgets('glass navigation supports taps, dragging, add and semantics', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final semantics = tester.ensureSemantics();
    final store = AppStore();
    var selected = 0;
    var added = 0;
    await tester.pumpWidget(
      AppScope(
        store: store,
        child: MaterialApp(
          home: Scaffold(
            body: lge.LiquidGlassView(
              realTimeCapture: false,
              backgroundWidget: const ColoredBox(color: Colors.white),
              child: StatefulBuilder(
                builder: (context, setState) => ValoraGlassNavigation(
                  index: selected,
                  onChanged: (value) => setState(() => selected = value),
                  onAdd: () => added++,
                  dockWidth: 196,
                  dockHeight: 76,
                  addSize: 66,
                  safeBottom: 0,
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));
    for (final label in [
      tr('dock.assets'),
      tr('dock.wishes'),
      tr('dock.analytics'),
      tr('dock.settings'),
    ]) {
      final finder = find.bySemanticsLabel(label);
      expect(finder, findsOneWidget);
      expect(tester.getSize(finder).width, greaterThanOrEqualTo(48));
      expect(tester.getSize(finder).height, greaterThanOrEqualTo(48));
      expect(
        tester
            .getSemantics(finder)
            .getSemanticsData()
            .hasAction(SemanticsAction.tap),
        isTrue,
      );
    }
    final bar = find.byKey(const ValueKey('valora.shell.library-tab-bar'));
    final origin = tester.getTopLeft(bar);
    await tester.tapAt(origin + const Offset(74, 38));
    await tester.pump(const Duration(milliseconds: 100));
    expect(selected, 1);
    await tester.dragFrom(origin + const Offset(25, 38), const Offset(150, 0));
    await tester.pump(const Duration(milliseconds: 100));
    expect(selected, 3);
    await tester.tap(find.byKey(const ValueKey('valora.shell.library-add')));
    await tester.pump();
    expect(added, 1);
    expect(tester.takeException(), isNull);
    semantics.dispose();
  });

  testWidgets('small surfaces follow glass and reduced-motion settings', (
    tester,
  ) async {
    final store = AppStore();
    Widget page() => AppScope(
      store: store,
      child: const MaterialApp(
        home: Scaffold(
          body: ValoraLiquidGlassSurface(
            width: 80,
            height: 48,
            radius: 24,
            child: Text('control'),
          ),
        ),
      ),
    );
    await tester.pumpWidget(page());
    await tester.pump();
    expect(find.byType(lge.LiquidGlassLens), findsOneWidget);
    store.settings = store.settings.copyWith(
      glassEffectMode: GlassEffectMode.classic,
    );
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(page());
    await tester.pump();
    expect(find.byType(lge.LiquidGlassLens), findsNothing);
    expect(find.byType(BackdropFilter), findsWidgets);
  });

  testWidgets(
    'classic dock tracks one pill and cancels a drag without switching tabs',
    (tester) async {
      final store = AppStore();
      addTearDown(store.dispose);
      final changes = <int>[];
      await tester.pumpWidget(
        AppScope(
          store: store,
          child: MaterialApp(
            home: Scaffold(
              body: Center(
                child: SizedBox(
                  width: 280,
                  height: 76,
                  child: LiquidDock(
                    index: 0,
                    onChanged: changes.add,
                    useLiquidGlass: false,
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      final indicator = find.byKey(const ValueKey('valora.dock.selection'));
      expect(indicator, findsOneWidget);
      final origin = tester.getCenter(indicator).dx;
      final drag = await tester.startGesture(tester.getCenter(indicator));
      await drag.moveBy(const Offset(80, 0));
      await drag.moveBy(const Offset(75, 0));
      await tester.pump(const Duration(milliseconds: 35));
      final tracked = tester.getCenter(indicator).dx;
      expect(tracked, greaterThan(origin + 80));
      expect(changes, isEmpty);

      await drag.cancel();
      await tester.pump();
      expect(tester.getCenter(indicator).dx, closeTo(tracked, .01));
      await tester.pumpAndSettle();
      expect(tester.getCenter(indicator).dx, origin);
      expect(changes, isEmpty);
    },
  );

  testWidgets('glass settings controls remain interactive and accessible', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final store = AppStore();
    var enabled = false;
    var value = .5;
    var commits = 0;
    await tester.pumpWidget(
      AppScope(
        store: store,
        child: MaterialApp(
          home: Scaffold(
            body: StatefulBuilder(
              builder: (context, update) {
                return Column(
                  children: [
                    SettingSwitchRow(
                      icon: Icons.blur_on,
                      iconBg: Colors.blue,
                      label: 'Glass switch',
                      description: 'Test',
                      value: enabled,
                      onChanged: (v) => update(() => enabled = v),
                    ),
                    ValoraAdaptiveSlider(
                      value: value,
                      semanticLabel: 'Glass slider',
                      onChanged: (v) => update(() => value = v),
                      onChangeEnd: (_) => commits++,
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));
    final slider = find.byType(Slider);
    final toggle = find.byType(Switch);
    expect(slider, findsOneWidget);
    expect(toggle, findsOneWidget);
    expect(tester.getSize(slider).height, greaterThanOrEqualTo(48));
    expect(find.bySemanticsLabel('Glass slider'), findsOneWidget);
    expect(
      tester
          .getSemantics(find.bySemanticsLabel('Glass slider'))
          .getSemanticsData()
          .hasAction(SemanticsAction.increase),
      isTrue,
    );
    await tester.tap(toggle);
    await tester.pump(const Duration(milliseconds: 100));
    expect(enabled, isTrue);
    expect(tester.getSize(toggle).height, greaterThanOrEqualTo(48));
    await tester.tap(find.text('Glass switch'));
    await tester.pump(const Duration(milliseconds: 100));
    expect(enabled, isFalse);
    await tester.drag(slider, const Offset(30, 0));
    await tester.pump(const Duration(milliseconds: 300));
    expect(value, greaterThan(.5));
    expect(commits, 1);
    expect(tester.takeException(), isNull);
    semantics.dispose();
  });
}
