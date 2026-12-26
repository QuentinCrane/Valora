import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:valora_assets/main.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const storage = MethodChannel('valora/local_store');
  const native = MethodChannel('valora/native');
  const cloud = CloudSyncSettings(
    provider: CloudSyncProvider.webdav,
    serverUrl: 'https://example.com/dav/',
    remotePath: 'backup.json',
    credentialBinding: 'test-binding',
    autoUploadOnSave: true,
  );
  var status = <String, Object?>{};

  setUp(() {
    setActiveLocale(const Locale('en'));
    status = <String, Object?>{};
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(storage, (call) async {
      if (call.method == 'loadCloudBackupStatus') return status;
      return null;
    });
    messenger.setMockMethodCallHandler(native, (_) async => null);
  });

  tearDown(() {
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(storage, null);
    messenger.setMockMethodCallHandler(native, null);
  });

  Future<void> notifyNative() => TestDefaultBinaryMessengerBinding
      .instance
      .defaultBinaryMessenger
      .handlePlatformMessage(
        native.name,
        const StandardMethodCodec().encodeMethodCall(
          const MethodCall('cloudBackupStatusChanged'),
        ),
        (_) {},
      );

  testWidgets('status row refreshes and offers conflict review', (
    tester,
  ) async {
    var reviews = 0;
    status = {'state': 'conflict', 'token': 'first'};
    NativeBridge.listenIncomingIntents((_) {});
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CloudBackupStatusRow(cloud: cloud, onReview: () => reviews++),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text(tr('settings.cloudAutoStatusConflict')), findsOneWidget);
    await tester.tap(find.text(tr('settings.cloudAutoStatus')));
    expect(reviews, 1);

    status = {'state': 'retrying', 'token': 'second'};
    await notifyNative();
    await tester.pumpAndSettle();
    expect(find.text(tr('settings.cloudAutoStatusRetrying')), findsOneWidget);

    status = {};
    await notifyNative();
    await tester.pumpAndSettle();
    expect(find.text(tr('settings.cloudAutoStatusReady')), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('background conflict is shown when the app is open', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 820);
    addTearDown(tester.view.reset);
    final store = AppStore()
      ..settings = const AppSettings(
        motionMode: MotionMode.off,
        glassEffectMode: GlassEffectMode.classic,
        onboardingCompleted: true,
        cloudSync: cloud,
      );
    addTearDown(store.dispose);
    await tester.pumpWidget(
      AppScope(
        store: store,
        child: MaterialApp(
          theme: buildAppTheme(Brightness.light),
          home: const ShellPage(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    status = {'state': 'conflict', 'token': 'conflict-1'};
    await notifyNative();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text(tr('settings.cloudAutoStatusConflict')), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('a saved background conflict is shown on app startup', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 820);
    addTearDown(tester.view.reset);
    status = {'state': 'conflict', 'token': 'saved'};
    final store = AppStore()
      ..settings = const AppSettings(
        motionMode: MotionMode.off,
        glassEffectMode: GlassEffectMode.classic,
        onboardingCompleted: true,
        cloudSync: cloud,
      );
    addTearDown(store.dispose);
    await tester.pumpWidget(
      AppScope(
        store: store,
        child: MaterialApp(
          theme: buildAppTheme(Brightness.light),
          home: const ShellPage(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text(tr('settings.cloudAutoStatusConflict')), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
