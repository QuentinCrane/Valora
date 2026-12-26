import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:valora_assets/main.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const storageChannel = MethodChannel('valora/local_store');
  String persistedJson = '';
  late Completer<void> saveGate;

  setUp(() {
    setActiveLocale(
      const Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hant'),
    );
    persistedJson = '';
    saveGate = Completer<void>();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(storageChannel, (call) async {
          switch (call.method) {
            case 'saveJson':
              await saveGate.future;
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
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(storageChannel, null);
  });

  for (final glass in GlassEffectMode.values) {
    for (final page in [
      const ComposePage(initialTab: ComposeTab.asset),
      const AssetEditorPage(),
      const WishEditorPage(),
    ]) {
      testWidgets(
        '${page.runtimeType} keeps Save clear of fields with $glass',
        (tester) async {
          Future<void> pumpLayout() async {
            await tester.pump();
            await tester.pump(const Duration(milliseconds: 450));
          }

          final store = _testStore();
          store.settings = store.settings.copyWith(glassEffectMode: glass);
          tester.view.devicePixelRatio = 1;
          tester.view.physicalSize = const Size(320, 480);
          tester.view.viewPadding = const FakeViewPadding(top: 24, bottom: 24);
          tester.view.padding = const FakeViewPadding(top: 24, bottom: 24);
          addTearDown(tester.view.reset);
          await tester.pumpWidget(_harness(store, page));
          await pumpLayout();

          final form = find.byType(Form);
          final nameLabel = switch (page) {
            ComposePage() => tr('compose.assetNameHint'),
            AssetEditorPage() => tr('editor.assetName'),
            _ => tr('wish.name'),
          };
          final name = find.byWidgetPredicate(
            (widget) =>
                widget is TextField &&
                (widget.decoration?.hintText == nameLabel ||
                    widget.decoration?.labelText == nameLabel),
          );
          final scrollable = find
              .descendant(of: form, matching: find.byType(Scrollable))
              .first;
          final save = find.byType(ValoraGlassSaveContent);

          void expectDockAbove(double bottom) {
            expect(save.hitTestable(), findsOneWidget);
            expect(tester.getSize(save).height, greaterThanOrEqualTo(48));
            expect(
              tester.getBottomRight(scrollable).dy,
              lessThanOrEqualTo(tester.getTopLeft(save).dy),
            );
            expect(tester.getBottomRight(save).dy, lessThanOrEqualTo(bottom));
          }

          expectDockAbove(456);
          await tester.scrollUntilVisible(name, 130, scrollable: scrollable);
          await pumpLayout();
          await tester.enterText(name, 'Partial draft');
          final focus = tester
              .widget<EditableText>(
                find.descendant(of: name, matching: find.byType(EditableText)),
              )
              .focusNode;

          tester.view.viewInsets = const FakeViewPadding(bottom: 224);
          tester.view.padding = const FakeViewPadding(top: 24);
          await pumpLayout();
          expectDockAbove(256);
          expect(focus.hasFocus, isTrue);
          await tester.ensureVisible(name);
          await pumpLayout();
          expect(name.hitTestable(), findsOneWidget);
          expect(
            tester.widget<TextField>(name).controller!.text,
            'Partial draft',
          );

          tester.view.viewInsets = const FakeViewPadding();
          tester.view.padding = const FakeViewPadding(top: 24, bottom: 24);
          await pumpLayout();
          expectDockAbove(456);
          expect(tester.takeException(), isNull);
        },
      );
    }
  }

  testWidgets('editing an asset keeps fractional financial fields', (
    tester,
  ) async {
    final store = _testStore();
    final asset = Asset.fromMap({
      'id': 'fractional-asset',
      'name': 'Camera',
      'price': 98.5,
      'purchaseDate': '2025-01-01',
      'status': 'sold',
      'soldAt': '2025-01-02',
      'soldPrice': 17.35,
      'targetMode': 'daily',
      'targetDailyCost': .00000025,
    });
    store.assets.add(asset);
    await tester.pumpWidget(_harness(store, AssetEditorPage(initial: asset)));
    await tester.pumpAndSettle();
    final name = find.byType(TextFormField).first;
    await tester.ensureVisible(name);
    await tester.pumpAndSettle();
    await tester.enterText(name, 'Updated camera');
    await tester.tap(find.byType(ValoraGlassSaveContent));
    saveGate.complete();
    await tester.pumpAndSettle();

    final saved = store.assets.single;
    expect(saved.name, 'Updated camera');
    expect(saved.price, 98.5);
    expect(saved.soldPrice, 17.35);
    expect(saved.targetDailyCost, .00000025);
  });

  testWidgets('a late save cannot pop detail or hide the updated sticker', (
    tester,
  ) async {
    saveGate = Completer<void>();
    const native = MethodChannel('valora/native');
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(native, (_) async => null);
    addTearDown(() => messenger.setMockMethodCallHandler(native, null));
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(412, 850);
    addTearDown(tester.view.reset);
    final store = _testStore()
      ..viewMode = HomeViewMode.sticker
      ..assets.add(
        Asset.fromMap({
          'id': 'camera',
          'name': 'Camera',
          'iconValue': '📷',
          'price': 1200,
          'purchaseDateYmd': '2026-01-10',
        }),
      );
    await tester.pumpWidget(
      _harness(store, const Scaffold(body: AssetHomePage())),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byType(AssetStickerChip));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.edit_rounded).first);
    await tester.pumpAndSettle();
    final preview = tester.widget<EditableIconPreview>(
      find.byType(EditableIconPreview),
    );
    preview.controller.text = '🎥';
    preview.onChanged();
    await tester.pump();
    await tester.tap(find.byType(ValoraGlassSaveContent));
    await tester.pump();
    await tester.binding.handlePopRoute();
    await tester.pump(const Duration(milliseconds: 30));
    saveGate.complete();
    await tester.pumpAndSettle();
    expect(store.persistedRevision, store.persistenceRevision);
    expect(find.byType(AssetDetailPage), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byType(AssetStickerChip),
        matching: find.text('🎥'),
      ),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('editing a wish keeps its fractional budget', (tester) async {
    final store = _testStore();
    final wish = Wish.fromMap({
      'id': 'fractional-wish',
      'name': 'Lamp',
      'expectedPrice': 240.35,
    });
    store.wishes.add(wish);
    await tester.pumpWidget(_harness(store, WishEditorPage(initial: wish)));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).first, 'Updated lamp');
    await tester.tap(find.byType(ValoraGlassSaveContent));
    saveGate.complete();
    await tester.pumpAndSettle();

    expect(store.wishes.single.name, 'Updated lamp');
    expect(store.wishes.single.expectedPrice, 240.35);
  });

  testWidgets('asset editor double save creates one asset', (tester) async {
    final store = _testStore();
    await tester.pumpWidget(_harness(store, const AssetEditorPage()));
    await tester.pumpAndSettle();

    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'Camera');
    await tester.enterText(fields.at(1), '1200');
    await _selectCategory(tester);
    await _selectTag(tester);
    await _tapTwice(
      tester,
      find.byWidgetPredicate(
        (widget) =>
            widget is ValoraGlassSaveContent &&
            widget.label == tr('editor.addToAssets'),
      ),
    );
    saveGate.complete();
    await tester.pumpAndSettle();

    expect(store.assets, hasLength(1));
    expect(store.assets.single.name, 'Camera');
    expect(store.assets.single.categoryId, 'workspace');
    expect(store.assets.single.tagIds, ['desk-setup']);
  });

  testWidgets('quick-create asset form saves through the shared path', (
    tester,
  ) async {
    final store = _testStore();
    await tester.pumpWidget(
      _harness(store, const ComposePage(initialTab: ComposeTab.asset)),
    );
    await tester.pumpAndSettle();

    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'Desk');
    await tester.enterText(fields.at(1), '80');
    await _selectCategory(tester);
    await _selectTag(tester);
    await tester.tap(
      find.byWidgetPredicate(
        (widget) =>
            widget is ValoraGlassSaveContent &&
            widget.label == tr('common.save'),
      ),
    );
    saveGate.complete();
    await tester.pumpAndSettle();

    expect(store.assets, hasLength(1));
    expect(store.wishes, isEmpty);
    expect(store.assets.single.categoryId, 'workspace');
    expect(store.assets.single.tagIds, ['desk-setup']);
  });

  testWidgets(
    'switching record type preserves the shared draft and asset value mode',
    (tester) async {
      final store = _testStore();
      store.settings = store.settings.copyWith(motionMode: MotionMode.off);
      await tester.pumpWidget(
        _harness(
          store,
          const ComposePage(
            initialTab: ComposeTab.asset,
            initialName: 'Field camera',
            initialIcon: '📷',
          ),
        ),
      );
      await tester.pumpAndSettle();

      Future<void> tapVisible(Finder finder) async {
        await tester.ensureVisible(finder);
        await tester.pumpAndSettle();
        await tester.tap(finder);
        await tester.pumpAndSettle();
      }

      final icon = find.byType(EditableIconPreview);
      final assetPrice = find.descendant(
        of: find.widgetWithText(FormLine, tr('compose.price')),
        matching: find.byType(TextFormField),
      );
      await tester.ensureVisible(assetPrice);
      await tester.pumpAndSettle();
      await tester.enterText(assetPrice, '240');
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();

      final valueMode = find.widgetWithText(FormLine, tr('compose.valueMode'));
      await tapVisible(valueMode);
      await tapVisible(find.text(AssetValueMode.priceless.localizedLabel));
      expect(find.text('∞'), findsOneWidget);

      final wishTab = find.text(tr('compose.wish'));
      await tester.scrollUntilVisible(
        wishTab,
        -220,
        scrollable: find.byType(Scrollable).first,
      );
      await tapVisible(wishTab);
      expect(tester.widget<EditableIconPreview>(icon).controller.text, '📷');
      final wishPrice = find.descendant(
        of: find.widgetWithText(FormLine, tr('compose.expectedPrice')),
        matching: find.byType(TextFormField),
      );
      expect(tester.widget<TextFormField>(wishPrice).controller!.text, '240');
      expect(find.text('Field camera'), findsOneWidget);
      await tester.ensureVisible(wishPrice);
      await tester.pumpAndSettle();
      await tester.enterText(wishPrice, '260');
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();

      final assetTab = find.text(tr('compose.asset'));
      await tester.scrollUntilVisible(
        assetTab,
        -220,
        scrollable: find.byType(Scrollable).first,
      );
      await tapVisible(assetTab);
      expect(tester.widget<EditableIconPreview>(icon).controller.text, '📷');
      expect(find.text('∞'), findsOneWidget);

      await tapVisible(valueMode);
      await tapVisible(find.text(AssetValueMode.priced.localizedLabel));
      expect(tester.widget<TextFormField>(assetPrice).controller!.text, '260');
      expect(tester.takeException(), isNull);
    },
  );

  for (final (form, saveLabel) in [
    (const ComposePage(initialTab: ComposeTab.asset), 'common.save'),
    (const AssetEditorPage(), 'editor.addToAssets'),
  ]) {
    testWidgets('barcode import for $saveLabel uses the same marker once', (
      tester,
    ) async {
      saveGate = Completer<void>();
      const channel = MethodChannel('valora/native');
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      var scans = 0;
      messenger.setMockMethodCallHandler(channel, (call) async {
        if (call.method == 'scanBarcodeFromImage') {
          scans++;
          return '{"found":true,"displayValue":" ","rawValue":"AC-123"}';
        }
        if (call.method == 'syncReminders') return {'result': 'no_reminders'};
        return true;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
      final store = _testStore();
      store.settings = store.settings.copyWith(motionMode: MotionMode.off);
      await tester.pumpWidget(_harness(store, form));
      await tester.pumpAndSettle();

      final scan = find.text(tr('compose.scanBarcode'));
      for (var i = 0; i < 2; i++) {
        await tester.ensureVisible(scan);
        await tester.tap(scan);
        await tester.pumpAndSettle();
      }
      expect(scans, 2);

      final fields = find.byType(TextFormField);
      expect(
        tester.widget<TextFormField>(fields.at(0)).controller?.text,
        'AC-123',
      );
      await tester.enterText(fields.at(1), '90');
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();
      await tester.tap(
        find.byWidgetPredicate(
          (widget) =>
              widget is ValoraGlassSaveContent && widget.label == tr(saveLabel),
        ),
      );
      saveGate.complete();
      await tester.pumpAndSettle();
      expect(store.assets, hasLength(1));
      expect(
        store.assets.single.note,
        tlf('compose.barcodeNote', {'value': 'AC-123'}),
      );
      expect(store.assets.single.tagIds.map(store.tagName), [
        tr('editor.tagScanned'),
      ]);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('wish editor double save creates one wish', (tester) async {
    final store = _testStore();
    await tester.pumpWidget(_harness(store, const WishEditorPage()));
    await tester.pumpAndSettle();

    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'Lamp');
    await tester.enterText(fields.at(1), '60');
    await _selectCategory(tester);
    await _selectTag(tester);
    await _tapTwice(
      tester,
      find.byWidgetPredicate(
        (widget) =>
            widget is ValoraGlassSaveContent && widget.label == tr('wish.save'),
      ),
    );
    saveGate.complete();
    await tester.pumpAndSettle();

    expect(store.wishes, hasLength(1));
    expect(store.wishes.single.name, 'Lamp');
    expect(store.wishes.single.categoryId, 'workspace');
    expect(store.wishes.single.tagIds, ['desk-setup']);
  });

  testWidgets('a category created from a record is selected immediately', (
    tester,
  ) async {
    saveGate = Completer<void>();

    const channel = MethodChannel('valora/native');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'syncReminders') return {'result': 'no_reminders'};
      return true;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    final store = _testStore();
    await tester.pumpWidget(_harness(store, const WishEditorPage()));
    await tester.pumpAndSettle();
    final category = find.widgetWithText(FormLine, tr('compose.category'));
    await tester.ensureVisible(category);
    await tester.tap(category);
    await tester.pumpAndSettle();
    await tester.tap(find.text(tr('compose.smartNewCategory')));
    await tester.pumpAndSettle();
    final categoryName = find.byWidgetPredicate(
      (widget) =>
          widget is TextField &&
          widget.decoration?.labelText == tl('分类名称，例如 电子数码 / 学习办公 / 家居生活'),
    );
    await tester.enterText(categoryName, 'Workshop');
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
    final create = find.text(tl('创建并选中'));
    await tester.ensureVisible(create);
    await tester.pumpAndSettle();
    expect(create.hitTestable(), findsOneWidget);
    await tester.tap(create);
    saveGate.complete();
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pumpAndSettle();

    expect(
      store.categories.where((item) => item.name == 'Workshop'),
      hasLength(1),
    );
    expect(find.text(tr('compose.selectCategory')), findsNothing);
    expect(
      find.byType(WishEditorPage),
      findsOneWidget,
      reason: store.persistenceState.status.name,
    );
    expect(category, findsOneWidget);
    expect(
      find.text('Workshop'),
      findsOneWidget,
      reason: tester
          .widgetList<Text>(find.byType(Text))
          .map((w) => w.data)
          .join(' | '),
    );
    expect(
      find.descendant(of: category, matching: find.text('Workshop')),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('wish editor exposes existing addons for editing', (
    tester,
  ) async {
    final now = DateTime(2026, 8, 1);
    final store = _testStore()
      ..wishes.add(
        Wish(
          id: 'wish-with-addon',
          name: 'Camera',
          iconValue: '📷',
          expectedPrice: 1000,
          note: '',
          categoryId: null,
          tagIds: const [],
          archived: false,
          convertedAt: null,
          convertedAssetId: null,
          addons: [
            AddonItem(id: 'strap', name: 'Strap', price: 30, purchaseDate: now),
          ],
          createdAt: now,
          updatedAt: now,
        ),
      );

    await tester.pumpWidget(
      _harness(store, WishEditorPage(initial: store.wishes.single)),
    );
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.text('Strap'),
      180,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Strap'), findsOneWidget);
    expect(find.byIcon(Icons.drag_handle_rounded), findsOneWidget);
  });
}

AppStore _testStore() {
  return AppStore()
    ..settings = AppSettings(
      language: AppLanguageSetting.zhHant,
      glassEffectMode: GlassEffectMode.classic,
    )
    ..categories.add(
      const Category(
        id: 'workspace',
        name: 'Workspace',
        icon: '📚',
        color: '#7CC6F2',
        sortOrder: 0,
        createdAt: '2026-08-01',
        updatedAt: '2026-08-01',
      ),
    )
    ..tags.add(
      const Tag(
        id: 'desk-setup',
        name: 'Desk setup',
        color: '#7CC6F2',
        sortOrder: 0,
        createdAt: '2026-08-01',
        updatedAt: '2026-08-01',
      ),
    );
}

Future<void> _selectCategory(WidgetTester tester) async {
  final field = find.widgetWithText(FormLine, tr('compose.category'));
  final scrollable = find
      .descendant(of: find.byType(Form), matching: find.byType(Scrollable))
      .first;
  await tester.scrollUntilVisible(field, 160, scrollable: scrollable);
  await tester.pumpAndSettle();
  await tester.tap(field);
  await tester.pumpAndSettle();
  expect(find.text(tr('compose.selectCategory')), findsOneWidget);
  expect(find.text(tr('compose.smartNewCategory')), findsOneWidget);
  await tester.tap(find.widgetWithText(ListTile, 'Workspace'));
  await tester.pumpAndSettle();
  expect(find.text('Workspace'), findsOneWidget);
}

Future<void> _selectTag(WidgetTester tester) async {
  final field = find.widgetWithText(FormLine, tr('compose.tags'));
  final scrollable = find
      .descendant(of: find.byType(Form), matching: find.byType(Scrollable))
      .first;
  await tester.scrollUntilVisible(field, 160, scrollable: scrollable);
  await tester.pumpAndSettle();
  await tester.tap(field);
  await tester.pumpAndSettle();
  final tag = find.widgetWithText(FilterChip, 'Desk setup');
  await tester.ensureVisible(tag);
  await tester.tap(tag);
  await tester.pumpAndSettle();
  expect(tester.widget<FilterChip>(tag).selected, isTrue);
  final done = find.widgetWithText(FilledButton, tr('common.done'));
  await tester.ensureVisible(done);
  await tester.tap(done);
  await tester.pumpAndSettle();
  expect(find.text('Desk setup'), findsOneWidget);
}

Widget _harness(AppStore store, Widget child) {
  return AppScope(
    store: store,
    child: MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(Brightness.light),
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
      home: child,
    ),
  );
}

Future<void> _tapTwice(WidgetTester tester, Finder finder) async {
  expect(finder, findsOneWidget);
  await tester.tap(finder);
  await tester.tap(finder);
}
