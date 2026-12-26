import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:valora_assets/main.dart';

Widget host(AppStore store, Widget child, {bool highContrast = false}) =>
    AppScope(
      store: store,
      child: MaterialApp(
        key: ValueKey((
          store.settings.touchLightEnabled,
          store.settings.motionMode,
          highContrast,
        )),
        theme: buildAppTheme(Brightness.light),
        localizationsDelegates: const [
          AppLocalizationsDelegate(),
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        supportedLocales: const [Locale('zh'), Locale('en')],
        locale: const Locale('en'),
        builder: (ctx, body) => MediaQuery(
          data: MediaQuery.of(ctx).copyWith(highContrast: highContrast),
          child: body!,
        ),
        home: Scaffold(body: child),
      ),
    );

void main() {
  test(
    'all device IDs resolve, are distinct and keep prior saved tablet IDs',
    () {
      const ids = [
        'z3d:earbuds',
        'z3d:fitness_band',
        'z3d:speaker',
        'z3d:tablet',
      ];
      for (final id in ids) {
        expect(isValora3DIcon(id), isTrue);
        expect(kThreeDIconLibrary['全部']!.where((e) => e == id).length, 1);
        expect(kThreeDIconLibrary['数码']!.where((e) => e == id).length, 1);
      }
      expect(ids.map((s) => kThreeDIconSpecs[s]!.glyph).toSet().length, 4);
      expect(kThreeDIconSpecs.keys.toSet(), kThreeDIconLibrary['全部']!.toSet());
    },
  );
  for (final tab in [ComposeTab.asset, ComposeTab.wish]) {
    testWidgets('fast scroll, select and reopen a 3D device from ${tab.name}', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(420, 820);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final store = AppStore();
      store.settings = store.settings.copyWith(motionMode: MotionMode.off);
      await tester.pumpWidget(host(store, ComposePage(initialTab: tab)));
      final open = find.byType(EditableIconPreview).first;
      await tester.tap(open);
      await tester.pumpAndSettle();
      await tester.tap(find.text(tr('iconEditor.builtIn')));
      await tester.pumpAndSettle();
      await tester.tap(find.text(tr('iconPicker.threeDIcon')));
      await tester.pumpAndSettle();
      final grid = find.byType(GridView);
      expect(grid, findsOneWidget);
      await tester.fling(grid, const Offset(0, -340), 2600);
      await tester.pumpAndSettle();
      await tester.fling(grid, const Offset(0, 440), 3200);
      await tester.pumpAndSettle();
      await tester.tap(find.text(tl('数码')));
      await tester.pumpAndSettle();
      final id = tab == ComposeTab.asset ? 'z3d:earbuds' : 'z3d:speaker';
      await tester.tap(find.byKey(ValueKey('icon-choice:$id')));
      await tester.pumpAndSettle();
      await tester.tap(find.text(tr('common.confirm')));
      await tester.pumpAndSettle();
      await tester.tap(
        find.widgetWithText(FilledButton, tr('iconEditor.apply')),
      );
      await tester.pumpAndSettle();
      expect(tester.widget<EditableIconPreview>(open).controller.text, id);
      await tester.tap(open);
      await tester.pumpAndSettle();
      await tester.tap(find.text(tr('iconEditor.builtIn')));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<IconChoiceTile>(find.byKey(ValueKey('icon-choice:$id')))
            .active,
        isTrue,
      );
      expect(tester.takeException(), isNull);
    });
  }
  testWidgets('3D gallery avoids full-sheet refraction in liquid mode', (
    tester,
  ) async {
    final store = AppStore();
    store.settings = store.settings.copyWith(
      glassEffectMode: GlassEffectMode.liquid,
      motionMode: MotionMode.full,
    );
    await tester.pumpWidget(
      host(store, const IconPickerSheet(initial: 'z3d:earbuds')),
    );
    expect(find.byType(ValoraGlassSheetSurface), findsNothing);
    expect(find.byType(GridView), findsOneWidget);
    await tester.tap(find.text('Emoji'));
    await tester.pumpAndSettle();
    expect(find.byType(ValoraGlassSheetSurface), findsOneWidget);
  });
  testWidgets('Appearance switches light on and back off', (tester) async {
    final store = AppStore();
    await tester.pumpWidget(host(store, const SettingsHomePage()));
    await tester.tap(find.byKey(const ValueKey('settings.appearance')));
    await tester.pumpAndSettle();
    final row = find.text(tr('settings.touchLight'));
    await tester.ensureVisible(row);
    await tester.tap(row);
    await tester.pumpAndSettle();
    expect(store.settings.touchLightEnabled, isTrue);
    await tester.tap(row);
    await tester.pumpAndSettle();
    expect(store.settings.touchLightEnabled, isFalse);
  });
  test(
    'old preferences default off; enabling and disabling survive reload',
    () {
      expect(AppSettings.fromMap({}).touchLightEnabled, isFalse);
      final enabled = AppSettings.fromMap(
        AppSettings().copyWith(touchLightEnabled: true).toMap(),
      );
      expect(enabled.touchLightEnabled, isTrue);
      expect(
        AppSettings.fromMap(enabled.copyWith(touchLightEnabled: false).toMap())
            .touchLightEnabled,
        isFalse,
      );
    },
  );
  testWidgets(
    'touch light is opt-in, off for high contrast or reduced motion',
    (tester) async {
      final store = AppStore();
      final widget = ValoraGlassIconButton(icon: Icons.add, onTap: () {});
      Finder paint() => find.byWidgetPredicate(
        (w) =>
            w is CustomPaint &&
            w.foregroundPainter.runtimeType.toString() == '_TouchLightPainter',
      );
      await tester.pumpWidget(host(store, widget));
      expect(paint(), findsNothing);
      store.settings = store.settings.copyWith(
        touchLightEnabled: true,
        motionMode: MotionMode.full,
      );
      await tester.pumpWidget(host(store, widget));
      await tester.pump();
      expect(paint(), findsOneWidget);
      final gesture = await tester.startGesture(tester.getCenter(paint()));
      await tester.pump();
      await gesture.moveBy(const Offset(20, 0));
      await gesture.up();
      await tester.pump();
      await tester.pumpWidget(host(store, widget, highContrast: true));
      expect(paint(), findsNothing);
      store.settings = store.settings.copyWith(motionMode: MotionMode.reduced);
      await tester.pumpWidget(host(store, widget));
      expect(paint(), findsNothing);
    },
  );
}
