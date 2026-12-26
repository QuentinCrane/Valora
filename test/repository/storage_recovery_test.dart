import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:valora_assets/main.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('valora/local_store');

  String persistedJson = '';
  String? validatedJson;
  var saveCount = 0;
  var markValidatedCount = 0;
  var recoveryCount = 0;
  String? preservedBeforeRecovery;

  setUp(() {
    persistedJson = '';
    validatedJson = null;
    saveCount = 0;
    markValidatedCount = 0;
    recoveryCount = 0;
    preservedBeforeRecovery = null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          switch (call.method) {
            case 'loadJson':
              return {
                'status': persistedJson.trim().isEmpty ? 'empty' : 'success',
                'json': persistedJson,
                if (validatedJson != null) 'lastValidatedJson': validatedJson,
              };
            case 'saveJson':
              saveCount += 1;
              persistedJson =
                  (call.arguments as Map<Object?, Object?>)['json'] as String;
              return true;
            case 'markValidated':
              markValidatedCount += 1;
              validatedJson =
                  (call.arguments as Map<Object?, Object?>)['json'] as String;
              return true;
            case 'restoreValidatedSnapshot':
              recoveryCount += 1;
              final arguments = call.arguments as Map<Object?, Object?>;
              if (arguments['expectedJson'] != persistedJson ||
                  arguments['expectedValidatedJson'] != validatedJson)
                return false;
              preservedBeforeRecovery = persistedJson;
              persistedJson = validatedJson!;
              return true;
          }
          return null;
        });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  test('first install creates an empty validated snapshot', () async {
    final store = AppStore();

    final result = await store.load();

    expect(result.status, StorageLoadStatus.success);
    expect(store.storageLoadResult.status, StorageLoadStatus.success);
    expect(store.assets, isEmpty);
    expect(saveCount, 1);
    expect(markValidatedCount, 1);
    expect(store.lastValidatedSnapshot, isNotNull);
  });

  test('corrupted JSON enters recoverable mode without writing', () async {
    persistedJson = '{not valid json';
    validatedJson = '{"version":2,"assets":[]}';
    final store = AppStore();

    final result = await store.load();

    expect(result.status, StorageLoadStatus.recoverableFailure);
    expect(result.errorCode, 'storage_payload_invalid');
    expect(result.hasValidatedSnapshot, isTrue);
    expect(store.storageLoadResult.isFailure, isTrue);
    expect(store.assets, isEmpty);
    expect(saveCount, 0);
    expect(markValidatedCount, 0);
  });

  test(
    'a validated snapshot can recover corrupt local data after confirmation',
    () async {
      const broken = '{not valid json';
      persistedJson = broken;
      validatedJson = File('test/fixtures/persisted/v2.json')
          .readAsStringSync();
      final store = AppStore();
      expect((await store.load()).isFailure, isTrue);

      expect(
        await store.restoreValidatedSnapshot(),
        StorageRecoveryOutcome.success,
      );
      expect(preservedBeforeRecovery, broken);
      expect(persistedJson, validatedJson);
      expect((await store.load()).isFailure, isFalse);
      expect(store.assets, hasLength(2));
    },
  );

  test('a missing payload can recover from its validated snapshot', () async {
    validatedJson = File('test/fixtures/persisted/v2.json').readAsStringSync();
    final store = AppStore();
    expect((await store.load()).errorCode, 'storage_payload_missing');

    expect(
      await store.restoreValidatedSnapshot(),
      StorageRecoveryOutcome.success,
    );
    expect(preservedBeforeRecovery, '');
    expect((await store.load()).isFailure, isFalse);
    expect(store.assets, hasLength(2));
  });

  test('a whitespace-only payload is preserved and can be recovered', () async {
    persistedJson = '  \n';
    validatedJson = File('test/fixtures/persisted/v2.json').readAsStringSync();
    final store = AppStore();
    expect((await store.load()).errorCode, 'storage_payload_missing');

    expect(
      await store.restoreValidatedSnapshot(),
      StorageRecoveryOutcome.success,
    );
    expect(preservedBeforeRecovery, '  \n');
    expect((await store.load()).isFailure, isFalse);
  });

  test(
    'a stale recovery cannot overwrite a newer payload or snapshot',
    () async {
      for (final changeSnapshot in [false, true]) {
        persistedJson = '{broken';
        validatedJson = File('test/fixtures/persisted/v2.json')
            .readAsStringSync();
        final store = AppStore();
        await store.load();
        if (changeSnapshot) {
          validatedJson = '{"version":2,"assets":[]}';
        } else {
          persistedJson = '{newer data';
        }
        final currentPayload = persistedJson;
        final currentSnapshot = validatedJson;

        expect(
          await store.restoreValidatedSnapshot(),
          StorageRecoveryOutcome.dataChanged,
        );
        expect(persistedJson, currentPayload);
        expect(validatedJson, currentSnapshot);
        expect(preservedBeforeRecovery, isNull);
      }
    },
  );

  test('an invalid snapshot is rejected without attempting a write', () async {
    persistedJson = '{broken';
    validatedJson = '{also broken';
    final store = AppStore();
    await store.load();

    expect(
      await store.restoreValidatedSnapshot(),
      StorageRecoveryOutcome.invalidSnapshot,
    );
    expect(persistedJson, '{broken');
    expect(recoveryCount, 0);
  });

  test('a native recovery error leaves the page in recovery mode', () async {
    persistedJson = '{broken';
    validatedJson = File('test/fixtures/persisted/v2.json').readAsStringSync();
    final store = AppStore();
    await store.load();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          if (call.method == 'restoreValidatedSnapshot') {
            throw PlatformException(code: 'storage_recovery_failed');
          }
          fail('Recovery should only request the native atomic operation');
        });

    expect(
      await store.restoreValidatedSnapshot(),
      StorageRecoveryOutcome.failed,
    );
    expect(store.isStorageReadOnly, isTrue);
    expect(persistedJson, '{broken');
  });

  test('SQLite read exceptions enter fatal mode without writing', () async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          if (call.method == 'loadJson') {
            throw PlatformException(
              code: 'storage_read_failed',
              message: 'database is unavailable',
            );
          }
          fail('No write should be attempted after a storage read failure');
        });
    final store = AppStore();

    final result = await store.load();

    expect(result.status, StorageLoadStatus.fatalFailure);
    expect(result.errorCode, 'storage_read_failed');
    expect(store.isStorageReadOnly, isTrue);
    expect(saveCount, 0);
    expect(markValidatedCount, 0);
  });

  test('missing storage channel enters fatal mode without writing', () async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          if (call.method == 'loadJson') {
            throw MissingPluginException('storage channel unavailable');
          }
          fail('No write should be attempted after a channel failure');
        });
    final store = AppStore();

    final result = await store.load();

    expect(result.status, StorageLoadStatus.fatalFailure);
    expect(result.errorCode, 'storage_channel_unavailable');
    expect(store.isStorageReadOnly, isTrue);
    expect(saveCount, 0);
    expect(markValidatedCount, 0);
  });

  test(
    'local boot repairs dangling references without replacing records',
    () async {
      final data = Map<String, dynamic>.from(
        jsonDecode(File('test/fixtures/persisted/v2.json').readAsStringSync()),
      );
      final firstAsset = (data['assets'] as List).first as Map;
      firstAsset['categoryId'] = 'missing-category';
      firstAsset['tagIds'] = <Object?>['missing-tag'];
      persistedJson = jsonEncode(data);

      final store = AppStore();
      final result = await store.load();

      expect(result.status, StorageLoadStatus.success);
      expect(store.assets, hasLength(2));
      expect(store.assets.first.categoryId, isNull);
      expect(store.assets.first.tagIds, isEmpty);
      expect(store.storageLoadResult.isFailure, isFalse);
    },
  );
}
