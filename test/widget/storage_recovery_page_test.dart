import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:valora_assets/main.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('valora/local_store');
  late String persisted;
  late String snapshot;
  late int recoveryCalls;

  setUp(() {
    setActiveLocale(const Locale('en'));
    persisted = '{broken json';
    snapshot = File('test/fixtures/persisted/v2.json').readAsStringSync();
    recoveryCalls = 0;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          switch (call.method) {
            case 'loadJson':
              return {
                'status': 'success',
                'json': persisted,
                'lastValidatedJson': snapshot,
              };
            case 'restoreValidatedSnapshot':
              recoveryCalls++;
              final args = call.arguments as Map<Object?, Object?>;
              if (args['expectedJson'] != persisted ||
                  args['expectedValidatedJson'] != snapshot)
                return false;
              persisted = snapshot;
              return true;
          }
          return null;
        });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  Future<void> showRecoveryPage(
    WidgetTester tester,
    AppStore store, {
    required VoidCallback onRetry,
  }) async {
    await store.load();
    await tester.pumpWidget(
      AppScope(
        store: store,
        child: MaterialApp(
          home: StorageRecoveryPage(
            result: store.storageLoadResult,
            onRetry: onRetry,
          ),
        ),
      ),
    );
    await tester.ensureVisible(find.text(tr('store.recovery.restore')));
    await tester.pumpAndSettle();
  }

  testWidgets(
    'recovery requires confirmation and cancellation writes nothing',
    (tester) async {
      var retries = 0;
      final store = AppStore();
      await showRecoveryPage(tester, store, onRetry: () => retries++);
      await tester.tap(find.text(tr('store.recovery.restore')));
      await tester.pumpAndSettle();
      expect(find.text(tr('store.recovery.confirmMessage')), findsOneWidget);
      await tester.tap(find.text(tr('common.cancel')));
      await tester.pumpAndSettle();
      expect(recoveryCalls, 0);
      expect(persisted, '{broken json');

      await tester.tap(find.text(tr('store.recovery.restore')));
      await tester.pumpAndSettle();
      await tester.tap(find.text(tr('common.confirm')));
      await tester.pumpAndSettle();
      expect(recoveryCalls, 1);
      expect(persisted, snapshot);
      expect(retries, 1);
    },
  );

  testWidgets('a changed payload leaves recovery visible with an explanation', (
    tester,
  ) async {
    final store = AppStore();
    await showRecoveryPage(tester, store, onRetry: () {});
    await tester.tap(find.text(tr('store.recovery.restore')));
    await tester.pumpAndSettle();
    persisted = '{newer data';
    await tester.tap(find.text(tr('common.confirm')));
    await tester.pumpAndSettle();
    expect(find.text(tr('store.recovery.dataChanged')), findsOneWidget);
    expect(persisted, '{newer data');
  });

  testWidgets('an unusable snapshot cannot be written', (tester) async {
    snapshot = '{bad snapshot';
    final store = AppStore();
    await showRecoveryPage(tester, store, onRetry: () {});
    await tester.tap(find.text(tr('store.recovery.restore')));
    await tester.pumpAndSettle();
    await tester.tap(find.text(tr('common.confirm')));
    await tester.pumpAndSettle();
    expect(find.text(tr('store.recovery.invalidSnapshot')), findsOneWidget);
    expect(persisted, '{broken json');
    expect(recoveryCalls, 0);
  });
}
