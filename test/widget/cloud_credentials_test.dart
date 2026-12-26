import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:valora_assets/main.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('valora/local_store');
  const native = MethodChannel('valora/native');
  String persisted = '';
  String? savedPassword;
  int cleared = 0;

  setUp(() {
    setActiveLocale(const Locale('en'));
    persisted = '';
    savedPassword = null;
    cleared = 0;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(native, (call) async {
          if (call.method == 'syncReminders') {
            return {
              'status': 'success',
              'data': {'result': 'scheduled'},
            };
          }
          return {'status': 'success', 'data': true};
        });
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          switch (call.method) {
            case 'saveCredentials':
              savedPassword =
                  (call.arguments as Map<Object?, Object?>)['password']
                      as String;
              return true;
            case 'clearCredentials':
              cleared++;
              return true;
            case 'saveJson':
              persisted =
                  (call.arguments as Map<Object?, Object?>)['json'] as String;
              return true;
            case 'loadJson':
              return {'status': 'success', 'json': persisted};
            case 'markValidated':
            case 'clearCloudMetadata':
              return true;
          }
          return null;
        });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(native, null);
  });

  testWidgets('whitespace in username does not erase the saved password', (
    tester,
  ) async {
    final store = AppStore();
    store.settings = store.settings.copyWith(
      motionMode: MotionMode.off,
      cloudSync: const CloudSyncSettings(
        provider: CloudSyncProvider.webdav,
        serverUrl: 'https://example.com/dav/',
        username: 'alice',
        password: 'password',
      ),
    );
    await tester.pumpWidget(_app(store));
    await tester.tap(find.text('Open cloud settings'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField).at(1), '   ');
    final save = find.text(tl('保存云端设置'));
    await tester.ensureVisible(save);
    await tester.tap(save);
    await tester.pumpAndSettle();

    expect(savedPassword, 'password');
    expect(store.settings.cloudSync.username, 'alice');
    expect(store.settings.cloudSync.password, 'password');
  });

  testWidgets('unavailable credentials can be explicitly cleared', (
    tester,
  ) async {
    final store = AppStore();
    store.importMap({
      'settings': {
        'cloudSync': {
          'provider': 'webdav',
          'serverUrl': 'https://example.com/dav/',
          'credentialsStored': true,
        },
        'motionMode': 'off',
      },
    });
    await tester.pumpWidget(_app(store));
    await tester.tap(find.text('Open cloud settings'));
    await tester.pumpAndSettle();

    expect(find.text(tr('store.credentialsReadFailed')), findsOneWidget);
    final clear = find.text(tl('清除已保存凭据'));
    await tester.ensureVisible(clear);
    await tester.tap(clear);
    await tester.pumpAndSettle();

    expect(cleared, 1);
    expect(store.cloudCredentialsUnavailable, isFalse);
  });
}

Widget _app(AppStore store) => AppScope(
  store: store,
  child: MaterialApp(
    locale: const Locale('en'),
    localizationsDelegates: const [
      AppLocalizationsDelegate(),
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
    supportedLocales: const [Locale('en')],
    home: Builder(
      builder: (context) => Scaffold(
        body: TextButton(
          onPressed: () => showCloudSyncEditor(context),
          child: const Text('Open cloud settings'),
        ),
      ),
    ),
  ),
);
