import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:valora_assets/main.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const native = MethodChannel('valora/native');
  const storage = MethodChannel('valora/local_store');
  var persisted = '';

  setUp(() {
    persisted = '';
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(storage, (call) async {
          if (call.method == 'saveJson') {
            persisted =
                (call.arguments as Map<Object?, Object?>)['json'] as String;
            return true;
          }
          if (call.method == 'loadJson') {
            return {'status': 'success', 'json': persisted};
          }
          if (call.method == 'markValidated') return true;
          return null;
        });
  });

  tearDown(() {
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(storage, null);
    messenger.setMockMethodCallHandler(native, null);
  });

  testWidgets('dismissed page discards an archive returned by the picker', (
    tester,
  ) async {
    final picker = Completer<String>();
    final calls = <String>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(native, (call) async {
          calls.add(call.method);
          if (call.method == 'importDataArchive') return picker.future;
          if (call.method == 'discardDataArchive') return '{"ok":true}';
          return null;
        });
    await tester.pumpWidget(_app(AppStore()));
    await tester.tap(find.text('Start restore'));
    await tester.pump();
    await tester.pumpWidget(const SizedBox());
    picker.complete('{"ok":true,"stagingId":"stage-1"}');
    await tester.pumpAndSettle();

    expect(calls, contains('discardDataArchive'));
  });

  testWidgets('archive picker can remain open longer than five minutes', (
    tester,
  ) async {
    final picker = Completer<String>();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(native, (call) async {
          if (call.method == 'importDataArchive') return picker.future;
          return null;
        });
    var finished = false;
    final pending = NativeBridge.importDataArchiveResult().then((result) {
      finished = true;
      return result;
    });
    await tester.pump();
    await tester.pump(const Duration(minutes: 5, seconds: 1));
    final finishedBeforeSelection = finished;
    picker.complete('{"ok":true,"stagingId":"long-picker"}');
    await tester.pump();

    final result = await pending;
    expect(finishedBeforeSelection, isFalse);
    expect(result.isSuccess, isTrue);
    expect(result.value?['stagingId'], 'long-picker');
  });

  for (final method in ['importTextFile', 'exportTextFile']) {
    testWidgets('$method picker can remain open longer than five minutes', (
      tester,
    ) async {
      final picker = Completer<String>();
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(native, (call) async {
            if (call.method == method) return picker.future;
            return null;
          });
      var finished = false;
      final pending =
          (method == 'importTextFile'
                  ? NativeBridge.importTextFileResult()
                  : NativeBridge.exportTextFileResult(
                      fileName: 'backup.json',
                      text: '{}',
                    ))
              .then((result) {
                finished = true;
                return result;
              });
      await tester.pump();
      await tester.pump(const Duration(minutes: 5, seconds: 1));
      final finishedBeforeSelection = finished;
      picker.complete('selected');
      await tester.pump();

      final result = await pending;
      expect(finishedBeforeSelection, isFalse);
      expect(result.isSuccess, isTrue);
      expect(result.value, 'selected');
    });
  }

  testWidgets('a late archive commit is rolled back after timeout', (
    tester,
  ) async {
    final commit = Completer<String>();
    final calls = <String>[];
    String? rollbackId;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(native, (call) async {
          calls.add(call.method);
          if (call.method == 'commitDataArchive') return commit.future;
          if (call.method == 'rollbackDataArchive') {
            rollbackId =
                (call.arguments as Map<Object?, Object?>)['stagingId']
                    as String?;
            return '{"ok":true}';
          }
          return null;
        });
    final pending = NativeBridge.commitDataArchiveResult('late-stage');
    await tester.pump();
    await tester.pump(const Duration(minutes: 5, seconds: 1));
    final timedOut = await pending;
    expect(timedOut.isSuccess, isFalse);
    expect(timedOut.error?.code, NativeBridgeErrorCode.timeout);
    commit.complete('{"ok":true,"stagingId":"late-stage"}');
    await tester.pumpAndSettle();

    expect(calls, contains('rollbackDataArchive'));
    expect(rollbackId, 'late-stage');
  });

  testWidgets('a late failed archive commit is not rolled back twice', (
    tester,
  ) async {
    final commit = Completer<String>();
    final calls = <String>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(native, (call) async {
          calls.add(call.method);
          if (call.method == 'commitDataArchive') return commit.future;
          return null;
        });
    final pending = NativeBridge.commitDataArchiveResult('failed-stage');
    await tester.pump();
    await tester.pump(const Duration(minutes: 5, seconds: 1));
    expect((await pending).error?.code, NativeBridgeErrorCode.timeout);
    commit.complete('{"ok":false,"message":"failed"}');
    await tester.pumpAndSettle();

    expect(calls, isNot(contains('rollbackDataArchive')));
  });

  testWidgets('timed-out archive sharing cancels the matching native task', (
    tester,
  ) async {
    final sharing = Completer<Object?>();
    String? startedId;
    String? cancelledId;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(native, (call) async {
          final args = (call.arguments as Map<Object?, Object?>?) ?? {};
          if (call.method == 'shareDataArchive') {
            startedId = args['operationId'] as String?;
            return sharing.future;
          }
          if (call.method == 'cancelNativeOperation') {
            cancelledId = args['operationId'] as String?;
            return true;
          }
          return null;
        });
    final pending = NativeBridge.shareDataArchiveResult(
      title: 'Backup',
      json: '{}',
      csv: '',
      markdown: '',
      mediaPaths: const [],
      fileName: 'backup.zip',
    );
    await tester.pump();
    await tester.pump(const Duration(minutes: 5, seconds: 1));
    final result = await pending;
    await tester.pump();
    sharing.complete(true);
    await tester.pump();

    expect(result.error?.code, NativeBridgeErrorCode.timeout);
    expect(startedId, isNotEmpty);
    expect(cancelledId, startedId);
  });

  testWidgets('confirmed restore finishes after its page is dismissed', (
    tester,
  ) async {
    final commit = Completer<String>();
    final calls = <String>[];
    final incoming = AppStore().exportJson();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(native, (call) async {
          calls.add(call.method);
          switch (call.method) {
            case 'importDataArchive':
              return jsonEncode({
                'ok': true,
                'stagingId': 'stage-2',
                'json': incoming,
              });
            case 'commitDataArchive':
              return commit.future;
            case 'finalizeDataArchive':
            case 'rollbackDataArchive':
              return '{"ok":true}';
          }
          return null;
        });
    final store = AppStore();
    await tester.pumpWidget(_app(store));
    await tester.tap(find.text('Start restore'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(FilledButton).last);
    await tester.pumpAndSettle();
    expect(calls, contains('commitDataArchive'));
    await tester.pumpWidget(const SizedBox());
    commit.complete(jsonEncode({'ok': true, 'json': incoming}));
    await tester.pumpAndSettle();

    expect(calls, contains('finalizeDataArchive'));
    expect(calls, isNot(contains('rollbackDataArchive')));
    expect(store.snapshots, isNotEmpty);
  });

  for (final change in ['settings', 'snapshot']) {
    testWidgets('archive restore preserves $change edits during media commit', (
      tester,
    ) async {
      setActiveLocale(const Locale('en'));
      final commit = Completer<String>();
      final calls = <String>[];
      final snapshot = SnapshotRecord(
        id: 'old-snapshot',
        label: 'Old snapshot',
        payload: AppStore().exportJson(includeSnapshots: false),
        createdAt: DateTime.utc(2026, 1, 1),
      );
      final incoming = AppStore()..snapshots.add(snapshot);
      incoming.settings = incoming.settings.copyWith(currencyUnit: 'USD');
      final incomingJson = incoming.exportJson();
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(native, (call) async {
            calls.add(call.method);
            switch (call.method) {
              case 'importDataArchive':
                return jsonEncode({
                  'ok': true,
                  'stagingId': 'stage-3',
                  'json': incomingJson,
                });
              case 'commitDataArchive':
                return commit.future;
              case 'finalizeDataArchive':
              case 'rollbackDataArchive':
                return '{"ok":true}';
            }
            return null;
          });
      final store = AppStore()..snapshots.add(snapshot);
      store.settings = store.settings.copyWith(currencyUnit: 'EUR');
      await tester.pumpWidget(_app(store));
      await tester.tap(find.text('Start restore'));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(FilledButton).last);
      await tester.pumpAndSettle();
      expect(calls, contains('commitDataArchive'));

      final editing = change == 'settings'
          ? store.updateSettings(store.settings.copyWith(currencyUnit: 'GBP'))
          : store.deleteSnapshot(snapshot.id);
      await tester.pumpAndSettle();
      await editing;
      commit.complete(jsonEncode({'ok': true, 'json': incomingJson}));
      await tester.pumpAndSettle();

      expect(calls, contains('rollbackDataArchive'));
      expect(calls, isNot(contains('finalizeDataArchive')));
      expect(find.text(tr('store.dataChangedDuringRestore')), findsOneWidget);
      final saved = jsonDecode(persisted) as Map;
      if (change == 'settings') {
        expect(store.settings.currencyUnit, 'GBP');
        expect(saved['settings']['currencyUnit'], 'GBP');
      } else {
        expect(store.snapshots, isEmpty);
        expect(saved['snapshots'], isEmpty);
      }
    });
  }

  for (final format in ['JSON', 'archive']) {
    testWidgets(
      '$format restore explains edits made while waiting for settings',
      (tester) async {
        setActiveLocale(const Locale('en'));
        final credentialsStarted = Completer<void>();
        final credentialsGate = Completer<void>();
        final calls = <String>[];
        final incoming = AppStore();
        incoming.settings = incoming.settings.copyWith(currencyUnit: 'USD');
        final incomingJson = incoming.exportJson();
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(storage, (call) async {
              switch (call.method) {
                case 'saveCredentials':
                  credentialsStarted.complete();
                  await credentialsGate.future;
                  return true;
                case 'saveJson':
                  persisted =
                      (call.arguments as Map<Object?, Object?>)['json']
                          as String;
                  return true;
                case 'loadJson':
                  return {'status': 'success', 'json': persisted};
                case 'clearCloudMetadata':
                case 'markValidated':
                  return true;
              }
              return null;
            });
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(native, (call) async {
              calls.add(call.method);
              switch (call.method) {
                case 'importDataArchive':
                  return jsonEncode({
                    'ok': true,
                    'stagingId': 'stage-4',
                    'json': incomingJson,
                  });
                case 'commitDataArchive':
                  return jsonEncode({'ok': true, 'json': incomingJson});
                case 'rollbackDataArchive':
                  return '{"ok":true}';
              }
              return null;
            });
        final store = AppStore();
        store.settings = store.settings.copyWith(currencyUnit: 'EUR');
        await tester.pumpWidget(
          AppScope(
            store: store,
            child: MaterialApp(
              home: Builder(
                builder: (context) {
                  return Scaffold(
                    body: TextButton(
                      onPressed: () => format == 'JSON'
                          ? restoreJsonFromText(context, incomingJson)
                          : restoreDataArchiveFromPicker(context),
                      child: const Text('Start restore'),
                    ),
                  );
                },
              ),
            ),
          ),
        );
        final updating = store.updateCloudSyncSettings(
          const CloudSyncSettings(
            provider: CloudSyncProvider.webdav,
            serverUrl: 'https://example.com/dav/',
            username: 'user',
            password: 'password',
          ),
        );
        await tester.pump();
        await credentialsStarted.future;
        await tester.tap(find.text('Start restore'));
        await tester.pumpAndSettle();
        if (format == 'archive') {
          await tester.tap(find.byType(FilledButton).last);
          await tester.pumpAndSettle();
          expect(calls, contains('commitDataArchive'));
        }
        final editing = store.updateSettings(
          store.settings.copyWith(currencyUnit: 'GBP'),
        );
        await tester.pumpAndSettle();
        await editing;
        credentialsGate.complete();
        await tester.pumpAndSettle();
        await updating;

        expect(find.text(tr('store.dataChangedDuringRestore')), findsOneWidget);
        expect(store.settings.currencyUnit, 'GBP');
        expect(
          (jsonDecode(persisted) as Map)['settings']['currencyUnit'],
          'GBP',
        );
        if (format == 'archive') {
          expect(calls, contains('rollbackDataArchive'));
          expect(calls, isNot(contains('finalizeDataArchive')));
        }
      },
    );
  }

  testWidgets('valid JSON restore reports a storage failure accurately', (
    tester,
  ) async {
    setActiveLocale(const Locale('en'));
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(storage, (call) async {
          if (call.method == 'saveJson') {
            throw PlatformException(code: 'storage_write_failed');
          }
          return null;
        });
    final incoming = AppStore().exportJson();
    await tester.pumpWidget(
      AppScope(
        store: AppStore(),
        child: MaterialApp(
          home: Builder(
            builder: (context) {
              return Scaffold(
                body: TextButton(
                  onPressed: () => restoreJsonFromText(context, incoming),
                  child: const Text('Start restore'),
                ),
              );
            },
          ),
        ),
      ),
    );

    await tester.tap(find.text('Start restore'));
    await tester.pumpAndSettle();

    expect(find.text(tr('restore.failed')), findsOneWidget);
    expect(find.text(tr('restore.invalidJson')), findsNothing);
  });

  testWidgets('invalid JSON restore keeps its format warning', (tester) async {
    setActiveLocale(const Locale('en'));
    await tester.pumpWidget(
      AppScope(
        store: AppStore(),
        child: MaterialApp(
          home: Builder(
            builder: (context) {
              return Scaffold(
                body: TextButton(
                  onPressed: () => restoreJsonFromText(context, '{invalid'),
                  child: const Text('Start restore'),
                ),
              );
            },
          ),
        ),
      ),
    );

    await tester.tap(find.text('Start restore'));
    await tester.pumpAndSettle();

    expect(find.text(tr('restore.invalidJson')), findsOneWidget);
  });

  testWidgets('sharing a damaged snapshot shows a warning and sends nothing', (
    tester,
  ) async {
    setActiveLocale(const Locale('en'));
    final calls = <String>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(native, (call) async {
          calls.add(call.method);
          return null;
        });
    final store = AppStore();
    store.importMap({
      'assets': [],
      'snapshots': [
        {'id': 'damaged', 'label': 'Damaged', 'payload': '{invalid'},
      ],
    });
    await tester.pumpWidget(
      AppScope(
        store: store,
        child: MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () => shareCompleteDataArchive(context),
                child: const Text('Share'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Share'));
    await tester.pump();

    expect(find.textContaining('snapshot is damaged'), findsOneWidget);
    expect(calls, isNot(contains('shareDataArchive')));
    expect(store.snapshots.single.payload, '{invalid');
  });

  testWidgets('a missing archive image shows an actionable error', (
    tester,
  ) async {
    setActiveLocale(const Locale('en'));
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(native, (call) async {
          if (call.method == 'shareDataArchive') {
            throw PlatformException(code: 'archive_media_missing');
          }
          return null;
        });
    await tester.pumpWidget(
      AppScope(
        store: AppStore(),
        child: MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () => shareCompleteDataArchive(context),
                child: const Text('Share'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Share'));
    await tester.pumpAndSettle();

    expect(find.textContaining('refers to a missing image'), findsOneWidget);
  });
}

Widget _app(AppStore store) => AppScope(
  store: store,
  child: MaterialApp(
    home: Builder(
      builder: (context) => Scaffold(
        body: TextButton(
          onPressed: () => restoreDataArchiveFromPicker(context),
          child: const Text('Start restore'),
        ),
      ),
    ),
  ),
);
