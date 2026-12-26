import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:valora_assets/main.dart';

void main() {
  testWidgets(
    'sticker preview and export preserve transparency and white outline',
    (tester) async {
      final source = await _createTestPhoto(tester, width: 512, height: 256);
      await tester.runAsync(() async {
        for (final size in [384, 1024]) {
          for (final rim in [0.0, .04]) {
            final png = await renderAdjustedStickerPngBytes(
              source.uri.toString(),
              contain: true,
              scale: .6,
              offsetXFactor: 0,
              offsetYFactor: 0,
              edgeTune: .22,
              cleanupMode: 'none',
              colorTolerance: .15,
              recognitionMode: 'balanced',
              outlineWidth: rim,
              canvasSize: size,
            );
            final codec = await ui.instantiateImageCodec(png);
            final image = (await codec.getNextFrame()).image;
            try {
              final pixels = (await image.toByteData(
                format: ui.ImageByteFormat.rawRgba,
              ))!;
              int sample(double y) =>
                  pixels.getUint32(((size * y).floor() * size + size ~/ 2) * 4);
              expect(sample(.1), 0);
              expect(sample(.33), rim == 0 ? 0 : 0xffffffff);
              expect(sample(.5), 0xff0000ff);
            } finally {
              image.dispose();
              codec.dispose();
            }
          }
        }
      });
    },
  );

  for (final brightness in Brightness.values) {
    testWidgets('short settings choices stay anchored in $brightness', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(320, 680);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final store = AppStore();
      store.settings = store.settings.copyWith(motionMode: MotionMode.off);
      await tester.pumpWidget(
        _app(store, const SettingsHomePage(), brightness: brightness),
      );

      await tester.tap(find.byKey(const ValueKey('settings.appearance')));
      await tester.pumpAndSettle();
      final label = tr('settings.motionMode');
      final row = find.widgetWithText(SettingRow, label);
      final options = find.byType(PopupMenuItem<MotionMode>);
      final trigger = find.text(label);

      await tester.tap(trigger);
      await tester.pumpAndSettle();
      expect(options, findsNWidgets(3));
      final route = ModalRoute.of(tester.element(options.first))!;
      expect(route.transitionDuration, Duration.zero);
      expect(find.byType(BottomSheet), findsNothing);
      expect(
        tester.getTopLeft(options.first).dy,
        greaterThan(tester.getBottomLeft(row).dy),
      );
      for (final option in options.evaluate()) {
        final finder = find.byWidget(option.widget);
        expect(tester.getSize(finder).height, greaterThanOrEqualTo(48));
      }
      final selected = find.widgetWithText(
        PopupMenuItem<MotionMode>,
        MotionMode.off.localizedLabel,
      );
      expect(
        find.descendant(
          of: selected,
          matching: find.byIcon(Icons.check_rounded),
        ),
        findsOneWidget,
      );
      await tester.tapAt(const Offset(15, 15));
      await tester.pumpAndSettle();
      expect(options, findsNothing);
      expect(store.settings.motionMode, MotionMode.off);

      await tester.tap(trigger);
      await tester.pumpAndSettle();
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(options, findsNothing);
      expect(store.settings.motionMode, MotionMode.off);

      await tester.tap(trigger);
      await tester.pumpAndSettle();
      await tester.tap(
        find.widgetWithText(
          PopupMenuItem<MotionMode>,
          MotionMode.reduced.localizedLabel,
        ),
      );
      await tester.pumpAndSettle();
      expect(options, findsNothing);
      expect(store.settings.motionMode, MotionMode.reduced);
      expect(
        find.descendant(
          of: row,
          matching: find.text(MotionMode.reduced.localizedLabel),
        ),
        findsOneWidget,
      );
      await tester.tap(trigger);
      await tester.pumpAndSettle();
      expect(
        ModalRoute.of(tester.element(options.first))!.transitionDuration,
        const Duration(milliseconds: 100),
      );
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  }

  for (final (from, to) in [
    (MotionMode.full, MotionMode.off),
    (MotionMode.off, MotionMode.reduced),
  ]) {
    testWidgets('return from Appearance follows the new motion mode $to', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(320, 680);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final store = AppStore();
      store.settings = store.settings.copyWith(motionMode: from);
      await tester.pumpWidget(_app(store, const SettingsHomePage()));

      final appearance = find.byKey(const ValueKey('settings.appearance'));
      await tester.tap(appearance);
      await tester.pumpAndSettle();
      final page = find.byWidgetPredicate(
        (widget) => widget is SettingsHomePage && widget.asSubPage,
      );
      final animation = ModalRoute.of(tester.element(page))!.animation!;
      await tester.tap(find.text(tr('settings.motionMode')));
      await tester.pumpAndSettle();
      await tester.tap(
        find.widgetWithText(PopupMenuItem<MotionMode>, to.localizedLabel),
      );
      await tester.pumpAndSettle();
      expect(store.settings.motionMode, to);

      await tester.binding.handlePopRoute();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 32));
      if (to == MotionMode.off) {
        expect(page, findsNothing);
        expect(appearance.hitTestable(), findsOneWidget);
      } else {
        expect(page, findsOneWidget);
        expect(animation.value, inExclusiveRange(0, 1));
      }
      await tester.pumpAndSettle();
      expect(page, findsNothing);
      expect(appearance.hitTestable(), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('quick add uses a platform route with motion disabled', (
    tester,
  ) async {
    final store = AppStore();
    store.settings = store.settings.copyWith(motionMode: MotionMode.off);
    late Route<void> opened;
    await tester.pumpWidget(
      _app(
        store,
        Builder(
          builder: (context) => TextButton(
            onPressed: () {
              opened = softRoute<void>(
                const ComposePage(initialTab: ComposeTab.asset),
              );
              Navigator.of(context).push(opened);
            },
            child: const Text('Open form'),
          ),
        ),
      ),
    );

    final open = find.text('Open form');
    await tester.tap(open);
    await tester.pump();
    expect(opened, isA<MaterialPageRoute<void>>());
    final route = opened as MaterialPageRoute<void>;
    expect(route.transitionDuration, Duration.zero);
    expect(route.animation!.status, AnimationStatus.completed);
    final form = find.byType(ComposePage);
    expect(form, findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pump();
    expect(form, findsNothing);
    expect(open.hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  for (final (mode, duration) in [
    (MotionMode.off, Duration.zero),
    (MotionMode.reduced, const Duration(milliseconds: 120)),
  ]) {
    testWidgets('icon chooser sheets follow $mode and allow immediate Back', (
      tester,
    ) async {
      final store = AppStore();
      store.settings = store.settings.copyWith(motionMode: mode);
      final controller = TextEditingController();
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        _app(
          store,
          EditableIconPreview(controller: controller, onChanged: () {}),
        ),
      );
      await tester.tap(find.byType(EditableIconPreview));
      await tester.pumpAndSettle();

      final gallery = find.text(tr('sticker.chooseCover'));
      final builtIn = find.text(tr('iconEditor.builtIn'));
      for (final trigger in [gallery, builtIn]) {
        await tester.tap(trigger);
        await tester.pump();
        final sheet = find.byType(BottomSheet);
        final route = ModalRoute.of(tester.element(sheet))!;
        expect(route.transitionDuration, duration);
        expect(route.reverseTransitionDuration, duration);
        if (duration != Duration.zero) {
          await tester.pump(const Duration(milliseconds: 32));
          expect(route.animation!.value, inExclusiveRange(0, 1));
        }
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        expect(sheet, findsNothing);
        expect(trigger.hitTestable(), findsOneWidget);
      }
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('turning off haptics keeps the native preference disabled', (
    tester,
  ) async {
    final store = AppStore();
    store.settings = store.settings.copyWith(
      motionMode: MotionMode.off,
      hapticsEnabled: true,
      nativeHapticsEnabled: true,
    );
    await tester.pumpWidget(_app(store, const SettingsHomePage()));
    await tester.tap(find.byKey(const ValueKey('settings.appearance')));
    await tester.pumpAndSettle();
    expect(find.text(tr('settings.group.feedback')), findsOneWidget);

    final label = tr('settings.nativeHaptics');
    final nativeSwitch = find.descendant(
      of: find.widgetWithText(SettingSwitchRow, label),
      matching: find.byType(Switch),
    );
    expect(tester.widget<Switch>(nativeSwitch).value, isTrue);
    final mainSwitch = find.text(tr('settings.haptics'));
    await tester.ensureVisible(mainSwitch);
    await tester.pumpAndSettle();
    await tester.tap(mainSwitch);
    await tester.pumpAndSettle();
    expect(tester.widget<Switch>(nativeSwitch).onChanged, isNull);
    expect(find.text(tr('settings.hapticsRequired')), findsOneWidget);
    await tester.ensureVisible(find.text(label));
    await tester.tap(find.text(label));
    await tester.pumpAndSettle();
    expect(store.settings.nativeHapticsEnabled, isTrue);

    await tester.ensureVisible(mainSwitch);
    await tester.tap(mainSwitch);
    await tester.pumpAndSettle();
    expect(tester.widget<Switch>(nativeSwitch).onChanged, isNotNull);
    expect(tester.widget<Switch>(nativeSwitch).value, isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('appearance contains the glass controls and search finds them', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final store = AppStore();
    store.settings = store.settings.copyWith(
      glassEffectMode: GlassEffectMode.classic,
      motionMode: MotionMode.off,
      liquidGlassSoftness: .56,
    );
    await tester.pumpWidget(
      _app(store, const SettingsHomePage(), locale: const Locale('en')),
    );
    final appearance = find.byKey(const ValueKey('settings.appearance'));
    await tester.tap(appearance);
    await tester.pumpAndSettle();

    final glassMode = find.widgetWithText(
      SettingRow,
      tr('settings.glassEffect'),
    );
    final slider = find.byType(SettingSliderRow);
    expect(slider, findsNothing);
    await tester.ensureVisible(glassMode);
    await tester.tap(glassMode);
    await tester.pumpAndSettle();
    await tester.tap(find.text(GlassEffectMode.liquid.localizedLabel));
    await tester.pumpAndSettle();
    expect(store.settings.glassEffectMode, GlassEffectMode.liquid);
    expect(slider, findsOneWidget);
    expect(tester.widget<Slider>(find.byType(Slider)).value, .56);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(appearance, findsOneWidget);
    await tester.tap(find.text(tr('settings.search')));
    await tester.pumpAndSettle();
    final query = find.byType(TextField);
    final result = find.byKey(const ValueKey('search.glassSoftness'));
    await tester.enterText(query, tr('settings.group.glass'));
    await tester.pump();
    expect(find.byKey(const ValueKey('search.glassMode')), findsOneWidget);
    expect(result, findsOneWidget);
    await tester.enterText(query, tr('settings.glassSoftness'));
    await tester.pumpAndSettle();
    await tester.tap(result);
    await tester.pumpAndSettle();
    expect(find.text(tr('settings.appearanceInteraction')), findsOneWidget);
    expect(find.byType(Slider).hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'analytics highlights active assets, target days and upcoming expiries',
    (tester) async {
      tester.view.physicalSize = const Size(390, 930);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final store = AppStore()
        ..settings = const AppSettings(motionMode: MotionMode.off);
      addTearDown(store.dispose);
      final today = dateStorageText(DateTime.now());
      Asset item(String name, double price) => Asset.fromMap({
        'name': name,
        'id': name,
        'price': price,
        'purchaseDateYmd': today,
      });
      store.assets.addAll([
        item(
          'Monitor',
          200,
        ).copyWith(targetMode: TargetMode.daily, targetDailyCost: 10),
        item('Speaker', 80),
        item('Keyboard', 100),
        item('Cable', 10),
        item('Warranty', 0).copyWith(expiresAt: DateTime.now()),
        item('Excluded', 900).copyWith(includeInDailyCost: false),
        item('Retired', 800).copyWith(status: AssetStatus.retired),
      ]);
      await tester.pumpWidget(_app(store, const AnalyticsHomePage()));
      await tester.pumpAndSettle();
      expect(find.text(tr('analytics.today')), findsOneWidget);
      expect(
        find.text(tr('analytics.untilGoal').replaceAll('{n}', '19')),
        findsOneWidget,
      );
      expect(find.text('Speaker'), findsOneWidget);
      expect(find.text('Cable'), findsNothing);
      expect(find.text('Retired'), findsNothing);
      expect(find.text('Excluded'), findsNothing);
      expect(find.byType(ValueTrendChart), findsNothing);
      await tester.tap(find.text('${tr('common.all')} 4'));
      await tester.pumpAndSettle();
      expect(find.text('Cable'), findsOneWidget);
      await tester.tap(find.text('Cable'));
      await tester.pumpAndSettle();
      expect(find.byType(AssetDetailPage), findsOneWidget);
    },
  );

  testWidgets('analytics hides empty rankings and opens charts on demand', (
    tester,
  ) async {
    final store = AppStore()
      ..settings = const AppSettings(motionMode: MotionMode.off);
    addTearDown(store.dispose);
    store.assets.add(
      Asset.fromMap({
        'name': 'Lamp',
        'price': 20,
        'purchaseDateYmd': '2025-01-01',
        'includeInDailyCost': false,
      }),
    );
    await tester.pumpWidget(_app(store, const AnalyticsHomePage()));
    await tester.pumpAndSettle();
    expect(find.text(tr('analytics.activeRanking')), findsNothing);
    expect(find.text(tr('home.dueSoonTitle')), findsNothing);
    await tester.tap(find.text(tr('analytics.charts')));
    await tester.pumpAndSettle();
    expect(find.byType(ValueTrendChart), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('analytics keeps one checkup and one backup entry', (
    tester,
  ) async {
    final store = AppStore();
    store.settings = store.settings.copyWith(motionMode: MotionMode.off);
    store.snapshots.add(
      SnapshotRecord(
        id: 'snapshot-before',
        label: 'Before',
        payload: store.exportJson(includeSnapshots: false),
        createdAt: DateTime(2026, 1, 1),
      ),
    );
    store.assets.add(
      Asset.fromMap({
        'id': 'new-asset',
        'name': 'Desk lamp',
        'price': 120,
        'purchaseDate': '2026-01-01',
      }),
    );
    await tester.pumpWidget(_app(store, const AnalyticsHomePage()));
    await tester.pumpAndSettle();

    final scroll = find.byType(Scrollable).first;
    final checkup = find.text(tr('analytics.assetCheckup'));
    expect(checkup, findsNothing);
    final openReview = find.text(tr('analytics.review'));
    await tester.scrollUntilVisible(openReview, 190, scrollable: scroll);
    await tester.tap(openReview);
    await tester.pumpAndSettle();
    expect(checkup, findsOneWidget);
    expect(
      find.text(store.analyticsSnapshot.insights.first.title),
      findsOneWidget,
    );

    final review = find.byType(SnapshotCompareCard);
    await tester.scrollUntilVisible(review, 220, scrollable: scroll);
    await tester.pumpAndSettle();
    expect(review, findsOneWidget);
    expect(
      find.descendant(
        of: review,
        matching: find.text(
          tlf('home.timeMachineHasSnapshots', {'n': '1', 'label': 'Before'}),
        ),
      ),
      findsOneWidget,
    );
    final delta = find.widgetWithText(
      DetailCell,
      tr('review.assetCountChange'),
    );
    expect(tester.widget<DetailCell>(delta).value, startsWith('+1'));

    final backup = find.descendant(
      of: review,
      matching: find.text(tr('settings.backupRestore')),
    );
    await tester.ensureVisible(backup);
    await tester.pumpAndSettle();
    await tester.tap(backup);
    await tester.pumpAndSettle();
    expect(find.byType(BackupManager), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('an unreadable latest snapshot does not show false deltas', (
    tester,
  ) async {
    final store = AppStore();
    store.settings = store.settings.copyWith(motionMode: MotionMode.off);
    final corrupt = SnapshotRecord(
      id: 'invalid',
      label: 'Unreadable snapshot',
      payload: '{"storageSchemaVersion":99999999}',
      createdAt: DateTime(2026, 1, 1),
    );
    store.snapshots.add(corrupt);
    expect(store.snapshotPreview(corrupt).isValid, isFalse);
    await tester.pumpWidget(_app(store, SnapshotCompareCard(store: store)));
    await tester.pumpAndSettle();

    expect(find.text(tr('destructive.snapshotInvalid')), findsOneWidget);
    expect(find.text(tr('review.assetCountChange')), findsNothing);
    expect(find.text(tr('settings.backupRestore')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('settings search opens a visible row and restores the query', (
    tester,
  ) async {
    final store = AppStore();
    store.settings = store.settings.copyWith(
      glassEffectMode: GlassEffectMode.classic,
      motionMode: MotionMode.off,
    );
    tester.view.physicalSize = const Size(320, 740);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      _app(store, const SettingsHomePage(), textScale: 2),
    );

    expect(find.text(tr('settings.search')), findsOneWidget);
    expect(find.text(tr('settings.group.assets')), findsOneWidget);
    expect(find.text(tr('settings.categoryManage')), findsNothing);
    expect(find.text(tr('settings.localMode')), findsOneWidget);
    final appearance = find.byKey(const ValueKey('settings.appearance'));
    expect(
      tester.widget<SettingRow>(appearance).iconBg,
      const Color(0xFF8998F4),
    );
    expect(
      find.ancestor(of: appearance, matching: find.byType(AppCard)),
      findsOneWidget,
    );

    await tester.tap(find.text(tr('settings.search')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '动画');
    await tester.pump();
    final motionResult = find.text(tr('settings.motionMode'));
    await tester.tap(motionResult);
    await tester.pumpAndSettle();

    expect(find.byType(Hero), findsNothing);
    expect(find.text(tr('settings.appearanceInteraction')), findsOneWidget);
    final motionSetting = find.ancestor(
      of: motionResult,
      matching: find.byType(SettingRow),
    );
    expect(
      find.descendant(
        of: motionSetting,
        matching: find.byIcon(Icons.keyboard_arrow_down_rounded),
      ),
      findsOneWidget,
    );
    await tester.ensureVisible(motionResult);
    await tester.tap(motionResult);
    await tester.pumpAndSettle();
    expect(find.byType(RawRadio<MotionMode>), findsNWidgets(3));
    Navigator.of(tester.element(find.byType(BottomSheet))).pop();
    await tester.pumpAndSettle();
    expect(store.settings.motionMode, MotionMode.off);

    await tester.tap(find.byType(GlassBackButton));
    await tester.pumpAndSettle();
    expect(find.text('动画'), findsOneWidget);
    expect(motionResult, findsOneWidget);
    await tester.enterText(
      find.byType(TextField),
      tr('settings.glassSoftness'),
    );
    await tester.pump();
    expect(find.text(tr('settings.searchEmpty')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('settings decoration follows the data and format pages', (
    tester,
  ) async {
    final store = AppStore();
    store.settings = store.settings.copyWith(motionMode: MotionMode.off);
    tester.view.physicalSize = const Size(320, 740);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      _app(
        store,
        const SettingsHomePage(),
        brightness: Brightness.light,
        textScale: 2,
      ),
    );

    final dataTitle = find.text(tl('本机数据'));
    final preview = find.text(tr('settings.formatPreview'));
    expect(dataTitle, findsNothing);
    expect(preview, findsNothing);

    await tester.tap(find.byKey(const ValueKey('settings.data')));
    await tester.pumpAndSettle();
    final dataCard = find.ancestor(
      of: dataTitle,
      matching: find.byWidgetPredicate((widget) {
        return widget is Container &&
            widget.decoration is BoxDecoration &&
            (widget.decoration! as BoxDecoration).gradient is LinearGradient;
      }),
    );
    final decoration =
        tester.widget<Container>(dataCard).decoration! as BoxDecoration;
    final gradient = decoration.gradient! as LinearGradient;
    expect(gradient.colors, const [
      Color(0xFF7CC6F2),
      Color(0xFFC8EBFF),
      Colors.white,
    ]);
    await tester.tap(find.byType(GlassBackButton));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('settings.assets')));
    await tester.pumpAndSettle();
    final format = find.text(tr('settings.group.format'));
    await tester.ensureVisible(format);
    await tester.tap(format);
    await tester.pumpAndSettle();
    final decimalPlaces = find.text(tr('settings.decimalPlaces'));
    await tester.ensureVisible(decimalPlaces);
    await tester.tap(decimalPlaces);
    await tester.pumpAndSettle();
    expect(find.byType(RawRadio<int>), findsNWidgets(4));
    expect(find.byType(TextField), findsNothing);
    await tester.tap(find.text(tlf('{count} 位', {'count': '3'})).last);
    await tester.pumpAndSettle();
    expect(store.settings.decimalPlaces, 3);
    final currency = find.text(tr('settings.currencySymbol'));
    await tester.ensureVisible(currency);
    await tester.tap(currency);
    await tester.pumpAndSettle();
    expect(find.byType(BottomSheet), findsOneWidget);
    await tester.enterText(find.byType(TextFormField), 'RMB');
    await tester.tap(find.widgetWithText(FilledButton, tr('common.save')));
    await tester.pumpAndSettle();
    expect(store.settings.currencyUnit, 'RMB');
    await tester.ensureVisible(preview);
    final previewCard = find.ancestor(
      of: preview,
      matching: find.byType(AppCard),
    );
    expect(
      find.descendant(of: previewCard, matching: find.text('🏷️')),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: previewCard,
        matching: find.text(money(12345.67, store.settings)),
      ),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'backup page starts with ZIP and snapshots and reveals JSON on demand',
    (tester) async {
      final store = AppStore();
      store.settings = store.settings.copyWith(motionMode: MotionMode.off);
      await tester.pumpWidget(
        _app(store, const SettingsHomePage(), textScale: 1.6),
      );
      await tester.tap(find.text(tr('settings.dataBackup')));
      await tester.pumpAndSettle();
      final backup = find.text(tr('settings.backupRestore'));
      await tester.ensureVisible(backup);
      await tester.tap(backup);
      await tester.pumpAndSettle();

      expect(find.text(tl('分享完整资料包 ZIP')), findsOneWidget);
      expect(find.text(tl('从完整资料包 ZIP 恢复')), findsOneWidget);
      expect(find.text(tl('创建快照')), findsOneWidget);
      expect(find.byType(TextField), findsNothing);

      final json = find.widgetWithText(SettingRow, 'JSON');
      await tester.ensureVisible(json);
      await tester.tap(json);
      await tester.pumpAndSettle();
      expect(find.byType(TextField), findsOneWidget);
      expect(find.text(tl('复制 JSON')), findsOneWidget);
      final restore = find.widgetWithText(OutlinedButton, tl('覆盖恢复'));
      expect(tester.widget<OutlinedButton>(restore).onPressed, isNull);
      expect(tester.takeException(), isNull);
    },
  );

  for (final (method, actionKey) in [
    ('pickImage', 'media.openGallery'),
    ('capturePhoto', 'media.takePhoto'),
  ]) {
    testWidgets(
      'a $method photo can be cropped and applied on a short screen',
      (tester) async {
        final photo = await _createTestPhoto(tester, width: 1600, height: 900);
        const channel = MethodChannel('valora/native');
        final messenger =
            TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
        messenger.setMockMethodCallHandler(
          channel,
          (call) async => call.method == method ? photo.uri.toString() : null,
        );
        addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
        tester.view.physicalSize = const Size(320, 460);
        tester.view.devicePixelRatio = 1;
        tester.view.padding = const FakeViewPadding(top: 24, bottom: 24);
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.view.resetPadding);

        final store = AppStore();
        store.settings = store.settings.copyWith(motionMode: MotionMode.off);
        final brightness = method == 'pickImage'
            ? Brightness.light
            : Brightness.dark;
        final controller = TextEditingController(text: '📦');
        addTearDown(controller.dispose);
        String? applied;
        await tester.pumpWidget(
          _app(
            store,
            EditableIconPreview(
              controller: controller,
              onChanged: () => applied = controller.text,
            ),
            textScale: 2,
            brightness: brightness,
            locale: const Locale('en'),
          ),
        );
        final semantics = tester.ensureSemantics();
        try {
          final editIcon = find.bySemanticsLabel(tr('iconEditor.title'));
          expect(editIcon, findsOneWidget);
          expect(
            tester
                .getSemantics(editIcon)
                .getSemanticsData()
                .hasAction(ui.SemanticsAction.tap),
            isTrue,
          );
          await tester.tap(editIcon);
        } finally {
          semantics.dispose();
        }
        await tester.pumpAndSettle();
        final statusBar = find.descendant(
          of: find.byType(AppBar),
          matching: find.byType(AnnotatedRegion<SystemUiOverlayStyle>),
        );
        expect(
          tester
              .widget<AnnotatedRegion<SystemUiOverlayStyle>>(statusBar)
              .value
              .statusBarIconBrightness,
          brightness == Brightness.light ? Brightness.dark : Brightness.light,
        );
        await tester.tap(find.text(tr('sticker.chooseCover')));
        await tester.pumpAndSettle();
        await _tapAndWaitFor(
          tester,
          find.text(tr(actionKey)),
          find.text(tr('iconEditor.changePhoto')),
        );

        expect(tester.takeException(), isNull);
        expect(
          tester.widget<Image>(find.byType(Image)).image,
          isA<ResizeImage>().having((image) => image.width, 'width', 1024),
        );
        final apply = find.widgetWithText(FilledButton, tr('iconEditor.apply'));
        expect(apply.hitTestable(), findsOneWidget);
        expect(tester.getBottomRight(apply).dy, lessThan(460 - 24));
        expect(tester.widget<FilledButton>(apply).onPressed, isNotNull);
        await _tapAndWaitFor(tester, apply, find.byType(EditableIconPreview));

        expect(find.text(tr('iconEditor.title')), findsNothing);
        expect(applied, isNotNull);
        final output = File.fromUri(Uri.parse(applied!));
        expect(output.uri, isNot(photo.uri));
        expect(output.existsSync(), isTrue);
        final data = output.readAsBytesSync();
        expect(data.take(8), [137, 80, 78, 71, 13, 10, 26, 10]);
        final header = data.buffer.asByteData();
        expect(header.getUint32(16), 1024);
        expect(header.getUint32(20), 1024);
        // Wait for the returned thumbnail's real file read before deleting the
        // fixture. pumpAndSettle only drains scheduled Flutter frames.
        final thumbnail = find.descendant(
          of: find.byType(EditableIconPreview),
          matching: find.byType(Image),
        );
        final provider = tester.widget<Image>(thumbnail).image;
        final previewContext = tester.element(thumbnail);
        await tester.runAsync(() => precacheImage(provider, previewContext));
        await tester.pumpWidget(const SizedBox.shrink());
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets('one tap starts cutout, previews it and keeps it available', (
    tester,
  ) async {
    final photo = await _createTestPhoto(tester);
    final candidate = await _createTestPhoto(tester);
    const channel = MethodChannel('valora/native');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (call) async {
      switch (call.method) {
        case 'pickImage':
          return photo.uri.toString();
        case 'cutoutImageDetailed':
          return jsonEncode({
            'candidates': [
              {'uri': candidate.uri.toString()},
            ],
          });
        case 'discardStickerCutout':
          return true;
      }
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    final store = AppStore();
    store.settings = store.settings.copyWith(motionMode: MotionMode.off);
    final controller = TextEditingController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      _app(
        store,
        EditableIconPreview(controller: controller, onChanged: () {}),
      ),
    );

    await tester.tap(find.byType(EditableIconPreview));
    await tester.pumpAndSettle();
    await tester.tap(find.text(tr('sticker.chooseCover')));
    await tester.pumpAndSettle();
    await _tapAndWaitFor(
      tester,
      find.text(tr('media.openGallery')),
      find.text(tr('iconEditor.changePhoto')),
    );
    expect(find.text(tr('iconEditor.cutout')), findsNothing);
    final auto = find.widgetWithText(ActionChip, tr('compose.aiSticker'));
    await tester.ensureVisible(auto);
    await tester.pump();
    final preview = find.byWidgetPredicate(
      (widget) => widget is Image && widget.image is MemoryImage,
    );
    await _tapAndWaitFor(tester, auto, preview);
    final cutout = find.widgetWithText(ChoiceChip, tr('iconEditor.cutout'));
    expect(tester.widget<ChoiceChip>(cutout).selected, isTrue);
    expect(find.byType(LinearProgressIndicator), findsNothing);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(tester.takeException(), isNull);

    final apply = find.widgetWithText(FilledButton, tr('iconEditor.apply'));
    await _tapAndWaitFor(tester, apply, find.byType(EditableIconPreview));
    final result = File.fromUri(Uri.parse(controller.text));
    expect(result.uri, isNot(candidate.uri));
    expect(result.existsSync(), isTrue);
    expect(tester.takeException(), isNull);
  });

  for (final timeout in [false, true]) {
    testWidgets(
      timeout
          ? 'a cutout timeout leaves the chosen crop ready to apply'
          : 'a failed cutout leaves the chosen crop ready to apply',
      (tester) async {
        final photo = await _createTestPhoto(tester);
        const channel = MethodChannel('valora/native');
        final messenger =
            TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
        final pending = Completer<String>();
        var selections = 0;
        String? cutoutId;
        messenger.setMockMethodCallHandler(channel, (call) async {
          switch (call.method) {
            case 'pickImage':
              selections++;
              return photo.uri.toString();
            case 'cutoutImageDetailed':
              expect(call.arguments['sourceUri'], photo.uri.toString());
              cutoutId = call.arguments['operationId'] as String;
              if (timeout) return pending.future;
              throw PlatformException(code: 'cutout_error');
            case 'cancelNativeOperation':
            case 'discardStickerCutout':
              expect(call.arguments['operationId'], cutoutId);
              return true;
          }
          return null;
        });
        addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
        final store = AppStore();
        store.settings = store.settings.copyWith(motionMode: MotionMode.off);
        final controller = TextEditingController(text: '📦');
        addTearDown(controller.dispose);
        await tester.pumpWidget(
          _app(
            store,
            EditableIconPreview(controller: controller, onChanged: () {}),
          ),
        );

        await tester.tap(find.byType(EditableIconPreview));
        await tester.pumpAndSettle();
        await tester.tap(find.text(tr('sticker.chooseCover')));
        await tester.pumpAndSettle();
        await _tapAndWaitFor(
          tester,
          find.text(tr('media.openGallery')),
          find.text(tr('iconEditor.changePhoto')),
        );
        final crop = find.widgetWithText(ChoiceChip, tr('iconEditor.crop'));
        expect(tester.widget<ChoiceChip>(crop).selected, isTrue);
        final auto = find.widgetWithText(ActionChip, tr('compose.aiSticker'));
        await tester.ensureVisible(auto);
        await tester.tap(auto);
        if (timeout) {
          await tester.pump();
          expect(find.byType(LinearProgressIndicator), findsOneWidget);
          await tester.pump(const Duration(seconds: 31));
          pending.complete('{"candidates": []}');
        }
        await tester.pumpAndSettle();

        expect(find.text(tr('iconEditor.noCutout')), findsOneWidget);
        expect(cutoutId, startsWith('sticker_'));
        expect(controller.text, '📦');
        expect(tester.widget<ChoiceChip>(crop).selected, isTrue);
        expect(photo.existsSync(), isTrue);
        final apply = find.widgetWithText(FilledButton, tr('iconEditor.apply'));
        expect(tester.widget<FilledButton>(apply).onPressed, isNotNull);
        final manual = find.widgetWithText(
          TextButton,
          tr('compose.manualTrace'),
        );
        await tester.ensureVisible(manual);
        await tester.tap(manual);
        await tester.pumpAndSettle();
        expect(tester.widget<FilledButton>(apply).onPressed, isNull);
        final cancel = find.widgetWithText(OutlinedButton, tr('common.cancel'));
        await tester.ensureVisible(cancel);
        await tester.tap(cancel);
        await tester.pumpAndSettle();
        expect(tester.widget<ChoiceChip>(crop).selected, isTrue);
        await _tapAndWaitFor(tester, apply, find.byType(EditableIconPreview));

        final result = File.fromUri(Uri.parse(controller.text));
        expect(result.uri, isNot(photo.uri));
        expect(result.existsSync(), isTrue);
        final data = result.readAsBytesSync();
        expect(data.take(8), [137, 80, 78, 71, 13, 10, 26, 10]);
        final header = data.buffer.asByteData();
        expect(header.getUint32(16), header.getUint32(20));
        expect(selections, 1);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets('applying the photo ignores a pending automatic cutout', (
    tester,
  ) async {
    final photo = await _createTestPhoto(tester);
    final candidate = await _createTestPhoto(tester);
    final pending = Completer<String>();
    const channel = MethodChannel('valora/native');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    String? operationId;
    final cancelled = <Object?>[];
    final discarded = <Object?>[];
    messenger.setMockMethodCallHandler(channel, (call) async {
      switch (call.method) {
        case 'pickImage':
          return photo.uri.toString();
        case 'cutoutImageDetailed':
          operationId = call.arguments['operationId'] as String;
          return pending.future;
        case 'cancelNativeOperation':
          cancelled.add(call.arguments['operationId']);
          return true;
        case 'discardStickerCutout':
          discarded.add(call.arguments['operationId']);
          return true;
      }
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    final store = AppStore();
    store.settings = store.settings.copyWith(motionMode: MotionMode.off);
    final controller = TextEditingController(text: '📦');
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      _app(
        store,
        EditableIconPreview(controller: controller, onChanged: () {}),
      ),
    );

    await tester.tap(find.byType(EditableIconPreview));
    await tester.pumpAndSettle();
    await tester.tap(find.text(tr('sticker.chooseCover')));
    await tester.pumpAndSettle();
    await _tapAndWaitFor(
      tester,
      find.text(tr('media.openGallery')),
      find.text(tr('iconEditor.changePhoto')),
    );
    await tester.tap(
      find.widgetWithText(ChoiceChip, tr('iconEditor.original')),
    );
    await tester.pumpAndSettle();
    final auto = find.widgetWithText(ActionChip, tr('compose.aiSticker'));
    await tester.tap(auto);
    await tester.pump();
    expect(operationId, startsWith('sticker_'));
    expect(find.byType(LinearProgressIndicator), findsOneWidget);
    expect(find.text(tr('iconEditor.cutout')), findsNothing);

    await tester.tap(find.widgetWithText(FilledButton, tr('iconEditor.apply')));
    await tester.pumpAndSettle();
    expect(cancelled, [operationId]);
    expect(controller.text, photo.uri.toString());

    pending.complete(
      jsonEncode({
        'candidates': [
          {'uri': candidate.uri.toString()},
        ],
      }),
    );
    await tester.pumpAndSettle();
    expect(discarded, contains(operationId));
    expect(controller.text, photo.uri.toString());
    expect(photo.existsSync(), isTrue);
    expect(find.byType(EditableIconPreview), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

Future<void> _tapAndWaitFor(
  WidgetTester tester,
  Finder button,
  Finder expected,
) async {
  expect(button.hitTestable(), findsOneWidget);
  await tester.runAsync(() async {
    await tester.tap(button);
    final stopwatch = Stopwatch()..start();
    while (stopwatch.elapsed < const Duration(seconds: 5)) {
      await Future<void>.delayed(const Duration(milliseconds: 10));
      await tester.pump();
      if (expected.evaluate().isNotEmpty) return;
    }
  });
  await tester.pumpAndSettle();
  expect(expected, findsOneWidget);
}

Future<File> _createTestPhoto(
  WidgetTester tester, {
  int width = 8,
  int height = 4,
}) async {
  final directory = Directory.systemTemp.createTempSync('valora-icon-test-');
  addTearDown(() async {
    // A pending image decode may still hold a file handle on Windows.
    for (var attempt = 0; ; attempt++) {
      try {
        await directory.delete(recursive: true);
        return;
      } on FileSystemException catch (error) {
        if (error.osError?.errorCode != 32 || attempt >= 5) rethrow;
        await Future<void>.delayed(const Duration(milliseconds: 80));
      }
    }
  });
  final photo = File.fromUri(directory.uri.resolve('asset_fixture.png'));
  await tester.runAsync(() async {
    final recorder = ui.PictureRecorder();
    ui.Canvas(recorder).drawRect(
      Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()),
      ui.Paint()..color = const Color(0xFFFF0000),
    );
    final picture = recorder.endRecording();
    final image = await picture.toImage(width, height);
    final bytes = (await image.toByteData(format: ui.ImageByteFormat.png))!;
    await photo.writeAsBytes(bytes.buffer.asUint8List());
    image.dispose();
    picture.dispose();
  });
  return photo;
}

Widget _app(
  AppStore store,
  Widget child, {
  double textScale = 1,
  Brightness brightness = Brightness.dark,
  Locale locale = const Locale.fromSubtags(
    languageCode: 'zh',
    scriptCode: 'Hans',
  ),
}) {
  setActiveLocale(locale);
  return AppScope(
    store: store,
    child: MaterialApp(
      theme: buildAppTheme(brightness),
      locale: locale,
      supportedLocales: [locale],
      localizationsDelegates: const [
        AppLocalizationsDelegate(),
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(textScale)),
        child: child!,
      ),
      home: Scaffold(body: child),
    ),
  );
}
