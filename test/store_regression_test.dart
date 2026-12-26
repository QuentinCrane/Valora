import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:valora_assets/main.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const storageChannel = MethodChannel('valora/local_store');
  String persistedJson = '';

  setUp(() {
    persistedJson = '';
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
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(storageChannel, null);
  });

  test('asInt rounds decimals instead of removing the decimal separator', () {
    expect(asInt('1.5'), 2);
    expect(asInt('1,000'), 1000);
    expect(asInt('not a number', fallback: 7), 7);
    expect(parseUserDouble('¥ 1,234.5 元'), 1234.5);
    expect(parseUserDouble('12abc'), isNull);
  });

  test('numeric strings retain exponents and exact integer values', () {
    expect(asDouble('1e3'), 1000);
    expect(asDouble('-2.5E-2'), -0.025);
    expect(asInt('1e3'), 1000);
    expect(asInt('9007199254740993'), 9007199254740993);
    expect(asInt('1e999', fallback: 7), 7);
    expect(asInt('1e100', fallback: 7), 7);
  });

  test('out-of-range epoch values do not wrap or throw', () {
    expect(dateFromEpochDay(18014398509501984), isNull);
    expect(dateFromEpochDay(100000001), isNull);
    expect(parseOptionalPersistedDate('9223372036854775807'), isNull);
    expect(parseOptionalPersistedDateTime('9223372036854775807'), isNull);
  });

  test('impossible calendar dates and timestamps are not normalized', () {
    for (final text in ['2026-02-30', '20260230', '2026/13/01']) {
      expect(parseFlexibleDate(text), isNull, reason: text);
    }
    expect(parseOptionalPersistedDate('99991232'), isNull);
    expect(parseOptionalPersistedDateTime('2026-02-30T10:00:00Z'), isNull);
    expect(parseOptionalPersistedDateTime('2026-08-01T25:00:00Z'), isNull);
    expect(dateStorageText(parseFlexibleDate('2024-02-29')!), '2024-02-29');
    expect(dateStorageText(parseFlexibleDate('2026-8-1')!), '2026-08-01');
  });

  test('service duration counts calendar days across clock changes', () {
    expect(diffDaysInclusive(DateTime(2026, 3, 8), DateTime(2026, 3, 9)), 2);
    expect(diffDaysInclusive(DateTime(2026, 11, 1), DateTime(2026, 11, 2)), 2);
  });

  test('an out-of-range target date never wraps around the calendar', () {
    final asset = _asset(
      id: 'target',
      purchaseDate: DateTime(2026, 10, 31),
    ).copyWith(targetMode: TargetMode.custom, targetCustomDays: 3);
    expect(dateStorageText(asset.estimatedTargetDate!), '2026-11-02');
    expect(
      asset.copyWith(targetCustomDays: 9223372036854775807).estimatedTargetDate,
      isNull,
    );
  });

  test('an unrepresentable daily-cost target has no estimated duration', () {
    final asset = _asset(id: 'target', purchaseDate: DateTime(2026, 1, 1))
        .copyWith(
          price: 1e308,
          targetMode: TargetMode.daily,
          targetDailyCost: 0.01,
        );
    expect(asset.targetDays, isNull);
    expect(asset.estimatedTargetDate, isNull);
  });

  testWidgets('the cost chart handles an unrepresentable target date', (
    tester,
  ) async {
    final asset = _asset(id: 'target', purchaseDate: DateTime(2026, 1, 1))
        .copyWith(
          targetMode: TargetMode.custom,
          targetCustomDays: 9223372036854775807,
        );
    final store = AppStore()..assets.add(asset);
    await tester.pumpWidget(
      AppScope(
        store: store,
        child: MaterialApp(
          home: Scaffold(
            body: SizedBox(
              height: 200,
              child: DailyCostTrendChart(asset: asset),
            ),
          ),
        ),
      ),
    );
    expect(tester.takeException(), isNull);
  });

  test(
    'due-soon filtering counts calendar dates rather than elapsed hours',
    () {
      final now = DateTime.now();
      final store = AppStore()
        ..assets.addAll([
          _asset(id: 'today', purchaseDate: DateTime(2025, 1, 1)).copyWith(
            expiresAt: DateTime(now.year, now.month, now.day),
            remindBeforeDays: 0,
          ),
          _asset(id: 'tomorrow', purchaseDate: DateTime(2025, 1, 1)).copyWith(
            expiresAt: DateTime(now.year, now.month, now.day + 1),
            remindBeforeDays: 0,
          ),
        ]);
      expect(store.dueSoonAssets().map((asset) => asset.id), ['today']);
    },
  );

  test('asset value trend stays ordered and observes lifecycle dates', () {
    final store = AppStore();
    store.settings = store.settings.copyWith(includeRetiredInTotal: false);
    final today = dateOnly(DateTime.now());
    final purchaseDate = today.subtract(const Duration(days: 10));
    store.assets.add(
      _asset(
        id: 'retired',
        purchaseDate: purchaseDate,
        status: AssetStatus.retired,
        retiredAt: today.subtract(const Duration(days: 5)),
      ),
    );

    final points = store.assetValueTrend();
    final expectedOffsets = [0, 1, 3, 4, 6, 7, 9, 10];
    expect(
      points.map((point) => point.label),
      expectedOffsets.map((offset) {
        final date = purchaseDate.add(Duration(days: offset));
        return '${date.month}/${date.day}';
      }),
    );
    expect(points.first.value, 100);
    expect(points.last.value, 0);
  });

  test('deleting referenced records removes dangling relationships', () async {
    final store = AppStore();
    final now = DateTime.now();
    store.categories.add(
      Category(
        id: 'category',
        name: 'Category',
        icon: 'box',
        color: '#000000',
        sortOrder: 0,
        createdAt: now.toIso8601String(),
        updatedAt: now.toIso8601String(),
      ),
    );
    store.tags.add(
      Tag(
        id: 'tag',
        name: 'Tag',
        color: '#000000',
        sortOrder: 0,
        createdAt: now.toIso8601String(),
        updatedAt: now.toIso8601String(),
      ),
    );
    store.assets.add(
      _asset(
        id: 'asset',
        purchaseDate: now,
        categoryId: 'category',
        tagIds: const ['tag'],
      ),
    );
    store.wishes.add(
      Wish(
        id: 'wish',
        name: 'Wish',
        iconValue: 'star',
        expectedPrice: 100,
        note: '',
        categoryId: 'category',
        tagIds: const ['tag'],
        archived: true,
        convertedAt: now,
        convertedAssetId: 'asset',
        addons: const [],
        createdAt: now,
        updatedAt: now,
      ),
    );
    store.recoveryRecords.add(
      ValueRecoveryRecord(
        id: 'recovery',
        title: 'Recovery',
        assetIds: const ['asset'],
        amount: 25,
        date: now,
        note: '',
        createdAt: now,
        updatedAt: now,
      ),
    );

    await store.deleteCategory('category');
    await store.deleteTag('tag');
    await store.deleteAsset('asset');

    expect(store.wishes.single.categoryId, isNull);
    expect(store.wishes.single.tagIds, isEmpty);
    expect(store.wishes.single.archived, isFalse);
    expect(store.wishes.single.convertedAt, isNull);
    expect(store.wishes.single.convertedAssetId, isNull);
    expect(store.recoveryRecords, isEmpty);
  });
}

Asset _asset({
  required String id,
  required DateTime purchaseDate,
  String? categoryId,
  List<String> tagIds = const [],
  AssetStatus status = AssetStatus.serving,
  DateTime? retiredAt,
}) {
  return Asset(
    id: id,
    name: id,
    iconValue: 'box',
    price: 100,
    purchaseDate: purchaseDate,
    categoryId: categoryId,
    tagIds: tagIds,
    addons: const [],
    note: '',
    status: status,
    includeInTotal: true,
    includeInDailyCost: true,
    retiredAt: retiredAt,
    soldAt: null,
    soldPrice: null,
    targetMode: TargetMode.none,
    targetDailyCost: null,
    targetDate: null,
    targetCustomDays: null,
    expiresAt: null,
    remindBeforeDays: null,
    createdAt: purchaseDate,
    updatedAt: purchaseDate,
  );
}
