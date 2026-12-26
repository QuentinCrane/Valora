import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:valora_assets/main.dart';

void main() {
  const addon = AddonItem(
    id: 'bag',
    name: 'Camera bag',
    price: 25,
    iconValue: '🎒',
  );
  final camera = Asset.fromMap({
    'id': 'camera',
    'name': 'Camera',
    'price': 500,
    'purchaseDateYmd': '2025-01-01',
    'addons': [addon.toMap()],
  });

  test('add-on icon survives copying, export and legacy imports', () {
    final copy = addon.copyWith(price: 45);
    expect(copy.iconValue, '🎒');
    expect(
      AddonItem.fromMap(copy.toMap()..remove('iconValue')).iconValue,
      '🧩',
    );
    final store = AppStore()..assets.add(camera);
    final restored = AppStore()..importMap(store.exportMap());
    expect(restored.assets.single.addons.single.iconValue, '🎒');
    expect(restored.assets.single.addonFolderSize, AddonFolderSize.standard);
    for (final size in AddonFolderSize.values) {
      final asset = camera.copyWith(addonFolderSize: size);
      expect(
        Asset.fromMap(asset.toMap()).copyWith(name: 'A').addonFolderSize,
        size,
      );
    }
    expect(restored.getTotalAssetValue(), 525);
    store.dispose();
    restored.dispose();
  });

  Future<AppStore> home(
    WidgetTester tester,
    HomeViewMode mode, {
    Asset? asset,
    MotionMode motion = MotionMode.off,
  }) async {
    tester.view.physicalSize = const Size(428, 880);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final store = AppStore()
      ..settings = AppSettings(motionMode: motion)
      ..assets.add(asset ?? camera)
      ..viewMode = mode;
    addTearDown(store.dispose);
    await tester.pumpWidget(
      AppScope(
        store: store,
        child: MaterialApp(
          theme: buildAppTheme(Brightness.light),
          home: const Scaffold(body: AssetHomePage()),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return store;
  }

  void mockStorage(WidgetTester tester) {
    const storage = MethodChannel('valora/local_store');
    final messenger = tester.binding.defaultBinaryMessenger;
    const native = MethodChannel('valora/native');
    messenger.setMockMethodCallHandler(native, (_) async => null);
    addTearDown(() => messenger.setMockMethodCallHandler(native, null));
    var saved = '';
    messenger.setMockMethodCallHandler(storage, (call) async {
      if (call.method == 'saveJson') saved = call.arguments['json'] as String;
      if (call.method == 'loadJson') return saved;
      return true;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(storage, null));
  }

  testWidgets('gift and custom status preserve the folder and accounting', (
    tester,
  ) async {
    mockStorage(tester);
    final store = await home(tester, HomeViewMode.grid);
    await tester.tap(find.text(camera.name));
    await tester.pumpAndSettle();
    Future<void> tapLabel(String key) async {
      final target = find.text(tr(key)).last;
      await tester.ensureVisible(target);
      await tester.pumpAndSettle();
      await tester.tap(target);
      await tester.pumpAndSettle();
    }

    await tapLabel('AssetStatus.gifted');
    await tapLabel('common.done');
    final gift = store.assets.single;
    expect(gift.status, AssetStatus.gifted);
    expect(gift.retiredAt, isNotNull);
    expect(gift.soldPrice, isNull);
    expect(store.getSoldRecoveredValue(), 0);
    expect(store.getTotalAssetValue(), 0);
    await tapLabel('status.custom');
    await tester.enterText(find.byType(TextField).last, '借出测试');
    await tapLabel('status.active');
    await tapLabel('common.done');
    store.setStatusFilter('custom:借出测试');
    final restored = Asset.fromMap(store.filteredAssets.single.toMap());
    expect(restored.statusLabel, '借出测试');
    expect(restored.retiredAt, isNull);
    expect(restored.addons.single.id, addon.id);
    expect(store.getTotalAssetValue(), 525);
    await store.markAssetServing(camera.id);
    await tester.pumpAndSettle();
    expect(store.statusFilter, 'all');
  });
  final toggle = find.byKey(const ValueKey('addon-folder-camera'));
  testWidgets('folder edits update the same child without a second asset', (
    tester,
  ) async {
    mockStorage(tester);
    final store = await home(tester, HomeViewMode.sticker);
    await tester.tap(toggle);
    await tester.pumpAndSettle();
    await tester.tap(find.text(addon.name));
    await tester.pumpAndSettle();
    expect(find.byType(AssetDetailPage), findsOneWidget);
    expect(find.byIcon(Icons.delete_outline_rounded), findsNothing);
    await tester.tap(find.byIcon(Icons.edit_rounded).first);
    await tester.pumpAndSettle();
    expect(find.byType(AssetEditorPage), findsOneWidget);
    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'Case');
    await tester.enterText(fields.at(1), '55');
    await tester.tap(find.byType(EditableIconPreview));
    await tester.pumpAndSettle();
    expect(find.text(tr('iconEditor.apply')), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    final icon = tester.widget<EditableIconPreview>(
      find.byType(EditableIconPreview),
    );
    expect(icon.controller.text, addon.iconValue);
    icon.controller.text = '👜';
    icon.onChanged();
    await tester.pump();
    await tester.tap(find.byType(ValoraGlassSaveContent));
    await tester.pumpAndSettle();
    expect(store.assets.single.id, camera.id);
    expect(store.assets.single.addons.single.name, 'Case');
    expect(store.assets.single.addons.single.iconValue, '👜');
    expect(store.assets.single.addons.single.purchaseDate, isNull);
    expect(store.getTotalAssetValue(), 555);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Case'), findsOneWidget);
    expect(find.text(addon.name), findsNothing);
    expect(await store.updateAddon('gone', addon), isFalse);
  });

  testWidgets('overview amount hint disappears automatically', (tester) async {
    await home(tester, HomeViewMode.grid);
    for (final label in ['home.totalAssets', 'home.avgDailyCost']) {
      await tester.tap(find.text(tr(label)).first);
      await tester.pumpAndSettle();
      expect(find.byType(SnackBar), findsOneWidget);
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();
      expect(find.byType(SnackBar), findsNothing);
    }
  });
  testWidgets('the add-on editor saves its icon on the existing item', (
    tester,
  ) async {
    await home(tester, HomeViewMode.grid);
    final result = showAddonEditorDialog(
      tester.element(find.byType(AssetHomePage)),
      parentDate: camera.purchaseDate,
      existing: addon,
    );
    await tester.pumpAndSettle();
    final preview = tester.widget<EditableIconPreview>(
      find.byType(EditableIconPreview),
    );
    expect(preview.controller.text, addon.iconValue);
    preview.controller.text = '🎧';
    preview.onChanged();
    await tester.pumpAndSettle();
    await tester.tap(find.byType(FilledButton).last);
    await tester.pumpAndSettle();
    final item = (await result)!.item!;
    expect(item.id, addon.id);
    expect(item.iconValue, '🎧');
  });

  testWidgets(
    'folder sizes use different icon grids without growing the asset',
    (tester) async {
      final items = List.generate(
        6,
        (i) => AddonItem(id: 'part-$i', name: 'Item $i', price: 100),
      );
      for (final size in AddonFolderSize.values) {
        await home(
          tester,
          HomeViewMode.grid,
          asset: camera.copyWith(addons: items, addonFolderSize: size),
        );
        final card = find.byType(AssetGridCard);
        final before = tester.getRect(card);
        expect(before.height, closeTo(188, .001));
        expect(find.text('Item 0'), findsNothing);
        await tester.tap(toggle);
        await tester.pumpAndSettle();
        expect(find.text('Item 5'), findsOneWidget);
        expect(tester.getRect(card), before);
        final row = tester.getCenter(find.text('Item 0')).dy;
        expect(
          tester.getCenter(find.text('Item 2')).dy,
          size == AddonFolderSize.standard ? greaterThan(row) : equals(row),
        );
        expect(find.byType(AssetDetailPage), findsNothing);
        await tester.pumpWidget(const SizedBox.shrink());
      }
    },
  );

  for (final mode in HomeViewMode.values) {
    testWidgets('add-on arrow stays inside its parent in $mode', (
      tester,
    ) async {
      final store = await home(tester, mode);
      final card = find.byType(switch (mode) {
        HomeViewMode.grid => AssetGridCard,
        HomeViewMode.list => AssetListTileCard,
        HomeViewMode.sticker => AssetStickerChip,
      });
      final bounds = tester.getRect(card);
      expect(bounds.contains(tester.getCenter(toggle)), isTrue);
      expect(find.text(addon.name), findsNothing);
      await tester.tap(toggle);
      await tester.pumpAndSettle();
      expect(find.text(addon.name), findsOneWidget);
      expect(tester.getRect(card), bounds);
      expect(store.assets, hasLength(1));
      expect(store.getTotalAssetValue(), 525);
      await tester.tapAt(const Offset(5, 5));
      await tester.pumpAndSettle();
      expect(find.text(addon.name), findsNothing);
      store.setQuery('bag');
      await tester.pumpAndSettle();
      expect(store.filteredAssets.single.id, camera.id);
      expect(find.text(addon.name), findsNothing);
      await tester.tap(toggle);
      await tester.pumpAndSettle();
      expect(find.text(addon.name), findsOneWidget);
    });
  }

  testWidgets(
    'glass panel grows from its own button and stays anchored above IME',
    (tester) async {
      await home(tester, HomeViewMode.grid, motion: MotionMode.full);
      final panel = find.byKey(const ValueKey('home.floatingPanel'));
      Rect reveal() => tester
          .widget<ClipRRect>(panel)
          .clipper!
          .getClip(tester.getSize(panel))
          .outerRect
          .shift(tester.getTopLeft(panel));
      for (final icon in [Icons.search_rounded, Icons.tune_rounded]) {
        final button = find.byIcon(icon).first;
        final center = tester.getCenter(button);
        await tester.tap(button);
        await tester.pump();
        final start = reveal();
        expect((start.center - center).distance, lessThan(1));
        await tester.pump(const Duration(milliseconds: 60));
        expect(
          reveal().width,
          inExclusiveRange(start.width, tester.getSize(panel).width),
        );
        await tester.pumpAndSettle();
        final end = reveal();
        expect(end, tester.getRect(panel));
        tester.view.viewInsets = const FakeViewPadding(bottom: 435);
        await tester.pump();
        expect(reveal().top, end.top);
        tester.view.resetViewInsets();
        await tester.binding.handlePopRoute();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 230));
        expect(reveal().width, lessThan(end.width));
        await tester.pumpAndSettle();
      }
    },
  );

  testWidgets('search and filter float over home and dismiss independently', (
    tester,
  ) async {
    final store = await home(tester, HomeViewMode.grid);
    for (final icon in [Icons.search_rounded, Icons.tune_rounded]) {
      await tester.tap(find.byIcon(icon).first);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('home.floatingPanel')), findsOneWidget);
      expect(find.byType(AssetGridCard), findsOneWidget);
      if (icon == Icons.search_rounded) {
        await tester.enterText(find.byType(TextField), 'draft');
        await tester.tapAt(const Offset(20, 800));
        expect(store.query, isEmpty);
      } else {
        await tester.tap(find.byType(SwitchListTile).first);
        await tester.pumpAndSettle();
        expect(store.taggedOnly, isTrue);
        await tester.binding.handlePopRoute();
      }
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('home.floatingPanel')), findsNothing);
    }
  });
}
