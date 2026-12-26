import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:valora_assets/main.dart';

Asset _largeAsset(String id, {bool withAddon = false}) {
  final date = DateTime(2026, 1, 1);
  return Asset(
    id: id,
    name: id,
    iconValue: 'box',
    price: 1e308,
    purchaseDate: date,
    categoryId: null,
    tagIds: const [],
    addons: withAddon
        ? [
            AddonItem(
              id: 'addon',
              name: 'addon',
              price: 1e308,
              purchaseDate: date,
            ),
          ]
        : const [],
    note: '',
    status: AssetStatus.serving,
    includeInTotal: true,
    includeInDailyCost: true,
    retiredAt: null,
    soldAt: null,
    soldPrice: null,
    targetMode: TargetMode.none,
    targetDailyCost: null,
    targetDate: null,
    targetCustomDays: null,
    expiresAt: null,
    remindBeforeDays: null,
    createdAt: date,
    updatedAt: date,
  );
}

void main() {
  testWidgets('overflowing aggregate values do not crash the dashboard', (
    tester,
  ) async {
    final original = AppStore()
      ..assets.addAll([_largeAsset('a'), _largeAsset('b')]);
    final raw = original.exportJson();
    final store = AppStore()
      ..importMap(Map<String, dynamic>.from(jsonDecode(raw)));
    expect(store.assets.map((asset) => asset.price), [1e308, 1e308]);
    expect(store.getTotalAssetValue().isInfinite, isTrue);
    await tester.pumpWidget(
      AppScope(
        store: store,
        child: MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: LifecycleDashboardCard(store: store),
            ),
          ),
        ),
      ),
    );
    expect(tester.takeException(), isNull);
    expect(find.text(tr('common.valueOutOfRange')), findsWidgets);
    expect((jsonDecode(store.exportJson())['assets'] as List).length, 2);
  });

  testWidgets('charts explain when their inputs cannot be represented', (
    tester,
  ) async {
    final asset = _largeAsset('large', withAddon: true);
    final store = AppStore()..assets.add(asset);
    await tester.pumpWidget(
      AppScope(
        store: store,
        child: MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: Column(
                children: [
                  const SizedBox(
                    height: 120,
                    child: ValueTrendChart(
                      points: [
                        AssetTrendPoint(label: 'a', value: double.infinity),
                      ],
                    ),
                  ),
                  const SizedBox(
                    height: 120,
                    child: PieChartLite(values: [double.infinity]),
                  ),
                  const SizedBox(
                    height: 120,
                    child: BarChartLite(values: [double.infinity]),
                  ),
                  SizedBox(
                    height: 120,
                    child: DailyCostTrendChart(asset: asset),
                  ),
                  SizedBox(
                    height: 120,
                    child: ValueQuadrantChart(
                      assets: [asset],
                      settings: store.settings,
                    ),
                  ),
                  const TargetProgressBar(ratio: double.nan, label: 'target'),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    expect(tester.takeException(), isNull);
    expect(find.text(tr('common.valueOutOfRange')), findsWidgets);
  });

  test('finite currency and large data are not silently capped', () {
    expect(
      money(double.infinity, const AppSettings()),
      tr('common.valueOutOfRange'),
    );
    expect(
      money(double.nan, const AppSettings()),
      tr('common.valueOutOfRange'),
    );
    expect(money(42, const AppSettings()), contains('42'));
    expect(money(1e308, const AppSettings()), '¥1e+308');
    expect(_largeAsset('large').price, 1e308);
  });

  test('a representable average survives an overflowing intermediate sum', () {
    final today = DateTime.now();
    final store = AppStore()
      ..assets.addAll([
        _largeAsset('a').copyWith(purchaseDate: today),
        _largeAsset('b').copyWith(purchaseDate: today),
      ]);
    expect(store.getAverageDailyCost(), 1e308);
    expect(store.dailyCostTrend().single.value, 1e308);
  });

  testWidgets('a rolling amount recovers immediately from an overflow', (
    tester,
  ) async {
    Widget display(double amount) => MaterialApp(
      home: Scaffold(
        body: RollingMoney(
          value: amount,
          settings: const AppSettings(),
          style: const TextStyle(),
        ),
      ),
    );
    await tester.pumpWidget(display(double.infinity));
    expect(find.text(tr('common.valueOutOfRange')), findsOneWidget);
    await tester.pumpWidget(display(42));
    await tester.pump(const Duration(milliseconds: 40));
    expect(find.text(money(42, const AppSettings())), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('category shares remain accurate when their sum overflows', (
    tester,
  ) async {
    final store = AppStore()
      ..assets.addAll([
        _largeAsset('a').copyWith(categoryId: 'first'),
        _largeAsset('b').copyWith(categoryId: 'second'),
      ]);
    await tester.pumpWidget(
      AppScope(
        store: store,
        child: MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) {
                return TextButton(
                  onPressed: () =>
                      showCategoryDistributionDetail(context, store),
                  child: const Text('Open categories'),
                );
              },
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open categories'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.textContaining('50.0%'), findsNWidgets(2));
  });

  testWidgets('finite pie values are scaled without overflowing their sum', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: SizedBox(
            height: 150,
            width: 150,
            child: PieChartLite(values: [1e308, 1e308]),
          ),
        ),
      ),
    );
    expect(tester.takeException(), isNull);
    expect(find.byType(CustomPaint), findsWidgets);
    expect(find.text(tr('common.valueOutOfRange')), findsNothing);
  });

  testWidgets('an overflowing category remains readable on a narrow phone', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final store = AppStore()
      ..assets.addAll([_largeAsset('a'), _largeAsset('b')]);
    await tester.pumpWidget(
      AppScope(
        store: store,
        child: MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) {
                return TextButton(
                  onPressed: () =>
                      showCategoryDistributionDetail(context, store),
                  child: const Text('Open categories'),
                );
              },
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open categories'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.textContaining(tr('common.valueOutOfRange')), findsWidgets);
  });
}
