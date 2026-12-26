import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:valora_assets/main.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('valora/local_store');
  const oldCloud = CloudSyncSettings(
    provider: CloudSyncProvider.webdav,
    serverUrl: 'https://old.example/dav/',
    remotePath: 'backup.json',
    username: 'alice',
    password: 'secret',
    credentialBinding: 'old-binding',
    remoteEtag: '"stale-v1"',
    remoteContentHash: 'stale-hash',
  );
  const newCloud = CloudSyncSettings(
    provider: CloudSyncProvider.webdav,
    serverUrl: 'https://new.example/dav/',
    remotePath: 'backup.json',
    username: 'bob',
    password: 'new-secret',
  );
  String key(Map<Object?, Object?> args) => [
    args['provider'],
    args['serverUrl'],
    args['remotePath'],
    args['username'],
  ].join('|');
  String cloudKey(CloudSyncSettings cloud) => key({
    'provider': cloud.provider.name,
    'serverUrl': cloud.serverUrl,
    'remotePath': cloud.remotePath,
    'username': cloud.username,
  });

  late Map<String, Map<String, dynamic>> metadata;
  late Map<String, int> revisions;
  var persisted = '';
  var failNextWrite = false;
  var failNextCredentialSave = false;
  var failNextCredentialClear = false;
  String? failTakeIdentity;
  String? failRestoreIdentity;
  var credentialSaveCalls = 0;
  Completer<void>? clearStarted;
  Completer<void>? clearGate;
  Completer<void>? rollbackCredentialsStarted;
  Completer<void>? rollbackCredentialsGate;

  setUp(() {
    metadata = {
      cloudKey(oldCloud): {'remoteEtag': '"background-v2"'},
      cloudKey(newCloud): {'remoteEtag': '"other-v9"'},
    };
    revisions = {};
    persisted = '';
    failNextWrite = false;
    failNextCredentialSave = false;
    failNextCredentialClear = false;
    failTakeIdentity = null;
    failRestoreIdentity = null;
    credentialSaveCalls = 0;
    clearStarted = null;
    clearGate = null;
    rollbackCredentialsStarted = null;
    rollbackCredentialsGate = null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          final args = (call.arguments as Map<Object?, Object?>?) ?? {};
          final identity = key(args);
          switch (call.method) {
            case 'loadCloudMetadata':
              return metadata[identity] == null
                  ? null
                  : jsonEncode(metadata[identity]);
            case 'clearCloudMetadata':
              metadata.remove(identity);
              revisions[identity] = (revisions[identity] ?? 0) + 1;
              return true;
            case 'takeCloudMetadata':
              if (identity == failTakeIdentity) {
                throw PlatformException(code: 'storage_write_failed');
              }
              final previous = metadata.remove(identity);
              final revision = (revisions[identity] ?? 0) + 1;
              revisions[identity] = revision;
              return jsonEncode({'revision': revision, 'metadata': previous});
            case 'restoreTakenCloudMetadata':
              if (identity == failRestoreIdentity) {
                throw PlatformException(code: 'storage_write_failed');
              }
              if (revisions[identity] == args['revision'] &&
                  !metadata.containsKey(identity) &&
                  args['metadata'] is String) {
                metadata[identity] = Map<String, dynamic>.from(
                  jsonDecode(args['metadata'] as String) as Map,
                );
              }
              return true;
            case 'saveCredentials':
              credentialSaveCalls++;
              if (rollbackCredentialsGate != null) {
                rollbackCredentialsStarted?.complete();
                await rollbackCredentialsGate!.future;
              }
              if (failNextCredentialSave) {
                failNextCredentialSave = false;
                throw PlatformException(code: 'credentials_write_failed');
              }
              return true;
            case 'clearCredentials':
              if (clearGate != null) {
                clearStarted?.complete();
                await clearGate!.future;
              }
              if (failNextCredentialClear) {
                failNextCredentialClear = false;
                throw PlatformException(code: 'credentials_clear_failed');
              }
              return true;
            case 'saveJson':
              if (failNextWrite) {
                failNextWrite = false;
                throw PlatformException(code: 'storage_write_failed');
              }
              persisted = args['json'] as String;
              return true;
            case 'loadJson':
              return {'status': 'success', 'json': persisted};
            case 'markValidated':
              return true;
          }
          return null;
        });
  });

  tearDown(
    () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null),
  );

  for (final action in ['reset', 'clear credentials', 'switch account']) {
    test('$action restores cached cursors after failure', () async {
      final store = AppStore();
      store.settings = store.settings.copyWith(cloudSync: oldCloud);
      switch (action) {
        case 'reset':
          failNextWrite = true;
        case 'clear credentials':
          failNextCredentialClear = true;
        case 'switch account':
          failNextCredentialSave = true;
      }
      final operation = switch (action) {
        'reset' => store.clearAllAndSeed(),
        'clear credentials' => store.clearCloudCredentials(),
        _ => store.updateCloudSyncSettings(newCloud),
      };

      await expectLater(operation, throwsA(anything));
      expect(metadata[cloudKey(oldCloud)]?['remoteEtag'], '"background-v2"');
      expect(metadata[cloudKey(newCloud)]?['remoteEtag'], '"other-v9"');
      expect(store.settings.cloudSync.serverUrl, oldCloud.serverUrl);
    });
  }

  test(
    'rollback does not overwrite a newer cursor written after the clear',
    () async {
      final store = AppStore();
      store.settings = store.settings.copyWith(cloudSync: oldCloud);
      failNextCredentialClear = true;
      clearStarted = Completer<void>();
      clearGate = Completer<void>();
      final clearing = store.clearCloudCredentials();
      final failed = expectLater(clearing, throwsA(anything));
      await clearStarted!.future;
      metadata[cloudKey(oldCloud)] = {'remoteEtag': '"newer-v3"'};
      clearGate!.complete();
      await failed;

      expect(metadata[cloudKey(oldCloud)]?['remoteEtag'], '"newer-v3"');
    },
  );

  test(
    'the cursor is restored before waiting on credential rollback',
    () async {
      final store = AppStore();
      store.settings = store.settings.copyWith(cloudSync: oldCloud);
      failNextCredentialClear = true;
      rollbackCredentialsStarted = Completer<void>();
      rollbackCredentialsGate = Completer<void>();
      final clearing = store.clearCloudCredentials();
      final failed = expectLater(clearing, throwsA(anything));
      await rollbackCredentialsStarted!.future;
      final visibleDuringRollback = metadata[cloudKey(oldCloud)]?['remoteEtag'];
      rollbackCredentialsGate!.complete();
      await failed;

      expect(visibleDuringRollback, '"background-v2"');
    },
  );

  test('credential rollback still runs if restoring metadata fails', () async {
    final store = AppStore();
    store.settings = store.settings.copyWith(cloudSync: oldCloud);
    failNextCredentialClear = true;
    failRestoreIdentity = cloudKey(oldCloud);

    await expectLater(store.clearCloudCredentials(), throwsStateError);
    expect(credentialSaveCalls, 1);
    expect(store.settings.cloudSync.password, oldCloud.password);
    expect(
      (jsonDecode(persisted) as Map)['settings']['cloudSync']['serverUrl'],
      oldCloud.serverUrl,
    );
  });

  test(
    'a failure clearing the second account restores the first account',
    () async {
      final store = AppStore();
      store.settings = store.settings.copyWith(cloudSync: oldCloud);
      failTakeIdentity = cloudKey(newCloud);

      await expectLater(
        store.updateCloudSyncSettings(newCloud),
        throwsA(anything),
      );
      expect(metadata[cloudKey(oldCloud)]?['remoteEtag'], '"background-v2"');
      expect(metadata[cloudKey(newCloud)]?['remoteEtag'], '"other-v9"');
      expect(store.settings.cloudSync.serverUrl, oldCloud.serverUrl);
    },
  );

  test(
    'failed anonymous credential clearing restores its cursor once',
    () async {
      final anonymous = oldCloud.copyWith(clearCredentials: true);
      final store = AppStore();
      store.settings = store.settings.copyWith(cloudSync: anonymous);
      metadata[cloudKey(anonymous)] = {'remoteEtag': '"anonymous-v4"'};
      failNextWrite = true;

      await expectLater(store.clearCloudCredentials(), throwsA(anything));
      expect(metadata[cloudKey(anonymous)]?['remoteEtag'], '"anonymous-v4"');
    },
  );

  test('rollback does not undo a later clear of the same cursor', () async {
    final store = AppStore();
    store.settings = store.settings.copyWith(cloudSync: oldCloud);
    failNextCredentialClear = true;
    clearStarted = Completer<void>();
    clearGate = Completer<void>();
    final clearing = store.clearCloudCredentials();
    final failed = expectLater(clearing, throwsA(anything));
    await clearStarted!.future;
    final identity = cloudKey(oldCloud);
    revisions[identity] = (revisions[identity] ?? 0) + 1;
    clearGate!.complete();
    await failed;

    expect(metadata.containsKey(identity), isFalse);
  });

  test('successful credential clearing removes the old cursor', () async {
    final store = AppStore();
    store.settings = store.settings.copyWith(cloudSync: oldCloud);
    await store.clearCloudCredentials();
    expect(metadata.containsKey(cloudKey(oldCloud)), isFalse);
  });
}
