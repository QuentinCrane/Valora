import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:valora_assets/main.dart';

class _CountingCloud extends CloudSyncService {
  int downloads = 0;
  int uploads = 0;
  int connectionTests = 0;

  @override
  Future<CloudSyncResult> test(CloudSyncSettings settings) async {
    connectionTests++;
    return const CloudSyncResult(ok: false, message: 'test');
  }

  @override
  Future<CloudSyncResult> download(CloudSyncSettings settings) async {
    downloads++;
    return const CloudSyncResult(ok: false, message: 'test');
  }

  @override
  Future<CloudSyncResult> upload(
    CloudSyncSettings settings,
    String json,
  ) async {
    uploads++;
    return const CloudSyncResult(ok: false, message: 'test');
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('valora/local_store');

  const secret = 'B04-test-password-never-exported';
  var persistedJson = '';
  String? savedUsername;
  String? savedPassword;
  String? savedBinding;
  var clearCount = 0;
  var failWrites = false;
  var failCredentialReads = false;
  var failCredentialWrites = false;
  var failCredentialClearOnce = false;
  Completer<void>? credentialClearStarted;
  Completer<void>? credentialClearGate;
  var corruptNextSaveEcho = false;
  var badEchoPending = false;
  String? secureUsername;
  String? securePassword;
  String? secureBinding;
  Completer<void>? conditionalWriteStarted;
  Completer<void>? conditionalWriteGate;
  Completer<void>? credentialReadStarted;
  Completer<void>? credentialReadGate;
  Completer<void>? credentialSaveStarted;
  Completer<void>? credentialSaveGate;
  Completer<void>? localReadStarted;
  Completer<void>? localReadGate;
  Completer<void>? markStarted;
  Completer<void>? markGate;
  String? reportedValidatedJson;
  var conditionalWrites = 0;

  setUp(() {
    persistedJson = jsonEncode({
      'version': 2,
      'settings': {
        'cloudSync': {
          'provider': 'webdav',
          'serverUrl': 'https://dav.example.com/dav/',
          'username': 'legacy-user',
          'password': secret,
        },
      },
      'categories': [],
      'tags': [],
      'assets': [],
      'wishes': [],
      'recoveryRecords': [],
      'snapshots': [],
    });
    savedUsername = null;
    savedPassword = null;
    savedBinding = null;
    clearCount = 0;
    failWrites = false;
    failCredentialReads = false;
    failCredentialWrites = false;
    failCredentialClearOnce = false;
    credentialClearStarted = null;
    credentialClearGate = null;
    corruptNextSaveEcho = false;
    badEchoPending = false;
    secureUsername = null;
    securePassword = null;
    secureBinding = null;
    conditionalWriteStarted = null;
    conditionalWriteGate = null;
    credentialReadStarted = null;
    credentialReadGate = null;
    credentialSaveStarted = null;
    credentialSaveGate = null;
    localReadStarted = null;
    localReadGate = null;
    markStarted = null;
    markGate = null;
    reportedValidatedJson = null;
    conditionalWrites = 0;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          switch (call.method) {
            case 'loadJson':
              if (badEchoPending) {
                badEchoPending = false;
                return {'status': 'success', 'json': '{"incorrect":true}'};
              }
              final captured = persistedJson;
              final readGate = localReadGate;
              if (readGate != null) {
                localReadGate = null;
                localReadStarted?.complete();
                await readGate.future;
              }
              return {
                'status': captured.trim().isEmpty ? 'empty' : 'success',
                'json': captured,
                if (captured.trim().isNotEmpty)
                  'lastValidatedJson': reportedValidatedJson ?? captured,
              };
            case 'loadCredentials':
              final readGate = credentialReadGate;
              if (readGate != null) {
                credentialReadGate = null;
                credentialReadStarted?.complete();
                await readGate.future;
              }
              if (failCredentialReads) {
                throw PlatformException(code: 'credentials_read_failed');
              }
              if (secureUsername != null || securePassword != null) {
                return {
                  'status': 'success',
                  'username': secureUsername ?? '',
                  'password': securePassword ?? '',
                  if (secureBinding != null) 'binding': secureBinding,
                };
              }
              return {'status': 'empty'};
            case 'saveCredentials':
              final saveGate = credentialSaveGate;
              if (saveGate != null) {
                credentialSaveGate = null;
                credentialSaveStarted?.complete();
                await saveGate.future;
              }
              if (failCredentialWrites) {
                throw PlatformException(code: 'credentials_write_failed');
              }
              final args = call.arguments as Map<Object?, Object?>;
              savedUsername = args['username'] as String;
              savedPassword = args['password'] as String;
              savedBinding = args['binding'] as String?;
              secureUsername = savedUsername;
              securePassword = savedPassword;
              secureBinding = savedBinding;
              return true;
            case 'clearCredentials':
              clearCount += 1;
              final gate = credentialClearGate;
              if (gate != null) {
                credentialClearGate = null;
                credentialClearStarted?.complete();
                await gate.future;
              }
              if (failCredentialClearOnce) {
                failCredentialClearOnce = false;
                throw PlatformException(code: 'credentials_clear_failed');
              }
              savedUsername = null;
              savedPassword = null;
              savedBinding = null;
              secureUsername = null;
              securePassword = null;
              secureBinding = null;
              return true;
            case 'saveJson':
              if (failWrites) {
                throw PlatformException(code: 'storage_write_failed');
              }
              persistedJson =
                  (call.arguments as Map<Object?, Object?>)['json'] as String;
              if (corruptNextSaveEcho) {
                corruptNextSaveEcho = false;
                badEchoPending = true;
              }
              return true;
            case 'saveJsonIfCurrent':
              conditionalWrites++;
              final args = call.arguments as Map<Object?, Object?>;
              final gate = conditionalWriteGate;
              if (gate != null) {
                conditionalWriteStarted?.complete();
                await gate.future;
              }
              if (persistedJson != args['expectedJson']) return false;
              persistedJson = args['replacementJson'] as String;
              return true;
            case 'markValidated':
              final gate = markGate;
              if (gate != null) {
                markGate = null;
                markStarted?.complete();
                await gate.future;
                return (call.arguments as Map<Object?, Object?>)['json'] ==
                    persistedJson;
              }
              return true;
          }
          return null;
        });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  test(
    'legacy plaintext credentials migrate to secure storage and redact JSON',
    () async {
      final store = AppStore();

      final result = await store.load();

      expect(savedUsername, 'legacy-user');
      expect(savedPassword, secret);
      expect(store.settings.cloudSync.hasCredentials, isTrue);
      expect(persistedJson, isNot(contains(secret)));
      expect(persistedJson, isNot(contains('"password"')));
      expect(store.exportJson(), isNot(contains(secret)));
      expect(store.exportJson(), isNot(contains('"username"')));
      expect(store.lastValidatedSnapshot, isNot(contains(secret)));
      expect(result.payload, isNot(contains(secret)));
      expect(result.lastValidatedPayload, isNot(contains(secret)));
    },
  );

  test(
    'reloading same-server data uses the current vault credentials',
    () async {
      final store = AppStore();
      expect((await store.load()).isFailure, isFalse);
      final raw = persistedJson;
      secureUsername = 'newer-user';
      securePassword = 'newer-password';

      expect((await store.load()).isFailure, isFalse);
      expect(store.settings.cloudSync.username, 'newer-user');
      expect(store.settings.cloudSync.password, 'newer-password');
      expect(persistedJson, raw);
    },
  );

  test(
    'a temporary vault read failure permits local edits and same-store retry',
    () async {
      final store = AppStore();
      expect((await store.load()).isFailure, isFalse);
      failCredentialReads = true;

      expect((await store.load()).isFailure, isFalse);
      expect(store.cloudCredentialsUnavailable, isTrue);
      expect(store.settings.cloudSync.hasCredentials, isFalse);
      await store.updateSettings(store.settings.copyWith(currencyUnit: 'USD'));
      expect(securePassword, secret);

      failCredentialReads = false;
      expect((await store.load()).isFailure, isFalse);
      expect(store.cloudCredentialsUnavailable, isFalse);
      expect(store.settings.cloudSync.password, secret);
      expect(store.settings.currencyUnit, 'USD');
    },
  );

  test(
    'a changed vault binding does not expose stale in-memory credentials',
    () async {
      final store = AppStore();
      expect((await store.load()).isFailure, isFalse);
      secureBinding = 'different-binding';

      expect((await store.load()).isFailure, isFalse);
      expect(store.cloudCredentialsUnavailable, isTrue);
      expect(store.settings.cloudSync.hasCredentials, isFalse);
      expect(securePassword, secret);
    },
  );

  test('a cloud settings change waits for a credential reload', () async {
    final store = AppStore();
    expect((await store.load()).isFailure, isFalse);
    credentialReadStarted = Completer<void>();
    credentialReadGate = Completer<void>();
    final gate = credentialReadGate!;
    final loading = store.load();
    await credentialReadStarted!.future;
    var updateFinished = false;
    final updating = store
        .updateCloudSyncSettings(
          store.settings.cloudSync.copyWith(
            username: 'new-user',
            password: 'new-password',
          ),
        )
        .then((_) => updateFinished = true);
    await Future<void>.delayed(Duration.zero);
    final finishedDuringRead = updateFinished;
    gate.complete();
    final loadResult = await loading;
    await updating;

    expect(finishedDuringRead, isFalse);
    expect(loadResult.isFailure, isFalse);
    expect(store.settings.cloudSync.username, 'new-user');
    expect(store.settings.cloudSync.password, 'new-password');
    expect(secureUsername, 'new-user');
    expect(securePassword, 'new-password');
  });

  test(
    'a cloud settings change waits for legacy credential migration',
    () async {
      final store = AppStore();
      credentialSaveStarted = Completer<void>();
      credentialSaveGate = Completer<void>();
      final gate = credentialSaveGate!;
      final loading = store.load();
      await credentialSaveStarted!.future;
      var updateFinished = false;
      final updating = store
          .updateCloudSyncSettings(
            store.settings.cloudSync.copyWith(
              username: 'new-user',
              password: 'new-password',
            ),
          )
          .then((_) => updateFinished = true);
      await Future<void>.delayed(Duration.zero);
      final finishedDuringMigration = updateFinished;
      gate.complete();
      final loadResult = await loading;
      await updating;

      expect(finishedDuringMigration, isFalse);
      expect(loadResult.isFailure, isFalse);
      expect(store.settings.cloudSync.username, 'new-user');
      expect(store.settings.cloudSync.password, 'new-password');
      expect(secureUsername, 'new-user');
      expect(securePassword, 'new-password');
    },
  );

  test('a local edit made during a pending read is not replaced', () async {
    final store = AppStore();
    expect((await store.load()).isFailure, isFalse);
    localReadStarted = Completer<void>();
    localReadGate = Completer<void>();
    final gate = localReadGate!;
    final loading = store.load();
    await localReadStarted!.future;
    await store.updateSettings(store.settings.copyWith(currencyUnit: 'USD'));
    gate.complete();

    expect((await loading).isFailure, isFalse);
    expect(store.settings.currencyUnit, 'USD');
    expect(
      (jsonDecode(persistedJson) as Map)['settings']['currencyUnit'],
      'USD',
    );
    expect(store.lastValidatedSnapshot, persistedJson);
  });

  test(
    'a local edit during credential hydration stays the validated state',
    () async {
      final store = AppStore();
      expect((await store.load()).isFailure, isFalse);
      credentialReadStarted = Completer<void>();
      credentialReadGate = Completer<void>();
      final gate = credentialReadGate!;
      final loading = store.load();
      await credentialReadStarted!.future;
      await store.updateSettings(store.settings.copyWith(currencyUnit: 'USD'));
      gate.complete();

      expect((await loading).isFailure, isFalse);
      expect(store.settings.currencyUnit, 'USD');
      expect(
        (jsonDecode(persistedJson) as Map)['settings']['currencyUnit'],
        'USD',
      );
      expect(store.lastValidatedSnapshot, persistedJson);
      expect(store.storageLoadResult.payload, persistedJson);
    },
  );

  test(
    'a failed legacy migration cannot be overtaken by a local edit',
    () async {
      final originalJson = persistedJson;
      final store = AppStore();
      credentialSaveStarted = Completer<void>();
      credentialSaveGate = Completer<void>();
      final gate = credentialSaveGate!;
      final loading = store.load();
      await credentialSaveStarted!.future;
      final editing = store
          .updateSettings(store.settings.copyWith(currencyUnit: 'USD'))
          .then<Object?>((_) => null, onError: (Object error) => error);
      await Future<void>.delayed(Duration.zero);
      final beforeMigrationFinished = persistedJson;
      failCredentialWrites = true;
      gate.complete();

      expect((await loading).isFailure, isTrue);
      expect(await editing, isA<StateError>());
      expect(beforeMigrationFinished, originalJson);
      expect(persistedJson, originalJson);
      expect(secureUsername, isNull);
      expect(securePassword, isNull);
    },
  );

  test(
    'a local edit waits for successful legacy credential migration',
    () async {
      final originalJson = persistedJson;
      final store = AppStore();
      credentialSaveStarted = Completer<void>();
      credentialSaveGate = Completer<void>();
      final gate = credentialSaveGate!;
      final loading = store.load();
      await credentialSaveStarted!.future;
      final editing = store.updateSettings(
        store.settings.copyWith(currencyUnit: 'USD'),
      );
      await Future<void>.delayed(Duration.zero);
      final beforeMigrationFinished = persistedJson;
      gate.complete();

      expect((await loading).isFailure, isFalse);
      await editing;
      expect(beforeMigrationFinished, originalJson);
      expect(
        (jsonDecode(persistedJson) as Map)['settings']['currencyUnit'],
        'USD',
      );
      expect(persistedJson, isNot(contains(secret)));
      expect(securePassword, secret);
      final restarted = AppStore();
      expect((await restarted.load()).isFailure, isFalse);
      expect(restarted.settings.cloudSync.password, secret);
      expect(restarted.settings.currencyUnit, 'USD');
    },
  );

  test(
    'a stale validation failure does not discard a newer local edit',
    () async {
      final store = AppStore();
      expect((await store.load()).isFailure, isFalse);
      reportedValidatedJson = '{"version":2,"assets":[]}';
      markStarted = Completer<void>();
      markGate = Completer<void>();
      final gate = markGate!;
      final loading = store.load();
      await markStarted!.future;
      await store.updateSettings(store.settings.copyWith(currencyUnit: 'USD'));
      gate.complete();

      expect((await loading).isFailure, isFalse);
      expect(store.settings.currencyUnit, 'USD');
      expect(
        (jsonDecode(persistedJson) as Map)['settings']['currencyUnit'],
        'USD',
      );
      expect(store.lastValidatedSnapshot, persistedJson);
      expect(store.storageLoadResult.payload, persistedJson);
    },
  );

  test(
    'an empty vault is not repopulated from stale in-memory credentials',
    () async {
      final store = AppStore();
      expect((await store.load()).isFailure, isFalse);
      secureUsername = null;
      securePassword = null;
      savedUsername = null;
      savedPassword = null;

      expect((await store.load()).isFailure, isFalse);
      expect(store.settings.cloudSync.hasCredentials, isFalse);
      expect(store.cloudCredentialsUnavailable, isTrue);
      expect(savedUsername, isNull);
      expect(savedPassword, isNull);
    },
  );

  test(
    'partial legacy data is migrated without borrowing an old password',
    () async {
      final store = AppStore();
      expect((await store.load()).isFailure, isFalse);
      secureUsername = null;
      securePassword = null;
      final legacy = jsonDecode(persistedJson) as Map;
      final cloud = legacy['settings']['cloudSync'] as Map;
      cloud['username'] = 'new-user';
      cloud.remove('password');
      persistedJson = jsonEncode(legacy);

      expect((await store.load()).isFailure, isFalse);
      expect(secureUsername, 'new-user');
      expect(securePassword, '');
      expect(store.settings.cloudSync.username, 'new-user');
      expect(store.settings.cloudSync.password, '');
    },
  );

  test(
    'an anonymous configuration does not revive lingering credentials',
    () async {
      persistedJson = jsonEncode({
        'settings': {
          'cloudSync': {
            'provider': 'webdav',
            'serverUrl': 'https://dav.example.com/dav/',
            'credentialsStored': false,
            'syncOnLaunch': true,
          },
        },
        'assets': [],
      });
      secureUsername = 'old-user';
      securePassword = secret;
      secureBinding = null;
      final cloud = _CountingCloud();
      final store = AppStore(cloud: cloud);

      expect((await store.load()).isFailure, isFalse);
      expect(store.settings.cloudSync.hasCredentials, isFalse);
      expect(store.cloudCredentialsUnavailable, isTrue);
      await Future<void>.delayed(Duration.zero);
      expect(cloud.downloads, 0);
      expect(securePassword, secret);
    },
  );

  test(
    'legacy credentials retain their binding during secure migration',
    () async {
      final legacy = jsonDecode(persistedJson) as Map;
      (legacy['settings']['cloudSync'] as Map)['credentialBinding'] =
          'legacy-binding';
      persistedJson = jsonEncode(legacy);
      final store = AppStore();

      expect((await store.load()).isFailure, isFalse);
      expect(secureBinding, 'legacy-binding');
      final restarted = AppStore();
      expect((await restarted.load()).isFailure, isFalse);
      expect(restarted.cloudCredentialsUnavailable, isFalse);
      expect(restarted.settings.cloudSync.password, secret);
    },
  );

  for (final field in ['username', 'password']) {
    test(
      'a matching partial legacy $field uses the rest of the vault entry',
      () async {
        secureUsername = 'legacy-user';
        securePassword = secret;
        final legacy = jsonDecode(persistedJson) as Map;
        final legacyCloud = legacy['settings']['cloudSync'] as Map;
        legacyCloud.remove(field == 'username' ? 'password' : 'username');
        persistedJson = jsonEncode(legacy);
        final store = AppStore();

        expect((await store.load()).isFailure, isFalse);
        expect(store.settings.cloudSync.username, 'legacy-user');
        expect(store.settings.cloudSync.password, secret);
        expect(persistedJson, isNot(contains(secret)));
      },
    );
  }

  test(
    'clearing secure credentials keeps asset data and redacted export',
    () async {
      final store = AppStore();
      await store.load();

      await store.clearCloudCredentials();

      expect(clearCount, 1);
      expect(store.settings.cloudSync.hasCredentials, isFalse);
      expect(store.exportJson(), isNot(contains(secret)));
      expect(store.assets, isEmpty);
    },
  );

  test('cloud settings map exposes presence only, never credential values', () {
    final settings = const CloudSyncSettings(
      provider: CloudSyncProvider.webdav,
      username: 'user',
      password: secret,
    );

    final map = settings.toMap();

    expect(map['credentialsStored'], isTrue);
    expect(map.containsKey('username'), isFalse);
    expect(map.containsKey('password'), isFalse);
  });

  test(
    'clearing all data removes secure credentials and undo restores them',
    () async {
      final store = AppStore();
      await store.load();
      expect(savedPassword, secret);

      expect(await store.clearAllAndSeedWithUndo(), isTrue);
      expect(savedUsername, isNull);
      expect(savedPassword, isNull);
      expect(store.settings.cloudSync.hasCredentials, isFalse);

      expect(await store.undoLastAction(), isTrue);
      expect(savedUsername, 'legacy-user');
      expect(savedPassword, secret);
      expect(store.settings.cloudSync.password, secret);
      expect(store.cloudCredentialsUnavailable, isFalse);
      expect(store.exportJson(), isNot(contains(secret)));
    },
  );

  test('failed reset restores the previous cloud credentials', () async {
    final store = AppStore();
    await store.load();
    failWrites = true;

    await expectLater(store.clearAllAndSeed(), throwsStateError);

    expect(savedUsername, 'legacy-user');
    expect(savedPassword, secret);
    expect(store.settings.cloudSync.password, secret);
    expect(store.settings.cloudSync.provider, CloudSyncProvider.webdav);
    expect(store.cloudCredentialsUnavailable, isFalse);
  });

  test(
    'a reset interrupted during credential clearing keeps the edit and key',
    () async {
      final store = AppStore();
      await store.load();
      credentialClearStarted = Completer<void>();
      credentialClearGate = Completer<void>();
      final gate = credentialClearGate!;

      final resetResult = expectLater(
        store.clearAllAndSeed(),
        throwsStateError,
      );
      await credentialClearStarted!.future;
      final editing = store.updateSettings(
        store.settings.copyWith(currencyUnit: 'GBP'),
      );
      gate.complete();

      await resetResult;
      await editing;
      expect(store.settings.currencyUnit, 'GBP');
      expect(store.settings.cloudSync.password, secret);
      expect(savedUsername, 'legacy-user');
      expect(savedPassword, secret);
      expect(
        (jsonDecode(persistedJson) as Map)['settings']['currencyUnit'],
        'GBP',
      );
    },
  );

  test(
    'failed credential clearing rolls the proposed reset back on disk',
    () async {
      final store = AppStore();
      await store.load();
      failCredentialClearOnce = true;

      await expectLater(store.clearAllAndSeed(), throwsStateError);

      expect(store.settings.cloudSync.password, secret);
      expect(savedPassword, secret);
      expect(
        (jsonDecode(persistedJson)
            as Map)['settings']['cloudSync']['credentialsStored'],
        isTrue,
      );
    },
  );

  test('failed backup restore keeps the current secure credentials', () async {
    final store = AppStore();
    await store.load();
    final incoming = AppStore().exportJson();
    failWrites = true;

    expect(await store.restoreFromJson(incoming), isFalse);

    expect(savedUsername, 'legacy-user');
    expect(savedPassword, secret);
    expect(store.settings.cloudSync.username, 'legacy-user');
    expect(store.settings.cloudSync.password, secret);
    expect(store.cloudCredentialsUnavailable, isFalse);
  });

  for (final modernBinding in [false, true]) {
    test('restoring a different server does not reuse old credentials '
        'after restart (modern binding: $modernBinding)', () async {
      final cloud = _CountingCloud();
      final store = AppStore(cloud: cloud);
      await store.load();
      if (modernBinding) {
        await store.updateCloudSyncSettings(store.settings.cloudSync);
        expect(secureBinding, isNotNull);
      } else {
        expect(secureBinding, isNull);
      }
      final originalBinding = secureBinding;
      final incoming = AppStore();
      incoming.settings = incoming.settings.copyWith(
        cloudSync: const CloudSyncSettings(
          provider: CloudSyncProvider.webdav,
          serverUrl: 'https://other.example/dav/',
          autoUploadOnSave: true,
          syncOnLaunch: true,
        ),
      );

      expect(await store.restoreFromJson(incoming.exportJson()), isTrue);
      expect(store.settings.cloudSync.serverUrl, 'https://other.example/dav/');
      expect(store.settings.cloudSync.hasCredentials, isFalse);
      expect(store.cloudCredentialsUnavailable, isTrue);
      expect(store.settings.cloudSync.autoUploadOnSave, isFalse);
      expect(store.settings.cloudSync.syncOnLaunch, isFalse);
      expect(secureUsername, 'legacy-user');
      expect(securePassword, secret);
      expect(secureBinding, originalBinding);
      expect((await store.testCloudConnection()).ok, isFalse);
      expect(cloud.connectionTests, 0);

      final restarted = AppStore(cloud: cloud);
      expect((await restarted.load()).isFailure, isFalse);
      expect(restarted.settings.cloudSync.hasCredentials, isFalse);
      expect(restarted.cloudCredentialsUnavailable, isTrue);
      expect(
        restarted.cloudCredentialsUnavailableMessage,
        tr('store.cloudCredentialsReenter'),
      );
      expect((await restarted.testCloudConnection()).ok, isFalse);
      expect(cloud.connectionTests, 0);

      await restarted.updateCloudSyncSettings(
        restarted.settings.cloudSync.copyWith(
          username: 'new-server-user',
          password: 'new-server-password',
        ),
      );
      expect(restarted.cloudCredentialsUnavailable, isFalse);
      expect(secureUsername, 'new-server-user');
      expect(securePassword, 'new-server-password');
      final reconnected = AppStore(cloud: cloud);
      expect((await reconnected.load()).isFailure, isFalse);
      expect(reconnected.settings.cloudSync.username, 'new-server-user');
      expect(reconnected.settings.cloudSync.password, 'new-server-password');
      await reconnected.testCloudConnection();
      expect(cloud.connectionTests, 1);
    });
  }

  test(
    'restoring a different file on the same server retains credentials',
    () async {
      final store = AppStore();
      await store.load();
      final incoming = AppStore();
      incoming.settings = incoming.settings.copyWith(
        cloudSync: const CloudSyncSettings(
          provider: CloudSyncProvider.webdav,
          serverUrl: 'https://dav.example.com/dav/',
          remotePath: 'other-backup.json',
        ),
      );

      expect(await store.restoreFromJson(incoming.exportJson()), isTrue);
      expect(store.settings.cloudSync.remotePath, 'other-backup.json');
      expect(store.settings.cloudSync.username, 'legacy-user');
      expect(store.settings.cloudSync.password, secret);
      expect(store.cloudCredentialsUnavailable, isFalse);
    },
  );

  test(
    'failed cloud settings write restores the previous credentials',
    () async {
      final store = AppStore();
      await store.load();
      final previous = store.settings.cloudSync;
      failWrites = true;

      await expectLater(
        store.updateCloudSyncSettings(
          previous.copyWith(username: 'new-user', password: 'new-password'),
        ),
        throwsStateError,
      );

      expect(savedUsername, 'legacy-user');
      expect(savedPassword, secret);
      expect(store.settings.cloudSync.username, 'legacy-user');
      expect(store.settings.cloudSync.password, secret);
    },
  );

  test(
    'failed credential clearing restores the previous credentials',
    () async {
      final store = AppStore();
      await store.load();
      failWrites = true;

      await expectLater(store.clearCloudCredentials(), throwsStateError);

      expect(savedUsername, 'legacy-user');
      expect(savedPassword, secret);
      expect(store.settings.cloudSync.username, 'legacy-user');
      expect(store.settings.cloudSync.password, secret);
    },
  );

  test(
    'a write verification failure rolls back cloud settings on disk',
    () async {
      final store = AppStore();
      await store.load();
      corruptNextSaveEcho = true;

      await expectLater(
        store.updateCloudSyncSettings(
          store.settings.cloudSync.copyWith(
            serverUrl: 'https://other.example/dav/',
            username: 'new-user',
            password: 'new-password',
          ),
        ),
        throwsStateError,
      );

      final cloud = (jsonDecode(persistedJson) as Map)['settings']['cloudSync'];
      expect(cloud['serverUrl'], 'https://dav.example.com/dav/');
      expect(savedUsername, 'legacy-user');
      expect(savedPassword, secret);
    },
  );

  test(
    'reloading a changed server detaches existing credentials across restart',
    () async {
      final cloud = _CountingCloud();
      final store = AppStore(cloud: cloud);
      expect((await store.load()).isFailure, isFalse);
      expect(secureBinding, isNull);
      final incoming = AppStore();
      incoming.settings = incoming.settings.copyWith(
        cloudSync: const CloudSyncSettings(
          provider: CloudSyncProvider.webdav,
          serverUrl: 'https://other.example/dav/',
          syncOnLaunch: true,
          autoUploadOnSave: true,
        ),
      );
      final incomingData = jsonDecode(incoming.exportJson()) as Map;
      (incomingData['settings']['cloudSync'] as Map)['credentialsStored'] =
          true;
      incomingData['futureData'] = {'mustStay': 123};
      persistedJson = jsonEncode(incomingData);

      expect((await store.load()).isFailure, isFalse);
      expect(store.settings.cloudSync.serverUrl, 'https://other.example/dav/');
      expect(store.settings.cloudSync.hasCredentials, isFalse);
      expect(store.cloudCredentialsUnavailable, isTrue);
      expect(store.settings.cloudSync.syncOnLaunch, isFalse);
      expect(store.settings.cloudSync.autoUploadOnSave, isFalse);
      expect(conditionalWrites, 1);
      expect(jsonDecode(persistedJson)['futureData']['mustStay'], 123);
      expect(secureUsername, 'legacy-user');
      expect(securePassword, secret);
      expect((await store.testCloudConnection()).ok, isFalse);
      expect(cloud.connectionTests, 0);
      final restarted = AppStore(cloud: cloud);
      expect((await restarted.load()).isFailure, isFalse);
      expect(restarted.settings.cloudSync.hasCredentials, isFalse);
      expect(restarted.cloudCredentialsUnavailable, isTrue);
    },
  );

  test('direct import does not mix credentials across cloud servers', () {
    for (final fields in <Map<String, dynamic>>[
      {},
      {'username': 'new-user'},
      {'password': 'new-password'},
    ]) {
      final store = AppStore()
        ..settings = const AppSettings(
          cloudSync: CloudSyncSettings(
            provider: CloudSyncProvider.webdav,
            serverUrl: 'https://old.example/dav/',
            username: 'old-user',
            password: 'old-password',
          ),
        );
      final payload = AppStore().exportMap();
      (payload['settings'] as Map)['cloudSync'] = {
        'provider': 'webdav',
        'serverUrl': 'https://new.example/dav/',
        ...fields,
      };

      store.importMap(payload);
      expect(store.settings.cloudSync.username, fields['username'] ?? '');
      expect(store.settings.cloudSync.password, fields['password'] ?? '');
    }
  });

  test(
    'reloading never overwrites newer data while detaching credentials',
    () async {
      final store = AppStore();
      expect((await store.load()).isFailure, isFalse);
      final incoming = AppStore();
      incoming.settings = incoming.settings.copyWith(
        cloudSync: const CloudSyncSettings(
          provider: CloudSyncProvider.webdav,
          serverUrl: 'https://other.example/dav/',
        ),
      );
      persistedJson = incoming.exportJson();
      conditionalWriteStarted = Completer<void>();
      conditionalWriteGate = Completer<void>();
      final loading = store.load();
      await conditionalWriteStarted!.future;
      const newer = '{"version":2,"assets":[],"newer":true}';
      persistedJson = newer;
      conditionalWriteGate!.complete();

      final result = await loading;
      expect(result.isFailure, isTrue);
      expect(persistedJson, newer);
      expect(secureUsername, 'legacy-user');
      expect(securePassword, secret);
    },
  );

  test('invalid changed-server data is never rewritten during load', () async {
    final store = AppStore();
    expect((await store.load()).isFailure, isFalse);
    final incoming = AppStore();
    incoming.settings = incoming.settings.copyWith(
      cloudSync: const CloudSyncSettings(
        provider: CloudSyncProvider.webdav,
        serverUrl: 'https://other.example/dav/',
      ),
    );
    final payload = incoming.exportMap();
    payload['assets'] = [
      {'id': '', 'name': 'invalid'},
    ];
    final raw = jsonEncode(payload);
    persistedJson = raw;

    expect((await store.load()).isFailure, isTrue);
    expect(persistedJson, raw);
    expect(conditionalWrites, 0);
    expect(securePassword, secret);
  });

  test(
    'a legacy payload with different credentials is never silently replaced',
    () async {
      final store = AppStore();
      expect((await store.load()).isFailure, isFalse);
      final incoming = jsonEncode({
        'version': 2,
        'settings': {
          'cloudSync': {
            'provider': 'webdav',
            'serverUrl': 'https://dav.example.com/dav/',
            'username': 'other-user',
            'password': 'other-password',
          },
        },
        'assets': [],
      });
      persistedJson = incoming;

      final result = await store.load();
      expect(result.isFailure, isTrue);
      expect(persistedJson, incoming);
      expect(secureUsername, 'legacy-user');
      expect(securePassword, secret);
    },
  );

  test('secure clear failure restores the saved cloud settings', () async {
    final store = AppStore();
    await store.load();
    failCredentialClearOnce = true;

    await expectLater(store.clearCloudCredentials(), throwsStateError);

    final cloud = (jsonDecode(persistedJson) as Map)['settings']['cloudSync'];
    expect(cloud['credentialsStored'], isTrue);
    expect(savedUsername, 'legacy-user');
    expect(savedPassword, secret);
    expect(store.settings.cloudSync.password, secret);
  });

  test(
    'legacy credentials remain protected when secure storage is unreadable',
    () async {
      final original = persistedJson;
      failCredentialReads = true;
      final store = AppStore();

      final result = await store.load();

      expect(result.isFailure, isTrue);
      expect(result.errorCode, 'credentials_read_failed');
      expect(store.isStorageReadOnly, isTrue);
      expect(persistedJson, original);
      await expectLater(store.save(), throwsStateError);
      expect(persistedJson, original);
    },
  );

  test('secure storage accepts a whitespace-only password', () async {
    persistedJson = jsonEncode({
      'settings': {
        'cloudSync': {
          'provider': 'webdav',
          'serverUrl': 'https://dav.example.com/dav/',
          'credentialsStored': true,
        },
      },
      'assets': [],
      'wishes': [],
    });
    secureUsername = '';
    securePassword = '   ';
    final store = AppStore();

    final result = await store.load();

    expect(result.isFailure, isFalse);
    expect(store.settings.cloudSync.password, '   ');
    expect(store.settings.cloudSync.hasCredentials, isTrue);
  });

  test('cloud settings and secure credentials share a binding', () async {
    final store = AppStore();
    await store.load();

    await store.updateCloudSyncSettings(
      store.settings.cloudSync.copyWith(
        serverUrl: 'https://other.example/dav/',
        username: 'new-user',
        password: 'new-password',
      ),
    );

    final cloud = (jsonDecode(persistedJson) as Map)['settings']['cloudSync'];
    expect(savedBinding, isNotNull);
    expect(cloud['credentialBinding'], savedBinding);
    expect(persistedJson, isNot(contains('new-password')));
    final reloaded = AppStore();
    expect((await reloaded.load()).isFailure, isFalse);
    expect(reloaded.cloudCredentialsUnavailable, isFalse);
    expect(reloaded.settings.cloudSync.password, 'new-password');
    expect(reloaded.settings.cloudSync.credentialBinding, savedBinding);
  });

  test(
    'mismatched credentials cannot be used for the saved cloud endpoint',
    () async {
      persistedJson = jsonEncode({
        'settings': {
          'cloudSync': {
            'provider': 'webdav',
            'serverUrl': 'https://old.example/dav/',
            'credentialsStored': true,
            'credentialBinding': 'old-configuration',
            'autoUploadOnSave': true,
            'syncOnLaunch': true,
          },
        },
        'assets': [],
        'wishes': [],
      });
      secureUsername = 'new-user';
      securePassword = secret;
      secureBinding = 'new-configuration';
      final cloud = _CountingCloud();
      final store = AppStore(cloud: cloud);

      expect((await store.load()).isFailure, isFalse);
      expect(store.cloudCredentialsUnavailable, isTrue);
      expect(store.settings.cloudSync.hasCredentials, isFalse);
      expect((await store.uploadCloudBackup()).ok, isFalse);
      expect((await store.downloadCloudBackup()).ok, isFalse);
      expect(cloud.downloads, 0);
      await store.updateSettings(store.settings.copyWith(currencyUnit: 'USD'));
      expect(savedPassword, isNull);
      expect(
        (jsonDecode(persistedJson)
            as Map)['settings']['cloudSync']['credentialBinding'],
        'old-configuration',
      );
    },
  );

  test(
    'unavailable secure credentials do not block local edits or get erased',
    () async {
      persistedJson = jsonEncode({
        'settings': {
          'cloudSync': {
            'provider': 'webdav',
            'serverUrl': 'https://dav.example.com/dav/',
            'credentialsStored': true,
            'autoUploadOnSave': true,
            'syncOnLaunch': true,
          },
        },
        'assets': [],
        'wishes': [],
      });
      failCredentialReads = true;
      final cloud = _CountingCloud();
      final store = AppStore(cloud: cloud);

      final result = await store.load();
      expect(result.isFailure, isFalse);
      expect(store.cloudCredentialsUnavailable, isTrue);
      await Future<void>.delayed(Duration.zero);
      expect(cloud.downloads, 0);

      await store.updateSettings(store.settings.copyWith(currencyUnit: 'USD'));
      final savedCloud =
          (jsonDecode(persistedJson) as Map)['settings']['cloudSync'];
      expect(savedCloud['credentialsStored'], isTrue);
      await expectLater(
        store.updateCloudSyncSettings(store.settings.cloudSync),
        throwsStateError,
      );
      expect(clearCount, 0);
      expect((await store.testCloudConnection()).ok, isFalse);
      expect((await store.uploadCloudBackup()).ok, isFalse);
      expect((await store.downloadCloudBackup()).ok, isFalse);
      await expectLater(store.clearAllAndSeed(), throwsStateError);
      expect(clearCount, 0);

      failCredentialReads = false;
      secureUsername = 'recovered-user';
      securePassword = secret;
      final reloaded = AppStore(cloud: _CountingCloud());
      expect((await reloaded.load()).isFailure, isFalse);
      expect(reloaded.settings.currencyUnit, 'USD');
      expect(reloaded.settings.cloudSync.password, secret);
      expect(reloaded.cloudCredentialsUnavailable, isFalse);
    },
  );

  test(
    'importing a backup without cloud settings keeps unreadable credentials',
    () async {
      final store = AppStore();
      store.importMap({
        'settings': {
          'cloudSync': {
            'provider': 'webdav',
            'serverUrl': 'https://dav.example.com/dav/',
            'credentialsStored': true,
          },
        },
      });
      expect(store.cloudCredentialsUnavailable, isTrue);

      store.importMap(AppStore().exportMap());
      expect(store.cloudCredentialsUnavailable, isTrue);
      expect(
        (store.exportMap()['settings']
            as Map)['cloudSync']['credentialsStored'],
        isTrue,
      );

      await store.clearCloudCredentials();
      expect(clearCount, 1);
      expect(store.cloudCredentialsUnavailable, isFalse);
    },
  );

  test(
    'legacy snapshot credentials are removed without losing snapshot data',
    () async {
      const nestedSecret = 'nested-password-never-exported';
      final nested = {
        'settings': {
          'cloudSync': {
            'provider': 'webdav',
            'serverUrl': 'https://dav.example.com/dav/',
            'username': 'old-user',
            'password': nestedSecret,
          },
        },
        'assets': [],
        'wishes': [
          {
            'id': 'wish-in-snapshot',
            'name': 'Camera',
            'note': 'The word password is part of this note.',
          },
        ],
      };
      persistedJson = jsonEncode({
        'settings': {
          'cloudSync': {'provider': 'off'},
        },
        'assets': [],
        'wishes': [],
        'snapshots': [
          {
            'id': 'legacy-snapshot',
            'label': 'Saved state',
            'createdAt': '2026-08-12T00:00:00Z',
            'payload': jsonEncode(nested),
          },
        ],
      });
      final store = AppStore();

      final result = await store.load();

      expect(result.isFailure, isFalse);
      expect(persistedJson, isNot(contains(nestedSecret)));
      expect(store.exportJson(), isNot(contains(nestedSecret)));
      expect(store.lastValidatedSnapshot, isNot(contains(nestedSecret)));
      final snapshot = jsonDecode(store.snapshots.single.payload) as Map;
      expect((snapshot['wishes'] as List).single['id'], 'wish-in-snapshot');
      expect(
        (snapshot['wishes'] as List).single['note'],
        'The word password is part of this note.',
      );
      expect(
        (snapshot['settings']['cloudSync'] as Map).containsKey('password'),
        isFalse,
      );
    },
  );

  test('escaped credential keys in old snapshots are redacted', () async {
    const rawSnapshot =
        r'{"settings":{"cloudSync":{"passw\u006frd":"escaped-secret"}},"assets":[]}';
    persistedJson = jsonEncode({
      'settings': {
        'cloudSync': {'provider': 'off'},
      },
      'assets': [],
      'snapshots': [
        {'id': 'old', 'label': 'Old', 'payload': rawSnapshot},
      ],
    });
    final store = AppStore();

    expect((await store.load()).isFailure, isFalse);
    expect(store.hasUnsafeSnapshots, isFalse);
    expect(store.exportBackupJson(), isNot(contains('escaped-secret')));
    expect(persistedJson, isNot(contains('escaped-secret')));
  });

  test(
    'a damaged snapshot is preserved locally and blocked from backups',
    () async {
      const native = MethodChannel('valora/native');
      var scheduled = 0;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(native, (call) async {
            if (call.method == 'enqueueCloudBackup') scheduled++;
            return true;
          });
      addTearDown(
        () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(native, null),
      );
      const damaged = '{"settings":{"cloudSync":{"password":"old-secret"';
      persistedJson = jsonEncode({
        'settings': {
          'cloudSync': {
            'provider': 'webdav',
            'serverUrl': 'https://example.com/dav/',
            'autoUploadOnSave': true,
          },
        },
        'assets': [],
        'snapshots': [
          {'id': 'damaged', 'label': 'Damaged', 'payload': damaged},
        ],
      });
      final cloud = _CountingCloud();
      final store = AppStore(cloud: cloud);

      expect((await store.load()).isFailure, isFalse);
      expect(store.snapshots.single.payload, damaged);
      expect(store.hasUnsafeSnapshots, isTrue);
      expect(store.exportBackupJson, throwsStateError);
      expect((await store.uploadCloudBackup()).ok, isFalse);
      await store.save();
      expect(scheduled, 0);
      expect(cloud.uploads, 0);
      expect(store.snapshots.single.payload, damaged);

      await store.deleteSnapshot('damaged');
      expect(store.hasUnsafeSnapshots, isFalse);
      expect(store.exportBackupJson(), isNot(contains('old-secret')));
      expect(scheduled, 1);
    },
  );

  test('nested legacy snapshots are recursively stripped of credentials', () {
    const nestedSecret = 'deep-legacy-password';
    final inner = jsonEncode({
      'settings': {
        'cloudSync': {'username': 'old-user', 'password': nestedSecret},
      },
      'assets': [],
    });
    final outer = jsonEncode({
      'snapshots': [
        {'id': 'inner', 'payload': inner},
      ],
    });
    final store = AppStore();
    store.importMap({
      'snapshots': [
        {'id': 'outer', 'payload': outer},
      ],
    });

    expect(store.exportJson(), isNot(contains(nestedSecret)));
    final restoredOuter = jsonDecode(store.snapshots.single.payload) as Map;
    final restoredInner = jsonDecode(
      (restoredOuter['snapshots'] as List).single['payload'] as String,
    ) as Map;
    expect(
      (restoredInner['settings']['cloudSync'] as Map).containsKey('password'),
      isFalse,
    );
  });

  test(
    'restoring legacy JSON keeps the device’s secure cloud credentials',
    () async {
      final store = AppStore();
      await store.load();
      final incoming = jsonEncode({
        'settings': {
          'cloudSync': {
            'provider': 'webdav',
            'serverUrl': 'https://dav.example.com/dav/',
            'username': 'other-user',
            'password': 'other-password',
          },
        },
        'assets': [],
        'wishes': [],
      });

      expect(await store.restoreFromJson(incoming), isTrue);
      expect(store.settings.cloudSync.username, 'legacy-user');
      expect(store.settings.cloudSync.password, secret);
      expect(savedUsername, 'legacy-user');
      expect(savedPassword, secret);
      expect(store.exportJson(), isNot(contains('other-password')));
    },
  );

  test(
    'restoring a different endpoint disables automatic cloud requests',
    () async {
      final store = AppStore();
      await store.load();
      final incoming = jsonEncode({
        'settings': {
          'cloudSync': {
            'provider': 'webdav',
            'serverUrl': 'https://other.example/dav/',
            'autoUploadOnSave': true,
            'syncOnLaunch': true,
          },
        },
      });

      expect(await store.restoreFromJson(incoming), isTrue);
      expect(store.settings.cloudSync.serverUrl, 'https://other.example/dav/');
      expect(store.settings.cloudSync.autoUploadOnSave, isFalse);
      expect(store.settings.cloudSync.syncOnLaunch, isFalse);
      expect(store.settings.cloudSync.hasCredentials, isFalse);
      expect(store.cloudCredentialsUnavailable, isTrue);
      expect(savedPassword, secret);
    },
  );
}
