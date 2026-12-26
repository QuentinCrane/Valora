import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:valora_assets/main.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const storageChannel = MethodChannel('valora/local_store');
  String persistedJson = '';
  Completer<void>? saveStarted;
  Completer<void>? saveGate;
  bool failNextWrite = false;
  bool failCredentialClear = false;
  bool sawProvisionalResetWrite = false;

  setUp(() {
    persistedJson = '';
    saveStarted = null;
    saveGate = null;
    failNextWrite = false;
    failCredentialClear = false;
    sawProvisionalResetWrite = false;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(storageChannel, (call) async {
          switch (call.method) {
            case 'saveJson':
              if ((call.arguments
                      as Map<Object?, Object?>)['provisionalReminderReset'] ==
                  true) {
                sawProvisionalResetWrite = true;
              }
              final shouldFail = failNextWrite;
              failNextWrite = false;
              final gate = saveGate;
              if (gate != null) {
                saveGate = null;
                saveStarted?.complete();
                await gate.future;
              }
              if (shouldFail)
                throw PlatformException(code: 'storage_write_failed');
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
            case 'clearCredentials':
              if (failCredentialClear) {
                throw PlatformException(code: 'credentials_clear_failed');
              }
              return true;
            case 'saveCredentials':
              return true;
          }
          return null;
        });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(storageChannel, null);
  });

  test('reset durably requests notification history cleanup', () async {
    const native = MethodChannel('valora/native');
    final finishes = <Map<String, dynamic>>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(native, (call) async {
          if (call.method == 'finishReminderReset') {
            finishes.add(Map<String, dynamic>.from(call.arguments as Map));
          }
          return {
            'status': 'success',
            'data': {'ok': true, 'result': 'disabled'},
          };
        });
    addTearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(native, null),
    );
    final store = AppStore()..assets.add(_asset(DateTime(2026, 8, 13)));
    await store.clearAllAndSeed();

    final cleared = jsonDecode(persistedJson) as Map;
    expect(cleared['_clearReminderBatches'], startsWith('reset_'));
    expect(sawProvisionalResetWrite, isTrue);
    expect(finishes, hasLength(1));
    expect(finishes.single['committed'], isTrue);
    expect(finishes.single['resetId'], cleared['_clearReminderBatches']);
    expect(cleared['assets'], isEmpty);
    expect(cleared['reminders'], isEmpty);
    expect((cleared['settings'] as Map)['reminderEnabled'], isFalse);
    expect(store.exportMap().containsKey('_clearReminderBatches'), isFalse);
    final reloaded = AppStore();
    expect((await reloaded.load()).status, StorageLoadStatus.success);
    expect(reloaded.assets, isEmpty);
    expect(
      (jsonDecode(persistedJson) as Map)['_clearReminderBatches'],
      cleared['_clearReminderBatches'],
    );
  });

  test(
    'failed reset restores data before releasing reminder cleanup',
    () async {
      const native = MethodChannel('valora/native');
      final finishes = <Map<String, dynamic>>[];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(native, (call) async {
            if (call.method == 'finishReminderReset') {
              final arguments = Map<String, dynamic>.from(
                call.arguments as Map,
              );
              finishes.add(arguments);
              final current = jsonDecode(persistedJson) as Map;
              expect(current.containsKey('_clearReminderBatches'), isFalse);
              expect((current['assets'] as List).single['id'], 'asset');
            }
            return {
              'status': 'success',
              'data': {'ok': true, 'result': 'disabled'},
            };
          });
      addTearDown(
        () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(native, null),
      );
      final store = AppStore()
        ..assets.add(_asset(DateTime(2026, 8, 13)))
        ..settings = const AppSettings(
          cloudSync: CloudSyncSettings(username: 'user', password: 'password'),
        );
      failCredentialClear = true;

      await expectLater(store.clearAllAndSeed(), throwsStateError);

      expect(sawProvisionalResetWrite, isTrue);
      expect(finishes, hasLength(1));
      expect(finishes.single['committed'], isFalse);
      expect(store.assets.single.id, 'asset');
    },
  );

  test(
    'local restore preserves a snapshot deleted during its pre-restore save',
    () async {
      final snapshot = SnapshotRecord(
        id: 'old-snapshot',
        label: 'Old',
        payload: AppStore().exportJson(includeSnapshots: false),
        createdAt: DateTime.utc(2026, 1, 1),
      );
      final store = AppStore()..snapshots.add(snapshot);
      final incoming = AppStore()..snapshots.add(snapshot);
      saveStarted = Completer<void>();
      saveGate = Completer<void>();
      final gate = saveGate!;

      final restoring = store.restoreFromJsonResult(
        incoming.exportJson(),
        createPreRestoreSnapshot: true,
      );
      await saveStarted!.future;
      final deleting = store.deleteSnapshot(snapshot.id);
      gate.complete();

      expect(await restoring, RestoreOutcome.dataChanged);
      await deleting;
      expect(store.snapshots.any((item) => item.id == snapshot.id), isFalse);
      expect(
        ((jsonDecode(persistedJson) as Map)['snapshots'] as List).any(
          (item) => (item as Map)['id'] == snapshot.id,
        ),
        isFalse,
      );
    },
  );

  test(
    'reset preserves a snapshot created while its pre-reset save is pending',
    () async {
      final store = AppStore()..assets.add(_asset(DateTime(2026, 8, 13)));
      saveStarted = Completer<void>();
      saveGate = Completer<void>();
      final gate = saveGate!;

      final resetting = store.clearAllAndSeedWithUndo();
      final rejected = expectLater(resetting, throwsStateError);
      await saveStarted!.future;
      final creating = store.createSnapshot('Created during reset');
      gate.complete();

      await rejected;
      await creating;
      expect(store.assets.single.id, 'asset');
      expect(
        store.snapshots.any((item) => item.label == 'Created during reset'),
        isTrue,
      );
      final persisted = jsonDecode(persistedJson) as Map;
      expect((persisted['assets'] as List).single['id'], 'asset');
      expect(
        (persisted['snapshots'] as List).any(
          (item) => (item as Map)['label'] == 'Created during reset',
        ),
        isTrue,
      );
    },
  );

  test(
    'asset delete undo restores every linked relationship exactly',
    () async {
      final store = AppStore();
      final now = DateTime(2026, 8, 13);
      store.categories.add(_category(now));
      store.tags.add(_tag(now));
      store.assets.add(_asset(now));
      store.wishes.add(
        Wish(
          id: 'wish',
          name: 'Converted wish',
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
          title: 'Resale',
          assetIds: const ['asset'],
          amount: 20,
          date: now,
          note: '',
          createdAt: now,
          updatedAt: now,
        ),
      );
      final before = store.exportJson();

      expect(store.assetDeleteImpact('asset').affectedWishes, 1);
      expect(store.assetDeleteImpact('asset').affectedRecoveryRecords, 1);
      expect(await store.deleteAssetWithUndo('asset'), isTrue);
      expect(store.assets, isEmpty);
      expect(store.wishes.single.convertedAssetId, isNull);
      expect(store.recoveryRecords, isEmpty);
      expect(store.canUndo, isTrue);

      expect(await store.undoLastAction(), isTrue);
      expect(store.exportJson(), before);
      expect(store.wishes.single.convertedAssetId, 'asset');
      expect(store.wishes.single.archived, isTrue);
      expect(store.recoveryRecords.single.assetIds, ['asset']);
      expect(store.canUndo, isFalse);
      expect(await store.undoLastAction(), isFalse);
    },
  );

  test('undoing a deletion keeps the current home view', () async {
    final store = AppStore()
      ..categories.add(_category(DateTime(2026, 8, 12)))
      ..tags.add(_tag(DateTime(2026, 8, 12)))
      ..assets.add(_asset(DateTime(2026, 8, 12)));
    store.viewMode = HomeViewMode.list;

    expect(await store.deleteAssetWithUndo('asset'), isTrue);
    expect(await store.undoLastAction(), isTrue);

    expect(store.viewMode, HomeViewMode.list);
    expect(store.assets.single.id, 'asset');
  });

  test('repeated destructive requests commit only once', () async {
    final store = AppStore()..assets.add(_asset(DateTime(2026, 8, 13)));
    final results = await Future.wait([
      store.deleteAssetWithUndo('asset'),
      store.deleteAssetWithUndo('asset'),
    ]);

    expect(results.where((value) => value), hasLength(1));
    expect(store.assets, isEmpty);
  });

  test('a concurrent edit cannot be erased by a stale delete undo', () async {
    final store = AppStore()
      ..categories.add(_category(DateTime(2026, 8, 12)))
      ..tags.add(_tag(DateTime(2026, 8, 12)))
      ..assets.add(_asset(DateTime(2026, 8, 12)));
    saveStarted = Completer<void>();
    saveGate = Completer<void>();
    final gate = saveGate!;

    final deleting = store.deleteAssetWithUndo('asset');
    await saveStarted!.future;
    final editing = store.updateSettings(
      store.settings.copyWith(currencyUnit: 'GBP'),
    );
    gate.complete();
    expect(await deleting, isTrue);
    await editing;

    expect(store.canUndo, isFalse);
    expect(await store.undoLastAction(), isFalse);
    expect(store.settings.currencyUnit, 'GBP');
    expect(store.assets, isEmpty);
  });

  test('an edit invalidates undo before its pending save completes', () async {
    final store = AppStore()
      ..categories.add(_category(DateTime(2026, 8, 12)))
      ..tags.add(_tag(DateTime(2026, 8, 12)))
      ..assets.add(_asset(DateTime(2026, 8, 12)));
    expect(await store.deleteAssetWithUndo('asset'), isTrue);
    expect(store.canUndo, isTrue);
    saveStarted = Completer<void>();
    saveGate = Completer<void>();
    final gate = saveGate!;

    final editing = store.updateSettings(
      store.settings.copyWith(currencyUnit: 'GBP'),
    );
    await saveStarted!.future;
    final undoing = store.undoLastAction();
    await Future<void>.delayed(Duration.zero);
    gate.complete();

    expect(await undoing, isFalse);
    await editing;
    expect(store.settings.currencyUnit, 'GBP');
    expect(store.assets, isEmpty);
    final reloaded = AppStore();
    expect((await reloaded.load()).isFailure, isFalse);
    expect(reloaded.settings.currencyUnit, 'GBP');
    expect(reloaded.assets, isEmpty);
  });

  test(
    'failed undo keeps a concurrent edit and the completed deletion',
    () async {
      final store = AppStore()
        ..categories.add(_category(DateTime(2026, 8, 12)))
        ..tags.add(_tag(DateTime(2026, 8, 12)))
        ..assets.add(_asset(DateTime(2026, 8, 12)));
      expect(await store.deleteAssetWithUndo('asset'), isTrue);
      saveStarted = Completer<void>();
      saveGate = Completer<void>();
      final gate = saveGate!;
      failNextWrite = true;

      final undoing = store.undoLastAction();
      await saveStarted!.future;
      final editing = store.updateSettings(
        store.settings.copyWith(currencyUnit: 'GBP'),
      );
      gate.complete();

      expect(await undoing, isFalse);
      await editing;
      expect(store.settings.currencyUnit, 'GBP');
      expect(store.assets, isEmpty);
      final reloaded = AppStore();
      expect((await reloaded.load()).isFailure, isFalse);
      expect(reloaded.settings.currencyUnit, 'GBP');
      expect(reloaded.assets, isEmpty);
    },
  );

  test('an edit cancels an undo whose proposed data was saved', () async {
    final store = AppStore()
      ..categories.add(_category(DateTime(2026, 8, 12)))
      ..tags.add(_tag(DateTime(2026, 8, 12)))
      ..assets.add(_asset(DateTime(2026, 8, 12)));
    expect(await store.deleteAssetWithUndo('asset'), isTrue);
    saveStarted = Completer<void>();
    saveGate = Completer<void>();
    final gate = saveGate!;

    final undoing = store.undoLastAction();
    await saveStarted!.future;
    expect(store.assets, isEmpty);
    final editing = store.updateSettings(
      store.settings.copyWith(currencyUnit: 'GBP'),
    );
    gate.complete();

    expect(await undoing, isFalse);
    await editing;
    expect(store.settings.currencyUnit, 'GBP');
    expect(store.assets, isEmpty);
    final reloaded = AppStore();
    expect((await reloaded.load()).isFailure, isFalse);
    expect(reloaded.settings.currencyUnit, 'GBP');
    expect(reloaded.assets, isEmpty);
  });

  test(
    'restore creates a pre-restore snapshot and preserves snapshot history',
    () async {
      final store = AppStore()
        ..categories.add(_category(DateTime(2026, 8, 12)))
        ..tags.add(_tag(DateTime(2026, 8, 12)))
        ..assets.add(_asset(DateTime(2026, 8, 12)));
      final incoming = AppStore()
        ..categories.add(_category(DateTime(2026, 8, 13)))
        ..tags.add(_tag(DateTime(2026, 8, 13)))
        ..assets.add(_asset(DateTime(2026, 8, 13), id: 'incoming'));
      incoming.settings = incoming.settings.copyWith(
        defaultHomeViewMode: HomeViewMode.list,
      );

      final restored = await store.restoreFromJson(
        incoming.exportJson(includeSnapshots: false),
        createPreRestoreSnapshot: true,
      );

      expect(restored, isTrue);
      expect(store.assets.single.id, 'incoming');
      expect(store.viewMode, HomeViewMode.list);
      expect(store.snapshots, hasLength(1));
      expect(store.snapshotPreview(store.snapshots.single).isValid, isTrue);
      expect(store.snapshotPreview(store.snapshots.single).assets, 1);
    },
  );

  test('restoring settings updates the native sticker engine', () async {
    const native = MethodChannel('valora/native');
    Map<Object?, Object?>? config;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(native, (call) async {
          if (call.method == 'setStickerEngineConfig') {
            config = call.arguments as Map<Object?, Object?>;
          }
          return null;
        });
    addTearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(native, null),
    );
    final incoming = AppStore();
    incoming.settings = incoming.settings.copyWith(
      stickerEngineMode: StickerEngineMode.quality,
      keepStickerCandidates: true,
    );
    final store = AppStore();

    expect(await store.restoreFromJson(incoming.exportJson()), isTrue);

    expect(config?['mode'], 'quality');
    expect(config?['keepCandidates'], isTrue);

    expect(await store.clearAllAndSeedWithUndo(), isTrue);
    expect(config?['mode'], const AppSettings().stickerEngineMode.name);
    expect(
      config?['keepCandidates'],
      const AppSettings().keepStickerCandidates,
    );
    expect(await store.undoLastAction(), isTrue);
    expect(config?['mode'], 'quality');
    expect(config?['keepCandidates'], isTrue);
  });

  test('snapshots survive reload after the last asset is deleted', () async {
    final store = AppStore()
      ..categories.add(_category(DateTime(2026, 8, 12)))
      ..tags.add(_tag(DateTime(2026, 8, 12)))
      ..assets.add(_asset(DateTime(2026, 8, 12)));
    await store.createSnapshot('Before deletion');
    await store.deleteAsset('asset');

    final reloaded = AppStore();
    expect((await reloaded.load()).status, StorageLoadStatus.success);
    expect(reloaded.assets, isEmpty);
    expect(reloaded.snapshots.single.label, 'Before deletion');
    expect(await reloaded.restoreSnapshot(reloaded.snapshots.single), isTrue);
    expect(reloaded.assets.single.id, 'asset');
  });

  test(
    'full backup restore retains both histories and the recovery snapshot',
    () async {
      final store = AppStore()
        ..categories.add(_category(DateTime(2026, 8, 12)))
        ..tags.add(_tag(DateTime(2026, 8, 12)))
        ..assets.add(_asset(DateTime(2026, 8, 12)));
      await store.createSnapshot('Local history');
      final incoming = AppStore()
        ..categories.add(_category(DateTime(2026, 8, 13)))
        ..tags.add(_tag(DateTime(2026, 8, 13)))
        ..assets.add(_asset(DateTime(2026, 8, 13), id: 'incoming'));
      await incoming.createSnapshot('Imported history');

      expect(
        await store.restoreFromJson(
          incoming.exportJson(),
          createPreRestoreSnapshot: true,
          preRestoreLabel: 'Before restore',
        ),
        isTrue,
      );
      expect(store.assets.single.id, 'incoming');
      expect(
        store.snapshots.map((s) => s.label),
        containsAll(['Local history', 'Imported history', 'Before restore']),
      );

      final reloaded = AppStore();
      expect((await reloaded.load()).status, StorageLoadStatus.success);
      final recovery = reloaded.snapshots.singleWhere(
        (s) => s.label == 'Before restore',
      );
      expect(await reloaded.restoreSnapshot(recovery), isTrue);
      expect(reloaded.assets.single.id, 'asset');
    },
  );

  test(
    'a pre-restore snapshot does not enqueue an upload of old data',
    () async {
      const native = MethodChannel('valora/native');
      var uploadRequests = 0;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(native, (call) async {
            if (call.method == 'enqueueCloudBackup') uploadRequests++;
            return null;
          });
      addTearDown(
        () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(native, null),
      );
      final store = AppStore();
      store.settings = store.settings.copyWith(
        cloudSync: const CloudSyncSettings(
          provider: CloudSyncProvider.webdav,
          serverUrl: 'https://example.com/dav/',
          autoUploadOnSave: true,
        ),
      );

      expect(
        await store.restoreFromJson(
          AppStore().exportJson(),
          createPreRestoreSnapshot: true,
        ),
        isTrue,
      );
      expect(uploadRequests, 0);
    },
  );

  test(
    'restore does not overwrite edits made while its snapshot is saving',
    () async {
      final store = AppStore()
        ..categories.add(_category(DateTime(2026, 8, 12)))
        ..tags.add(_tag(DateTime(2026, 8, 12)))
        ..assets.add(_asset(DateTime(2026, 8, 12)));
      final incoming = AppStore();
      saveStarted = Completer<void>();
      saveGate = Completer<void>();
      final gate = saveGate!;

      final restoring = store.restoreFromJson(
        incoming.exportJson(),
        createPreRestoreSnapshot: true,
      );
      await saveStarted!.future;
      store.settings = store.settings.copyWith(currencyUnit: 'USD');
      gate.complete();

      expect(await restoring, isFalse);
      expect(store.settings.currencyUnit, 'USD');
      expect(store.assets.single.id, 'asset');
    },
  );

  test('failed restore keeps an edit made while its data is saving', () async {
    final store = AppStore()
      ..categories.add(_category(DateTime(2026, 8, 12)))
      ..tags.add(_tag(DateTime(2026, 8, 12)))
      ..assets.add(_asset(DateTime(2026, 8, 12)));
    final incoming = AppStore();
    incoming.settings = incoming.settings.copyWith(currencyUnit: 'USD');
    saveStarted = Completer<void>();
    saveGate = Completer<void>();
    final gate = saveGate!;
    failNextWrite = true;

    final restoring = store.restoreFromJson(incoming.exportJson());
    await saveStarted!.future;
    expect(store.assets.single.id, 'asset');
    final editing = store.updateSettings(
      store.settings.copyWith(currencyUnit: 'GBP'),
    );
    gate.complete();

    expect(await restoring, isFalse);
    await editing;
    expect(store.settings.currencyUnit, 'GBP');
    expect(store.assets.single.id, 'asset');
    final reloaded = AppStore();
    expect((await reloaded.load()).isFailure, isFalse);
    expect(reloaded.settings.currencyUnit, 'GBP');
    expect(reloaded.assets.single.id, 'asset');
  });

  test('a later edit wins when the proposed restore was saved', () async {
    final store = AppStore()
      ..categories.add(_category(DateTime(2026, 8, 12)))
      ..tags.add(_tag(DateTime(2026, 8, 12)))
      ..assets.add(_asset(DateTime(2026, 8, 12)));
    final incoming = AppStore();
    incoming.settings = incoming.settings.copyWith(currencyUnit: 'USD');
    saveStarted = Completer<void>();
    saveGate = Completer<void>();
    final gate = saveGate!;

    final restoring = store.restoreFromJson(incoming.exportJson());
    await saveStarted!.future;
    final editing = store.updateSettings(
      store.settings.copyWith(currencyUnit: 'GBP'),
    );
    gate.complete();

    expect(await restoring, isFalse);
    await editing;
    expect(store.settings.currencyUnit, 'GBP');
    expect(store.assets.single.id, 'asset');
    final reloaded = AppStore();
    expect((await reloaded.load()).isFailure, isFalse);
    expect(reloaded.settings.currencyUnit, 'GBP');
    expect(reloaded.assets.single.id, 'asset');
  });

  test('failed reset keeps an edit made while the reset is saving', () async {
    final store = AppStore()
      ..categories.add(_category(DateTime(2026, 8, 12)))
      ..tags.add(_tag(DateTime(2026, 8, 12)))
      ..assets.add(_asset(DateTime(2026, 8, 12)));
    saveStarted = Completer<void>();
    saveGate = Completer<void>();
    final gate = saveGate!;
    failNextWrite = true;

    final resetResult = expectLater(store.clearAllAndSeed(), throwsStateError);
    await saveStarted!.future;
    final editing = store.updateSettings(
      store.settings.copyWith(currencyUnit: 'GBP'),
    );
    gate.complete();

    await resetResult;
    await editing;
    expect(store.settings.currencyUnit, 'GBP');
    expect(store.assets.single.id, 'asset');
    final reloaded = AppStore();
    expect((await reloaded.load()).isFailure, isFalse);
    expect(reloaded.settings.currencyUnit, 'GBP');
    expect(reloaded.assets.single.id, 'asset');
  });

  test('a later edit cancels a reset even when its data was saved', () async {
    final store = AppStore()
      ..categories.add(_category(DateTime(2026, 8, 12)))
      ..tags.add(_tag(DateTime(2026, 8, 12)))
      ..assets.add(_asset(DateTime(2026, 8, 12)));
    saveStarted = Completer<void>();
    saveGate = Completer<void>();
    final gate = saveGate!;

    final resetResult = expectLater(store.clearAllAndSeed(), throwsStateError);
    await saveStarted!.future;
    expect(store.assets.single.id, 'asset');
    final editing = store.updateSettings(
      store.settings.copyWith(currencyUnit: 'GBP'),
    );
    gate.complete();

    await resetResult;
    await editing;
    expect(store.settings.currencyUnit, 'GBP');
    expect(store.assets.single.id, 'asset');
    final reloaded = AppStore();
    expect((await reloaded.load()).isFailure, isFalse);
    expect(reloaded.settings.currencyUnit, 'GBP');
    expect(reloaded.assets.single.id, 'asset');
  });

  test('an edit during the pre-reset snapshot cancels the reset', () async {
    final store = AppStore()
      ..categories.add(_category(DateTime(2026, 8, 12)))
      ..tags.add(_tag(DateTime(2026, 8, 12)))
      ..assets.add(_asset(DateTime(2026, 8, 12)));
    saveStarted = Completer<void>();
    saveGate = Completer<void>();
    final gate = saveGate!;

    final resetting = expectLater(
      store.clearAllAndSeedWithUndo(),
      throwsStateError,
    );
    await saveStarted!.future;
    final editing = store.updateSettings(
      store.settings.copyWith(currencyUnit: 'GBP'),
    );
    gate.complete();

    await resetting;
    await editing;
    expect(store.settings.currencyUnit, 'GBP');
    expect(store.assets.single.id, 'asset');
    final reloaded = AppStore();
    expect((await reloaded.load()).isFailure, isFalse);
    expect(reloaded.settings.currencyUnit, 'GBP');
    expect(reloaded.assets.single.id, 'asset');
  });

  test('an edit after reset does not leave a stale reset undo', () async {
    const native = MethodChannel('valora/native');
    final scheduling = Completer<void>();
    final gate = Completer<void>();
    var calls = 0;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(native, (call) async {
          if (call.method == 'syncReminders') {
            calls++;
            if (calls == 2) {
              scheduling.complete();
              await gate.future;
            }
            return {
              'status': 'success',
              'data': {'result': 'scheduled'},
            };
          }
          return null;
        });
    addTearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(native, null),
    );
    final store = AppStore()
      ..categories.add(_category(DateTime(2026, 8, 12)))
      ..tags.add(_tag(DateTime(2026, 8, 12)))
      ..assets.add(_asset(DateTime(2026, 8, 12)));

    final resetting = store.clearAllAndSeedWithUndo();
    await scheduling.future;
    await store.updateSettings(store.settings.copyWith(currencyUnit: 'GBP'));
    gate.complete();

    expect(await resetting, isTrue);
    expect(store.canUndo, isFalse);
    expect(store.settings.currencyUnit, 'GBP');
    expect(store.assets, isEmpty);
  });
}

Category _category(DateTime now) => Category(
  id: 'category',
  name: 'Category',
  icon: 'box',
  color: '#000000',
  sortOrder: 0,
  createdAt: dateTimeStorageText(now),
  updatedAt: dateTimeStorageText(now),
);

Tag _tag(DateTime now) => Tag(
  id: 'tag',
  name: 'Tag',
  color: '#000000',
  sortOrder: 0,
  createdAt: dateTimeStorageText(now),
  updatedAt: dateTimeStorageText(now),
);

Asset _asset(DateTime purchaseDate, {String id = 'asset'}) => Asset(
  id: id,
  name: id,
  iconValue: 'box',
  price: 100,
  purchaseDate: purchaseDate,
  categoryId: 'category',
  tagIds: const ['tag'],
  addons: const [],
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
  createdAt: purchaseDate,
  updatedAt: purchaseDate,
);
