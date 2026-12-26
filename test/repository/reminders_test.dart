import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:valora_assets/main.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('derives unique expiry reminders and persists their trigger time', () {
    // 触发时间必须落在未来，否则 store 会把提醒标记为已过期（enabled=false）。
    final today = DateTime.now();
    final expiry = DateTime(
      today.year,
      today.month,
      today.day,
    ).add(const Duration(days: 30));
    final triggerDay = DateTime(
      expiry.year,
      expiry.month,
      expiry.day,
    ).subtract(const Duration(days: 7));
    final store = AppStore()
      ..settings = const AppSettings(reminderEnabled: true)
      ..assets.addAll([
        _asset('asset-a', 'Camera A', expiry),
        _asset('asset-b', 'Camera B', expiry),
      ]);

    final reminders = (store.exportMap()['reminders'] as List)
        .cast<Map<String, dynamic>>();

    expect(reminders, hasLength(2));
    expect(reminders.map((item) => item['id']).toSet(), {
      'asset:asset-a:expiry',
      'asset:asset-b:expiry',
    });
    expect(reminders.every((item) => item['enabled'] == true), isTrue);
    expect(
      reminders.every((item) => item['triggerDate'] == isoDateText(triggerDay)),
      isTrue,
    );
    final expectedTrigger = dateTimeStorageText(
      DateTime(triggerDay.year, triggerDay.month, triggerDay.day, 9),
    );
    expect(
      reminders.every((item) => item['triggerAt'] == expectedTrigger),
      isTrue,
    );
  });

  test('disabling reminders keeps records but prevents scheduling', () {
    final store = AppStore()
      ..settings = const AppSettings(reminderEnabled: false)
      ..assets.add(_asset('asset-a', 'Camera A', DateTime(2026, 9, 10)));

    final reminders = (store.exportMap()['reminders'] as List)
        .cast<Map<String, dynamic>>();

    expect(reminders, hasLength(1));
    expect(reminders.single['enabled'], isFalse);
  });

  test('reminder records round-trip and disappear with the source asset', () {
    final original = AppStore()
      ..settings = const AppSettings(reminderEnabled: true)
      ..assets.add(_asset('asset-a', 'Camera A', DateTime(2026, 9, 10)));
    final exported = original.exportMap();

    final restored = AppStore()..importMap(exported);
    expect(restored.reminders, hasLength(1));
    expect(restored.exportMap()['reminders'], hasLength(1));

    restored.assets.clear();
    expect(restored.exportMap()['reminders'], isEmpty);
  });

  test('reminders use calendar days and local 9 AM across offset changes', () {
    for (final pair in [
      (DateTime(2026, 3, 9), DateTime(2026, 3, 8)),
      (DateTime(2026, 11, 2), DateTime(2026, 11, 1)),
    ]) {
      final store = AppStore()
        ..assets.add(
          _asset('asset-a', 'Camera A', pair.$1).copyWith(
            remindBeforeDays: 1,
            targetMode: TargetMode.date,
            targetDate: pair.$2,
          ),
        );
      final reminders = (store.exportMap()['reminders'] as List)
          .cast<Map<String, dynamic>>();

      expect(reminders, hasLength(2));
      for (final reminder in reminders) {
        expect(reminder['triggerDate'], isoDateText(pair.$2));
        final local = DateTime.parse(reminder['triggerAt'] as String).toLocal();
        expect(local.year, pair.$2.year);
        expect(local.month, pair.$2.month);
        expect(local.day, pair.$2.day);
        expect(local.hour, 9);
      }
    }
  });

  test('an unrepresentable lead time cannot create a wrapped reminder', () {
    for (final days in [1000000, 9223372036854775807]) {
      final asset = _asset(
        'asset-a',
        'Camera A',
        DateTime(2027, 1, 1),
      ).copyWith(remindBeforeDays: days);
      final store = AppStore()..assets.add(asset);

      final saved = store.exportMap();
      expect(saved['reminders'], isEmpty);
      expect(store.assets.single.remindBeforeDays, days);
      expect(() => AppStore().importMap(saved), returnsNormally);
    }
  });

  test('invalid reminder lead times are rejected before saving', () async {
    final store = AppStore();
    final asset = _asset('asset-a', 'Camera A', DateTime(2027, 1, 1));
    for (final days in [-1, 1000000, 200000000]) {
      await expectLater(
        store.upsertAsset(asset.copyWith(remindBeforeDays: days)),
        throwsA(
          isA<DomainValidationException>().having(
            (error) => error.firstIssue.key,
            'message key',
            'validation.reminderDaysInvalid',
          ),
        ),
      );
      expect(store.assets, isEmpty);
    }
  });

  for (final hadEmptyList in [false, true]) {
    test(
      'loading older data with ${hadEmptyList ? 'stale' : 'missing'} reminders '
      'saves derived reminders before native scheduling',
      () async {
        const storageChannel = MethodChannel('valora/local_store');
        const nativeChannel = MethodChannel('valora/native');
        final messenger =
            TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
        final expiry = DateTime.now().add(const Duration(days: 30));
        final oldData = AppStore()
          ..settings = const AppSettings(reminderEnabled: true)
          ..assets.add(_asset('asset-a', 'Camera A', expiry));
        final payload = oldData.exportMap();
        if (hadEmptyList) {
          payload['reminders'] = <Object>[];
        } else {
          payload.remove('reminders');
        }
        var persisted = jsonEncode(payload);
        final scheduledIds = <Set<String>>[];
        messenger.setMockMethodCallHandler(storageChannel, (call) async {
          switch (call.method) {
            case 'saveJson':
              persisted = (call.arguments as Map)['json'] as String;
              return true;
            case 'loadJson':
              return {
                'status': 'success',
                'json': persisted,
                'lastValidatedJson': persisted,
              };
            case 'markValidated':
              return true;
            case 'loadCredentials':
              return {'status': 'empty'};
          }
          return null;
        });
        messenger.setMockMethodCallHandler(nativeChannel, (call) async {
          if (call.method != 'syncReminders') return true;
          final data = jsonDecode(persisted) as Map;
          final reminders = data['reminders'] as List? ?? [];
          scheduledIds.add(
            reminders
                .map((item) => (item as Map)['sourceId'] as String)
                .toSet(),
          );
          return {
            'ok': true,
            'result': reminders.isEmpty ? 'no_reminders' : 'scheduled',
          };
        });
        addTearDown(() {
          messenger.setMockMethodCallHandler(storageChannel, null);
          messenger.setMockMethodCallHandler(nativeChannel, null);
        });

        final store = AppStore();
        expect((await store.load()).isFailure, isFalse);
        expect(scheduledIds, [
          {'asset-a'},
        ]);
        expect(store.reminders.single.lastScheduleResult, 'scheduled');
      },
    );
  }

  test(
    'an edit made during reminder migration remains saved and scheduled',
    () async {
      const storageChannel = MethodChannel('valora/local_store');
      const nativeChannel = MethodChannel('valora/native');
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      final expiry = DateTime.now().add(const Duration(days: 30));
      final oldData = AppStore()
        ..settings = const AppSettings(reminderEnabled: true)
        ..assets.add(_asset('asset-a', 'Camera A', expiry));
      var persisted = jsonEncode(oldData.exportMap()..remove('reminders'));
      final writeStarted = Completer<void>();
      final releaseWrite = Completer<void>();
      final scheduledCurrencies = <String>[];
      messenger.setMockMethodCallHandler(storageChannel, (call) async {
        switch (call.method) {
          case 'saveJson':
            if (!writeStarted.isCompleted) {
              writeStarted.complete();
              await releaseWrite.future;
            }
            persisted = (call.arguments as Map)['json'] as String;
            return true;
          case 'loadJson':
            return {
              'status': 'success',
              'json': persisted,
              'lastValidatedJson': persisted,
            };
          case 'markValidated':
            return true;
          case 'loadCredentials':
            return {'status': 'empty'};
        }
        return null;
      });
      messenger.setMockMethodCallHandler(nativeChannel, (call) async {
        if (call.method != 'syncReminders') return true;
        final data = jsonDecode(persisted) as Map;
        scheduledCurrencies.add(
          (data['settings'] as Map)['currencyUnit'] as String,
        );
        return {'ok': true, 'result': 'scheduled'};
      });
      addTearDown(() {
        messenger.setMockMethodCallHandler(storageChannel, null);
        messenger.setMockMethodCallHandler(nativeChannel, null);
      });

      final store = AppStore();
      final loading = store.load();
      await writeStarted.future;
      final editing = store.updateSettings(
        store.settings.copyWith(currencyUnit: 'USD'),
      );
      releaseWrite.complete();
      expect((await loading).isFailure, isFalse);
      await editing;

      expect((jsonDecode(persisted) as Map)['settings']['currencyUnit'], 'USD');
      expect(store.settings.currencyUnit, 'USD');
      expect(scheduledCurrencies, isNotEmpty);
      expect(scheduledCurrencies.last, 'USD');
    },
  );

  test(
    'failed reminder migration leaves the old data and alarms untouched',
    () async {
      const storageChannel = MethodChannel('valora/local_store');
      const nativeChannel = MethodChannel('valora/native');
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      final expiry = DateTime.now().add(const Duration(days: 30));
      final oldData = AppStore()
        ..settings = const AppSettings(reminderEnabled: true)
        ..assets.add(_asset('asset-a', 'Camera A', expiry));
      final persisted = jsonEncode(oldData.exportMap()..remove('reminders'));
      var nativeSyncs = 0;
      messenger.setMockMethodCallHandler(storageChannel, (call) async {
        switch (call.method) {
          case 'saveJson':
            throw PlatformException(code: 'storage_write_failed');
          case 'loadJson':
            return {
              'status': 'success',
              'json': persisted,
              'lastValidatedJson': persisted,
            };
          case 'markValidated':
            return true;
          case 'loadCredentials':
            return {'status': 'empty'};
        }
        return null;
      });
      messenger.setMockMethodCallHandler(nativeChannel, (call) async {
        if (call.method == 'syncReminders') nativeSyncs++;
        return true;
      });
      addTearDown(() {
        messenger.setMockMethodCallHandler(storageChannel, null);
        messenger.setMockMethodCallHandler(nativeChannel, null);
      });

      final store = AppStore();
      await expectLater(store.load(), throwsStateError);
      expect(store.persistenceState.isFailed, isTrue);
      expect((jsonDecode(persisted) as Map).containsKey('reminders'), isFalse);
      expect(nativeSyncs, 0);
    },
  );

  test(
    'a later asset save reschedules reminders after an in-flight sync',
    () async {
      const storageChannel = MethodChannel('valora/local_store');
      const nativeChannel = MethodChannel('valora/native');
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      var persisted = '';
      final started = Completer<void>();
      final release = Completer<void>();
      final scheduledIds = <Set<String>>[];
      messenger.setMockMethodCallHandler(storageChannel, (call) async {
        switch (call.method) {
          case 'saveJson':
            persisted = (call.arguments as Map)['json'] as String;
            return true;
          case 'loadJson':
            return {'status': 'success', 'json': persisted};
          case 'markValidated':
            return true;
        }
        return null;
      });
      messenger.setMockMethodCallHandler(nativeChannel, (call) async {
        if (call.method != 'syncReminders') return true;
        final data = jsonDecode(persisted) as Map;
        scheduledIds.add(
          (data['reminders'] as List)
              .map((item) => (item as Map)['sourceId'] as String)
              .toSet(),
        );
        if (scheduledIds.length == 1) {
          started.complete();
          await release.future;
          return {'ok': true, 'result': 'scheduled'};
        }
        return {'ok': false, 'result': 'permission_denied'};
      });
      addTearDown(() {
        messenger.setMockMethodCallHandler(storageChannel, null);
        messenger.setMockMethodCallHandler(nativeChannel, null);
      });

      final expiry = DateTime.now().add(const Duration(days: 30));
      final store = AppStore()
        ..settings = const AppSettings(reminderEnabled: true)
        ..assets.add(_asset('asset-a', 'Camera A', expiry));
      final first = store.save();
      await started.future;
      store.assets.add(_asset('asset-b', 'Camera B', expiry));
      await store.save();
      release.complete();
      await first;

      expect(scheduledIds, [
        {'asset-a'},
        {'asset-a', 'asset-b'},
      ]);
      expect(
        store.reminders.every(
          (item) => item.lastScheduleResult == 'permission_denied',
        ),
        isTrue,
      );
    },
  );

  test(
    'an old sync cannot mark a newer uncommitted reminder as scheduled',
    () async {
      const storageChannel = MethodChannel('valora/local_store');
      const nativeChannel = MethodChannel('valora/native');
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      var persisted = '';
      final syncStarted = Completer<void>();
      final releaseSync = Completer<void>();
      final writeStarted = Completer<void>();
      final releaseWrite = Completer<void>();
      final scheduledIds = <Set<String>>[];
      messenger.setMockMethodCallHandler(storageChannel, (call) async {
        switch (call.method) {
          case 'saveJson':
            final next = (call.arguments as Map)['json'] as String;
            if ((jsonDecode(next)['assets'] as List).length == 2 &&
                !writeStarted.isCompleted) {
              writeStarted.complete();
              await releaseWrite.future;
            }
            persisted = next;
            return true;
          case 'loadJson':
            return {'status': 'success', 'json': persisted};
          case 'markValidated':
            return true;
        }
        return null;
      });
      messenger.setMockMethodCallHandler(nativeChannel, (call) async {
        if (call.method != 'syncReminders') return true;
        final data = jsonDecode(persisted) as Map;
        scheduledIds.add(
          (data['reminders'] as List)
              .map((item) => (item as Map)['sourceId'] as String)
              .toSet(),
        );
        if (scheduledIds.length == 1) {
          syncStarted.complete();
          await releaseSync.future;
          return {'ok': true, 'result': 'scheduled'};
        }
        return {'ok': false, 'result': 'permission_denied'};
      });
      addTearDown(() {
        messenger.setMockMethodCallHandler(storageChannel, null);
        messenger.setMockMethodCallHandler(nativeChannel, null);
      });

      final expiry = DateTime.now().add(const Duration(days: 30));
      final store = AppStore()
        ..settings = const AppSettings(reminderEnabled: true)
        ..assets.add(_asset('asset-a', 'Camera A', expiry));
      final first = store.save();
      await syncStarted.future;
      store.assets.add(_asset('asset-b', 'Camera B', expiry));
      final second = store.save();
      await writeStarted.future;
      releaseSync.complete();
      await first;

      expect(scheduledIds, [
        {'asset-a'},
      ]);
      expect(
        store.reminders.every((item) => item.lastScheduleResult == 'pending'),
        isTrue,
      );
      releaseWrite.complete();
      await second;
      expect(scheduledIds, [
        {'asset-a'},
        {'asset-a', 'asset-b'},
      ]);
      expect(
        store.reminders.every(
          (item) => item.lastScheduleResult == 'permission_denied',
        ),
        isTrue,
      );
    },
  );

  test(
    'disabling reminders while a sync is in flight cancels the old schedule',
    () async {
      const storageChannel = MethodChannel('valora/local_store');
      const nativeChannel = MethodChannel('valora/native');
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      var persisted = '';
      final started = Completer<void>();
      final release = Completer<void>();
      final scheduledEnabled = <bool>[];
      messenger.setMockMethodCallHandler(storageChannel, (call) async {
        switch (call.method) {
          case 'saveJson':
            persisted = (call.arguments as Map)['json'] as String;
            return true;
          case 'loadJson':
            return {'status': 'success', 'json': persisted};
          case 'markValidated':
            return true;
        }
        return null;
      });
      messenger.setMockMethodCallHandler(nativeChannel, (call) async {
        if (call.method != 'syncReminders') return true;
        final data = jsonDecode(persisted) as Map;
        final enabled = (data['settings'] as Map)['reminderEnabled'] == true;
        scheduledEnabled.add(enabled);
        if (scheduledEnabled.length == 1) {
          started.complete();
          await release.future;
        }
        return {'ok': true, 'result': enabled ? 'scheduled' : 'disabled'};
      });
      addTearDown(() {
        messenger.setMockMethodCallHandler(storageChannel, null);
        messenger.setMockMethodCallHandler(nativeChannel, null);
      });

      final expiry = DateTime.now().add(const Duration(days: 30));
      final store = AppStore()
        ..settings = const AppSettings(reminderEnabled: true)
        ..assets.add(_asset('asset-a', 'Camera A', expiry));
      final first = store.save();
      await started.future;
      await store.updateSettings(
        store.settings.copyWith(reminderEnabled: false),
      );
      release.complete();
      await first;

      expect(scheduledEnabled, [true, false]);
      expect(store.reminders.single.lastScheduleResult, 'disabled');
      expect(store.reminders.single.enabled, isFalse);
    },
  );
}

String isoDateText(DateTime date) =>
    '${date.year.toString().padLeft(4, '0')}-'
    '${date.month.toString().padLeft(2, '0')}-'
    '${date.day.toString().padLeft(2, '0')}';

Asset _asset(String id, String name, DateTime expiresAt) {
  final now = DateTime(2026, 8, 13);
  return Asset(
    id: id,
    name: name,
    iconValue: '📦',
    price: 100,
    purchaseDate: now,
    categoryId: null,
    tagIds: const [],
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
    expiresAt: expiresAt,
    remindBeforeDays: 7,
    createdAt: now,
    updatedAt: now,
  );
}
