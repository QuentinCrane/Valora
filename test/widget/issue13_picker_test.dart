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
  test('emoji gallery includes all groups exactly once', () {
    final all = kEmojiIconLibrary['全部']!;
    expect(all.toSet(), hasLength(all.length));
    for (final group in kEmojiIconLibrary.values) {
      expect(all, containsAll(group));
    }
    expect(all, containsAll(['🩺', '🪛', '🐱', '📷']));
  });

  testWidgets(
    'search includes localized stickers and separate built-in symbols',
    (tester) async {
      await tester.pumpWidget(
        host(AppStore(), const IconPickerSheet(initial: 'z3d:box')),
      );
      final field = find.byType(TextField);
      expect(kThreeDIconLibrary['图示']!.length, greaterThan(180));
      for (final id in kThreeDIconLibrary['图示']!) {
        expect(kThreeDIconSpecs[id]!.sticker, isNull);
      }
      for (final (query, id) in [
        ('三折屏', 'decal_tri_fold'),
        ('折叠屏', 'decal_book_fold'),
        ('小折叠', 'decal_flip_closed'),
        ('Tri-fold', 'decal_tri_fold'),
        ('双屏电脑', 'decal_dual_screen_laptop'),
        ('开放式', 'decal_clip_buds'),
        ('360度', 'decal_camera_360'),
        ('显卡', 'decal_graphics_card'),
        ('gpu', 'decal_graphics_card'),
        ('音响', 'decal_audio'),
        ('TELEPHOTO', 'decal_long_white_telephoto_lens'),
        ('coffee maker', 'symbol_coffee_maker'),
        ('园艺剪', 'decal_garden_shears'),
      ]) {
        await tester.enterText(field, query);
        await tester.pumpAndSettle();
        expect(find.byKey(ValueKey('icon-choice:z3d:$id')), findsOneWidget);
      }
      await tester.enterText(field, 'no-such-icon');
      await tester.pumpAndSettle();
      expect(find.text('No icons found'), findsOneWidget);
      await tester.tap(find.byIcon(Icons.clear));
      await tester.pumpAndSettle();
      expect(find.byType(GridView), findsOneWidget);
    },
  );
  test(
    'phone shapes have independent IDs and survive asset and wish export',
    () {
      final phones = kThreeDIconLibrary['手机']!;
      expect(
        phones,
        containsAll([
          'z3d:decal_phone',
          'z3d:decal_folding_smartphone',
          'z3d:decal_tri_fold',
          'z3d:decal_flip_half',
        ]),
      );
      for (final id in phones) {
        final data = {'iconValue': id};
        expect(Asset.fromMap(Asset.fromMap(data).toMap()).iconValue, id);
        expect(Wish.fromMap(Wish.fromMap(data).toMap()).iconValue, id);
      }
    },
  );
  testWidgets('sticker picker exposes all packaged images', (tester) async {
    final store = AppStore();
    await tester.pumpWidget(
      host(store, const IconPickerSheet(initial: 'z3d:decal_auto')),
    );
    await tester.tap(find.text('Stickers'));
    await tester.pumpAndSettle();
    final ids = kThreeDIconLibrary['贴纸']!;
    expect(ids.toSet(), hasLength(467));
    expect(
      ids.map((id) => kThreeDIconSpecs[id]!.sticker).toSet(),
      hasLength(ids.length),
    );
    for (final id in ids) {
      expect(
        kThreeDIconLibrary.entries.where(
          (e) => e.key != "贴纸" && e.key != "全部" && e.value.contains(id),
        ),
        hasLength(1),
      );
      final tile = find.byKey(ValueKey('icon-choice:$id'));
      await tester.scrollUntilVisible(
        tile,
        100,
        maxScrolls: 500,
        scrollable: find.descendant(
          of: find.byType(GridView),
          matching: find.byType(Scrollable),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.descendant(of: tile, matching: find.byType(Image)),
        findsOneWidget,
      );
      expect(isValora3DIcon(id), isTrue);
      expect(kThreeDIconLibrary['全部']!.where((v) => v == id), hasLength(1));
    }
    expect(kThreeDIconSpecs['z3d:car']!.sticker, isNull);
    expect(tester.takeException(), isNull);
  });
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
        final data = {'iconValue': id};
        expect(Asset.fromMap(Asset.fromMap(data).toMap()).iconValue, id);
        expect(Wish.fromMap(Wish.fromMap(data).toMap()).iconValue, id);
        expect(kThreeDIconLibrary['全部']!.where((e) => e == id).length, 1);
        expect(kThreeDIconLibrary['数码']!.where((e) => e == id).length, 1);
      }
      expect(ids.map((s) => kThreeDIconSpecs[s]!.glyph).toSet().length, 4);
      expect(kThreeDIconSpecs.keys.toSet(), kThreeDIconLibrary['全部']!.toSet());
    },
  );
  for (final (tab, group, id) in [
    (ComposeTab.asset, '数码', 'z3d:earbuds'),
    (ComposeTab.wish, '数码', 'z3d:speaker'),
    (ComposeTab.asset, '手机', 'z3d:decal_tri_fold'),
    (ComposeTab.wish, '手机', 'z3d:decal_flip_half'),
    (ComposeTab.asset, '贴纸', 'z3d:decal_auto'),
    (ComposeTab.wish, '贴纸', 'z3d:decal_buds'),
    (ComposeTab.asset, '贴纸', 'z3d:decal_plant'),
  ]) {
    testWidgets(
      'fast scroll, select and reopen a 3D device $id from ${tab.name}',
      (tester) async {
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
        final chip = find.text(switch (group) {
          '贴纸' => 'Stickers',
          '手机' => 'Phones',
          _ => tl(group),
        });
        await tester.ensureVisible(chip);
        await tester.pumpAndSettle();
        await tester.tap(chip);
        await tester.pumpAndSettle();

        final target = find.byKey(ValueKey('icon-choice:$id'));
        await tester.scrollUntilVisible(
          target,
          maxScrolls: 500,
          150,
          scrollable: find.descendant(
            of: grid,
            matching: find.byType(Scrollable),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(target);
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
      },
    );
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
