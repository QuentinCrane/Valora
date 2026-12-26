import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:valora_assets/main.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Map<String, dynamic> fixture(String name) {
    final file = File('test/fixtures/persisted/$name.json');
    return Map<String, dynamic>.from(jsonDecode(file.readAsStringSync()));
  }

  void expectDataError(Map<String, dynamic> data, String code) {
    try {
      migratePersistedMap(data);
      fail('Expected PersistedDataException($code)');
    } on PersistedDataException catch (error) {
      expect(error.code, code);
    }
  }

  test('v1 fixture migrates and remains readable', () {
    final store = AppStore();

    store.importMap(fixture('v1'));

    expect(store.assets, isEmpty);
    final exported = store.exportMap();
    expect(exported['storageSchemaVersion'], kCurrentStorageSchemaVersion);
    expect(exported['exportSchemaVersion'], kCurrentExportSchemaVersion);
    expect(exported['appVersion'], kValoraAppVersion);
  });

  test('backup metadata reports the version declared by the app', () {
    final pubspec = File('pubspec.yaml').readAsStringSync();
    final declared = RegExp(
      r'^version:\s*(\S+)\s*$',
      multiLine: true,
    ).firstMatch(pubspec)!.group(1);
    expect(AppStore().exportMap()['appVersion'], declared);
  });

  test('v2 fixture migrates and preserves same-day audit order', () {
    final store = AppStore();

    store.importMap(fixture('v2'));

    expect(store.assets, hasLength(2));
    expect(
      store.assets[1].updatedAt.isAfter(store.assets[0].updatedAt),
      isTrue,
    );
    final migrated = migratePersistedMap(fixture('v2'));
    final firstAsset = (migrated['assets'] as List).first as Map;
    expect((firstAsset['updatedAt'] as String).endsWith('Z'), isTrue);
    expect(firstAsset['purchaseDate'], '2026-08-01');
  });

  test('migrating the same fixture twice is idempotent', () {
    final once = migratePersistedMap(fixture('v2'));
    final twice = migratePersistedMap(once);

    expect(jsonEncode(twice), jsonEncode(once));
  });

  test('future schema is rejected before it can replace current data', () {
    final store = AppStore();
    final before = jsonEncode(store.exportMap());

    expectDataError(fixture('future'), 'data_future_schema');
    expect(jsonEncode(store.exportMap()), before);
  });

  test('non-finite numeric values are rejected before data is imported', () {
    final overflow = jsonDecode('1e999');
    final invalidAsset = fixture('v2');
    ((invalidAsset['assets'] as List).first as Map)['price'] = overflow;
    expectDataError(invalidAsset, 'data_invalid_number');

    final invalidSchema = fixture('v2');
    invalidSchema['storageSchemaVersion'] = overflow;
    expectDataError(invalidSchema, 'data_invalid_number');

    final invalidNested = fixture('v2');
    ((invalidNested['assets'] as List).first as Map)['addons'] = [
      {'id': 'addon', 'name': 'Broken amount', 'price': overflow},
    ];
    expectDataError(invalidNested, 'data_invalid_number');
  });

  test('legacy numeric strings preserve scientific notation', () {
    final data = fixture('v2');
    ((data['assets'] as List).first as Map)['price'] = '1e3';
    final store = AppStore()..importMap(data);

    expect(store.assets.first.price, 1000);
    expect(((store.exportMap()['assets'] as List).first as Map)['price'], 1000);
  });

  test(
    'overflowing numeric strings in persisted amount fields are rejected',
    () {
      for (final field in [
        'price',
        'soldPrice',
        'targetDailyCost',
        'targetCustomDays',
        'remindBeforeDays',
      ]) {
        final data = fixture('v2');
        ((data['assets'] as List).first as Map)[field] = '1e999';
        expectDataError(data, 'data_invalid_number');
      }
      for (final field in [
        'decimalPlaces',
        'liquidGlassSoftness',
        'homeMetaFontScale',
      ]) {
        final data = fixture('v2');
        (data['settings'] as Map)[field] = '-1e999';
        expectDataError(data, 'data_invalid_number');
      }
      final addon = fixture('v2');
      ((addon['assets'] as List).first as Map)['addons'] = [
        {'id': 'addon', 'price': '1e999'},
      ];
      expectDataError(addon, 'data_invalid_number');

      final wish = fixture('v2');
      (wish['wishes'] as List).add({'id': 'wish', 'expectedPrice': '1e999'});
      expectDataError(wish, 'data_invalid_number');

      final recovery = fixture('v2');
      (recovery['recoveryRecords'] as List).add({
        'id': 'recovery',
        'amount': '1e999',
        'assetIds': ['asset_morning'],
      });
      expectDataError(recovery, 'data_invalid_number');
    },
  );

  test(
    'out-of-range integer fields are rejected instead of being saturated',
    () {
      final asset = fixture('v2');
      ((asset['assets'] as List).first as Map)['targetCustomDays'] = '1e100';
      expectDataError(asset, 'data_invalid_number');
      final category = fixture('v2');
      ((category['categories'] as List).first as Map)['sortOrder'] =
          '9223372036854775808';
      expectDataError(category, 'data_invalid_number');
    },
  );

  test('epoch day fallback is validated without discarding a valid date', () {
    final validDate = fixture('v2');
    ((validDate['assets'] as List).first as Map)['purchaseDateEpochDay'] =
        100000001;
    final store = AppStore()..importMap(validDate);
    expect(dateStorageText(store.assets.first.purchaseDate), '2026-08-01');

    final invalidFallback = fixture('v2');
    final asset = (invalidFallback['assets'] as List).first as Map;
    asset.remove('purchaseDate');
    asset['purchaseDateEpochDay'] = 18014398509501984;
    expectDataError(invalidFallback, 'data_invalid_date');

    final validFallback = fixture('v2');
    final legacyAsset = (validFallback['assets'] as List).first as Map;
    legacyAsset.remove('purchaseDate');
    legacyAsset['purchaseDateEpochDay'] = dateEpochDay(DateTime(2026, 8, 1));
    expect(
      dateStorageText(
        (AppStore()..importMap(validFallback)).assets.first.purchaseDate,
      ),
      '2026-08-01',
    );

    final invalidAddon = fixture('v2');
    ((invalidAddon['assets'] as List).first as Map)['addons'] = [
      {'id': 'addon', 'purchaseDateEpochDay': 18014398509501984},
    ];
    expectDataError(invalidAddon, 'data_invalid_date');
  });

  test('an invalid nested date cannot override a valid purchase date', () {
    final invalid = fixture('v2');
    ((invalid['assets'] as List).first as Map)['addons'] = [
      {
        'id': 'addon',
        'purchaseDate': '2026-08-01',
        'purchaseDateYmd': 'not a date',
      },
    ];
    expectDataError(invalid, 'data_invalid_date');
  });

  test(
    'impossible dates and timestamps fail before migration changes them',
    () {
      final invalidDate = fixture('v2');
      ((invalidDate['assets'] as List).first as Map)['purchaseDate'] =
          '2026-02-30';
      expectDataError(invalidDate, 'data_invalid_date');

      final invalidTimestamp = fixture('v2');
      ((invalidTimestamp['assets'] as List).first as Map)['createdAt'] =
          '2026-08-01T25:00:00Z';
      expectDataError(invalidTimestamp, 'data_invalid_timestamp');
    },
  );

  test('number-like text in notes is retained as text', () {
    final data = fixture('v2');
    ((data['assets'] as List).first as Map)['note'] = '1e999';
    final store = AppStore()..importMap(data);
    expect(store.assets.first.note, '1e999');
  });

  test(
    'loading an overflowing number retains the previous recovery snapshot',
    () async {
      const channel = MethodChannel('valora/local_store');
      final valid = File('test/fixtures/persisted/v2.json').readAsStringSync();
      final invalid = valid.replaceFirst('"price": 1000', '"price": 1e999');
      var markedValidated = false;
      var wroteData = false;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
            switch (call.method) {
              case 'loadJson':
                return {
                  'status': 'success',
                  'json': invalid,
                  'lastValidatedJson': valid,
                };
              case 'markValidated':
                markedValidated = true;
                return true;
              case 'saveJson':
                wroteData = true;
                return true;
            }
            return null;
          });
      addTearDown(
        () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, null),
      );
      final store = AppStore();

      final result = await store.load();

      expect(result.isFailure, isTrue);
      expect(result.errorCode, 'data_invalid_number');
      expect(result.lastValidatedPayload, valid);
      expect(store.assets, isEmpty);
      expect(markedValidated, isFalse);
      expect(wroteData, isFalse);
    },
  );

  test(
    'duplicate primary keys, dangling references, and unknown enums fail',
    () {
      final duplicate = fixture('v2');
      (duplicate['tags'] as List).add((duplicate['tags'] as List).first);
      expectDataError(duplicate, 'data_duplicate_primary_key');

      final dangling = fixture('v2');
      ((dangling['assets'] as List).first as Map)['categoryId'] = 'missing';
      expectDataError(dangling, 'data_invalid_reference');

      final unknownEnum = fixture('v2');
      ((unknownEnum['assets'] as List).first as Map)['status'] = 'lost';
      expectDataError(unknownEnum, 'data_invalid_enum');
    },
  );

  test('local boot repair preserves records while dropping dangling links', () {
    final legacy = fixture('v2');
    final assets = legacy['assets'] as List;
    final firstAsset = assets.first as Map;
    firstAsset['categoryId'] = 'missing-category';
    firstAsset['tagIds'] = <Object?>['missing-tag'];
    (legacy['wishes'] as List).add({
      'id': 'wish_desk',
      'name': 'Desk',
      'expectedPrice': 80,
      'categoryId': 'missing-category',
      'tagIds': <Object?>['missing-tag'],
      'addons': <Object?>[],
      'note': '',
      'archived': false,
      'convertedAssetId': 'missing-asset',
      'createdAt': '2026-08-01T09:00:00',
      'updatedAt': '2026-08-01T09:00:00',
    });
    (legacy['recoveryRecords'] as List).add({
      'id': 'recovery_missing',
      'amount': 20,
      'date': '2026-08-02',
      'assetIds': <Object?>['missing-asset'],
      'note': '',
      'createdAt': '2026-08-02T09:00:00',
      'updatedAt': '2026-08-02T09:00:00',
    });

    final store = AppStore();
    store.importMap(legacy, repairDanglingReferences: true);

    expect(store.assets, hasLength(2));
    expect(store.assets.first.categoryId, isNull);
    expect(store.assets.first.tagIds, isEmpty);
    expect(store.wishes, hasLength(1));
    expect(store.wishes.single.categoryId, isNull);
    expect(store.wishes.single.tagIds, isEmpty);
    expect(store.wishes.single.convertedAssetId, isNull);
    expect(store.recoveryRecords, hasLength(1));
    expect(store.recoveryRecords.single.assetIds, isEmpty);
    expect(() => migratePersistedMap(store.exportMap()), returnsNormally);
  });
}
