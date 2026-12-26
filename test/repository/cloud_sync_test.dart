import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:valora_assets/main.dart';

class _RealHttpOverrides extends HttpOverrides {
  HttpClient createRealClient(SecurityContext? context) =>
      super.createHttpClient(context);
}

class _RecordingCloud extends CloudSyncService {
  CloudSyncSettings? uploadedSettings;
  String? uploadedJson;

  @override
  Future<CloudSyncResult> upload(
    CloudSyncSettings settings,
    String json,
  ) async {
    uploadedSettings = settings;
    uploadedJson = json;
    return const CloudSyncResult(ok: false, message: 'test');
  }
}

class _BlockingSuccessfulCloud extends CloudSyncService {
  final started = Completer<void>();
  final gate = Completer<void>();
  int calls = 0;

  @override
  Future<CloudSyncResult> upload(
    CloudSyncSettings settings,
    String json,
  ) async {
    calls++;
    if (calls == 1) {
      started.complete();
      await gate.future;
    }
    return const CloudSyncResult(
      ok: true,
      message: 'uploaded',
      etag: '"new"',
      contentHash: 'new-hash',
    );
  }
}

Future<T> _withRealHttp<T>(Future<T> Function() body) {
  final overrides = _RealHttpOverrides();
  return HttpOverrides.runZoned(
    body,
    createHttpClient: overrides.createRealClient,
  );
}

class _FakeWebDav {
  HttpServer? _server;
  String body = '';
  String etag = '"v1"';
  int putCount = 0;
  int headCount = 0;
  int getCount = 0;
  int requestCount = 0;
  String? lastAuthorization;
  bool requireAuth = false;
  int propfindStatus = 207;
  bool omitPutEtag = false;
  String? bodyAfterPut;
  DateTime? lastModified;
  Completer<void>? getStarted;
  Completer<void>? getGate;
  Completer<void>? putApplied;
  Completer<void>? putResponseGate;

  Future<CloudSyncSettings> start() async {
    _server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    unawaited(_server!.forEach(_handle));
    return CloudSyncSettings(
      provider: CloudSyncProvider.customWebdav,
      serverUrl: 'http://127.0.0.1:${_server!.port}/dav/',
      username: 'user',
      password: 'password',
      remotePath: 'backup.json',
    );
  }

  Future<void> _handle(HttpRequest request) async {
    requestCount++;
    final auth = request.headers.value(HttpHeaders.authorizationHeader);
    lastAuthorization = auth;
    if (requireAuth && auth == null) {
      request.response.statusCode = HttpStatus.unauthorized;
      await request.response.close();
      return;
    }
    switch (request.method) {
      case 'HEAD':
        headCount += 1;
        if (body.isEmpty) {
          request.response.statusCode = HttpStatus.notFound;
        } else {
          request.response.statusCode = HttpStatus.ok;
          request.response.headers.set(HttpHeaders.etagHeader, etag);
        }
        await request.response.close();
        return;
      case 'PUT':
        putCount += 1;
        final ifMatch = request.headers.value(HttpHeaders.ifMatchHeader);
        final ifNoneMatch = request.headers.value(
          HttpHeaders.ifNoneMatchHeader,
        );
        if (body.isNotEmpty && ifMatch != etag) {
          request.response.statusCode = HttpStatus.preconditionFailed;
          await request.response.close();
          return;
        }
        if (body.isEmpty && ifNoneMatch != '*') {
          request.response.statusCode = HttpStatus.preconditionFailed;
          await request.response.close();
          return;
        }
        final bytes = await request.fold<List<int>>(
          <int>[],
          (buffer, chunk) => buffer..addAll(chunk),
        );
        body = utf8.decode(bytes);
        etag = '"v${putCount + 1}"';
        if (bodyAfterPut != null) {
          body = bodyAfterPut!;
          etag = '"changed-after-put"';
        }
        request.response.statusCode = HttpStatus.noContent;
        if (!omitPutEtag) {
          request.response.headers.set(HttpHeaders.etagHeader, etag);
        }
        final gate = putResponseGate;
        putResponseGate = null;
        if (putApplied?.isCompleted == false) putApplied!.complete();
        if (gate != null) await gate.future;
        await request.response.close();
        return;
      case 'GET':
        getCount += 1;
        if (getStarted?.isCompleted == false) getStarted!.complete();
        if (getGate != null) await getGate!.future;
        if (body.isEmpty) {
          request.response.statusCode = HttpStatus.notFound;
        } else {
          request.response.statusCode = HttpStatus.ok;
          request.response.headers.set(HttpHeaders.etagHeader, etag);
          if (lastModified != null) {
            request.response.headers.set(
              HttpHeaders.lastModifiedHeader,
              HttpDate.format(lastModified!),
            );
          }
          request.response.add(utf8.encode(body));
        }
        await request.response.close();
        return;
      case 'PROPFIND':
        request.response.statusCode = propfindStatus;
        await request.response.close();
        return;
      default:
        request.response.statusCode = HttpStatus.methodNotAllowed;
        await request.response.close();
    }
  }

  Future<void> close() async {
    await _server?.close(force: true);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'an unsafe snapshot added while reading status is not uploaded',
    () async {
      const channel = MethodChannel('valora/local_store');
      final statusStarted = Completer<void>();
      final statusGate = Completer<Object?>();
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
            if (call.method == 'loadCloudBackupStatus') {
              statusStarted.complete();
              return statusGate.future;
            }
            return null;
          });
      addTearDown(
        () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, null),
      );
      final cloud = _RecordingCloud();
      final store = AppStore(cloud: cloud);
      store.settings = store.settings.copyWith(
        cloudSync: const CloudSyncSettings(
          provider: CloudSyncProvider.webdav,
          serverUrl: 'https://example.com/dav/',
        ),
      );

      final upload = store.uploadCloudBackup();
      await statusStarted.future;
      store.snapshots.add(
        SnapshotRecord(
          id: 'unsafe',
          label: 'Unsafe',
          payload: jsonEncode({
            'settings': {
              'cloudSync': {'password': 'must-not-leave-device'},
            },
          }),
          createdAt: DateTime.utc(2026),
        ),
      );
      statusGate.complete(<String, Object?>{});

      expect((await upload).ok, isFalse);
      expect(cloud.uploadedJson, isNull);
    },
  );

  test('unrelated cloud switches retain the current backup warning', () async {
    const channel = MethodChannel('valora/local_store');
    var persisted = '';
    String? vaultBinding;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          final args = call.arguments as Map<Object?, Object?>?;
          switch (call.method) {
            case 'loadCloudBackupStatus':
              return args?['credentialBinding'] == 'existing-binding'
                  ? {'state': 'conflict', 'token': 'existing-error'}
                  : <String, Object?>{};
            case 'saveCredentials':
              vaultBinding = args?['binding'] as String?;
              return true;
            case 'saveJson':
              persisted = args?['json'] as String;
              return true;
            case 'loadJson':
              return {'status': 'success', 'json': persisted};
            case 'markValidated':
            case 'clearCloudMetadata':
              return true;
          }
          return null;
        });
    addTearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null),
    );
    final store = AppStore();
    store.settings = store.settings.copyWith(
      cloudSync: const CloudSyncSettings(
        provider: CloudSyncProvider.webdav,
        serverUrl: 'https://example.com/dav/',
        username: 'alice',
        password: 'original-password',
        credentialBinding: 'existing-binding',
        autoUploadOnSave: true,
      ),
    );

    await store.setCloudSyncOnLaunch(true);
    final status = await const LocalSqliteStorage().loadCloudBackupStatus(
      store.settings.cloudSync,
    );
    expect(store.settings.cloudSync.credentialBinding, 'existing-binding');
    expect(vaultBinding, 'existing-binding');
    expect(status?['state'], 'conflict');

    await store.updateCloudSyncSettings(
      store.settings.cloudSync.copyWith(password: 'new-password'),
    );
    expect(
      store.settings.cloudSync.credentialBinding,
      isNot('existing-binding'),
    );
    expect(vaultBinding, store.settings.cloudSync.credentialBinding);
  });

  test(
    'background and foreground backups use the same saved payload',
    () async {
      const channel = MethodChannel('valora/local_store');
      var persisted = '';
      String? backgroundPayload;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
            switch (call.method) {
              case 'saveJson':
                final args = call.arguments as Map<Object?, Object?>;
                persisted = args['json'] as String;
                backgroundPayload = args['cloudJson'] as String?;
                return true;
              case 'loadJson':
                return {'status': 'success', 'json': persisted};
              case 'markValidated':
                return true;
            }
            return null;
          });
      addTearDown(
        () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, null),
      );
      final cloud = _RecordingCloud();
      final store = AppStore(cloud: cloud);
      store.settings = store.settings.copyWith(
        currencyUnit: 'USD',
        cloudSync: const CloudSyncSettings(
          provider: CloudSyncProvider.webdav,
          serverUrl: 'https://example.com/dav/',
          username: 'user',
          password: 'secret',
          remoteEtag: '"old"',
          remoteContentHash: 'old-hash',
        ),
      );
      store.snapshots.add(
        SnapshotRecord(
          id: 'unicode',
          label: '历史 📷',
          payload: jsonEncode({
            'note': '引号 "、斜线 \\ 和换行\n',
            'number': 0.000000125,
          }),
          createdAt: DateTime.utc(2026),
        ),
      );

      await store.save();
      await store.uploadCloudBackup();

      expect(backgroundPayload, isNotNull);
      expect(backgroundPayload, cloud.uploadedJson);
      final local = jsonDecode(persisted) as Map;
      final backup = jsonDecode(backgroundPayload!) as Map;
      expect(local, contains('reminders'));
      expect(backup, isNot(contains('reminders')));
      final backupCloud = (backup['settings'] as Map)['cloudSync'] as Map;
      expect(backupCloud, isNot(contains('remoteEtag')));
      expect(backupCloud, isNot(contains('remoteContentHash')));
      expect(backgroundPayload, isNot(contains('secret')));

      store.snapshots.add(
        SnapshotRecord(
          id: 'damaged',
          label: 'Damaged',
          payload: '{invalid',
          createdAt: DateTime.utc(2026),
        ),
      );
      await store.save();
      expect(backgroundPayload, isNull);

      store.snapshots.clear();
      store.settings = store.settings.copyWith(
        cloudSync: const CloudSyncSettings(),
      );
      await store.save();
      expect(backgroundPayload, isNull);
    },
  );

  test('a manual success cannot erase a newer background failure', () async {
    const channel = MethodChannel('valora/local_store');
    var persisted = '';
    var status = <String, Object?>{'state': 'conflict', 'token': 'old'};
    final clearedTokens = <String>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          final args = call.arguments as Map<Object?, Object?>?;
          switch (call.method) {
            case 'loadCloudBackupStatus':
              return Map<String, Object?>.from(status);
            case 'clearCloudBackupStatus':
              final token = args?['token'] as String;
              clearedTokens.add(token);
              if (status['token'] == token) status = {};
              return true;
            case 'saveJson':
              persisted = args?['json'] as String;
              return true;
            case 'loadJson':
              return {'status': 'success', 'json': persisted};
            case 'markValidated':
            case 'saveCloudMetadata':
              return true;
          }
          return null;
        });
    addTearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null),
    );
    final cloud = _BlockingSuccessfulCloud();
    final store = AppStore(cloud: cloud);
    store.settings = store.settings.copyWith(
      cloudSync: const CloudSyncSettings(
        provider: CloudSyncProvider.webdav,
        serverUrl: 'https://example.com/dav/',
        credentialBinding: 'binding',
      ),
    );

    final firstUpload = store.uploadCloudBackup();
    await cloud.started.future;
    status = {'state': 'conflict', 'token': 'new'};
    cloud.gate.complete();
    expect((await firstUpload).ok, isTrue);
    expect(clearedTokens, ['old']);
    expect(status['token'], 'new');

    expect((await store.uploadCloudBackup()).ok, isTrue);
    expect(clearedTokens, ['old', 'new']);
    expect(status, isEmpty);
  });

  test(
    'first upload uses If-None-Match and records a content summary',
    () async {
      final server = _FakeWebDav();
      final settings = await server.start();
      addTearDown(server.close);
      const service = CloudSyncService.test();
      const json = '{"assets":[],"wishes":[],"categories":[],"tags":[]}';

      final result = await _withRealHttp(() => service.upload(settings, json));

      expect(result.ok, isTrue);
      expect(result.contentHash, isNotEmpty);
      expect(result.remoteSummary?.assets, 0);
      expect(server.putCount, 1);
      expect(server.body, json);
    },
  );

  test(
    'foreground WebDAV trims the username but preserves the password',
    () async {
      final server = _FakeWebDav()..requireAuth = true;
      final settings = (await server.start()).copyWith(
        username: '  user  ',
        password: ' pass word ',
      );
      addTearDown(server.close);

      final result = await _withRealHttp(
        () => const CloudSyncService.test().upload(
          settings,
          '{"assets":[],"wishes":[]}',
        ),
      );

      expect(result.ok, isTrue);
      expect(
        server.lastAuthorization,
        'Basic ${base64Encode(utf8.encode('user: pass word '))}',
      );
    },
  );

  test('WebDAV connection test does not treat redirects as success', () async {
    final server = _FakeWebDav();
    final settings = await server.start();
    addTearDown(server.close);
    const service = CloudSyncService.test();

    expect((await _withRealHttp(() => service.test(settings))).ok, isTrue);
    for (final status in [301, 302]) {
      server.propfindStatus = status;
      final result = await _withRealHttp(() => service.test(settings));
      expect(result.ok, isFalse, reason: 'HTTP $status is not followed');
      expect(result.statusCode, status);
    }
  });

  test(
    'unchanged upload is skipped and an ETag mismatch becomes a conflict',
    () async {
      final server = _FakeWebDav();
      final settings = await server.start();
      addTearDown(server.close);
      const service = CloudSyncService.test();
      const json = '{"assets":[],"wishes":[],"categories":[],"tags":[]}';

      final first = await _withRealHttp(() => service.upload(settings, json));
      final remembered = settings.copyWith(
        remoteEtag: first.etag,
        remoteContentHash: first.contentHash,
      );
      final skipped = await _withRealHttp(
        () => service.upload(remembered, json),
      );
      expect(skipped.ok, isTrue);
      expect(skipped.skipped, isTrue);
      expect(server.putCount, 1);

      server.etag = '"changed-on-another-device"';
      final conflict = await _withRealHttp(
        () => service.upload(remembered, '{"assets":[1]}'),
      );
      expect(conflict.ok, isFalse);
      expect(conflict.conflict, isTrue);
      expect(conflict.statusCode, 412);
      expect(server.putCount, 1);
    },
  );

  test(
    'matching content hash alone cannot prove the remote is unchanged',
    () async {
      final server = _FakeWebDav();
      final settings = await server.start();
      addTearDown(server.close);
      const json = '{"assets":[],"wishes":[]}';
      const service = CloudSyncService.test();
      final uploaded = await _withRealHttp(
        () => service.upload(settings, json),
      );
      server.body = '{"assets":[{"id":"other"}],"wishes":[]}';
      server.etag = '"changed"';

      final result = await _withRealHttp(
        () => service.upload(
          settings.copyWith(remoteContentHash: uploaded.contentHash),
          json,
        ),
      );

      expect(result.skipped, isFalse);
      expect(result.conflict, isTrue);
      expect(server.putCount, 1);
    },
  );

  test(
    'upload discovers a missing response ETag by verifying remote bytes',
    () async {
      final server = _FakeWebDav()..omitPutEtag = true;
      final settings = await server.start();
      addTearDown(server.close);
      const json = '{"assets":[],"wishes":[]}';

      final result = await _withRealHttp(
        () => const CloudSyncService.test().upload(settings, json),
      );

      expect(result.ok, isTrue);
      expect(result.etag, server.etag);
      expect(server.getCount, 1);
    },
  );

  test('a changed remote is not adopted during upload verification', () async {
    final server = _FakeWebDav()
      ..omitPutEtag = true
      ..bodyAfterPut = '{"assets":[{"id":"other"}],"wishes":[]}';
    final settings = await server.start();
    addTearDown(server.close);

    final result = await _withRealHttp(
      () => const CloudSyncService.test().upload(
        settings,
        '{"assets":[],"wishes":[]}',
      ),
    );

    expect(result.ok, isFalse);
    expect(result.conflict, isTrue);
    expect(result.etag, '"changed-after-put"');
  });

  test(
    'download validates JSON and rejects insecure non-loopback endpoints',
    () async {
      final server = _FakeWebDav()..body = '{"assets":[],"wishes":[]}';
      final settings = await server.start();
      addTearDown(server.close);
      const service = CloudSyncService.test();

      final downloaded = await _withRealHttp(() => service.download(settings));
      expect(downloaded.ok, isTrue);
      expect(downloaded.payload, contains('assets'));
      expect(downloaded.remoteSummary?.wishes, 0);

      final unsafe = await const CloudSyncService().download(
        settings.copyWith(serverUrl: 'http://example.com/dav/'),
      );
      expect(unsafe.ok, isFalse);
    },
  );

  test('remote paths cannot redirect credentials to another server', () async {
    final configured = _FakeWebDav();
    final attacker = _FakeWebDav()..body = '{"assets":[],"wishes":[]}';
    final settings = await configured.start();
    final attackerSettings = await attacker.start();
    addTearDown(configured.close);
    addTearDown(attacker.close);

    final result = await _withRealHttp(
      () => const CloudSyncService.test().download(
        settings.copyWith(
          remotePath: '${attackerSettings.serverUrl}backup.json',
        ),
      ),
    );

    expect(result.ok, isFalse);
    expect(attacker.getCount, 0);
    expect(attacker.lastAuthorization, isNull);

    for (final path in [
      '//attacker.example/backup.json',
      '../backup.json',
      '%2e%2e/backup.json',
      r'folder\backup.json',
      'backup.json?redirect=elsewhere',
    ]) {
      final invalid = await _withRealHttp(
        () => const CloudSyncService.test().download(
          settings.copyWith(remotePath: path),
        ),
      );
      expect(invalid.ok, isFalse, reason: path);
    }
    expect(configured.getCount, 0);
  });

  test('parses the standard HTTP Last-Modified date', () async {
    final server = _FakeWebDav()
      ..body = '{"assets":[],"wishes":[]}'
      ..lastModified = DateTime.utc(2026, 8, 12, 10, 30);
    final settings = await server.start();
    addTearDown(server.close);

    final result = await _withRealHttp(
      () => const CloudSyncService.test().download(settings),
    );

    expect(result.ok, isTrue);
    expect(result.remoteLastModifiedAt, server.lastModified);
  });

  test('a missing cloud backup reports its HTTP status', () async {
    final server = _FakeWebDav();
    final settings = await server.start();
    addTearDown(server.close);

    final result = await _withRealHttp(
      () => const CloudSyncService.test().download(settings),
    );

    expect(result.ok, isFalse);
    expect(result.statusCode, 404);
  });

  test('silent sync accepts unchanged data but detects local edits', () async {
    final server = _FakeWebDav();
    final cloudSettings = await server.start();
    addTearDown(server.close);
    const channel = MethodChannel('valora/local_store');
    var persistedJson = '';
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          if (call.method == 'saveJson') {
            persistedJson =
                (call.arguments as Map<Object?, Object?>)['json'] as String;
            return true;
          }
          if (call.method == 'loadJson') {
            return {'status': 'success', 'json': persistedJson};
          }
          if (call.method == 'markValidated') return true;
          return null;
        });
    addTearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null),
    );
    final store = AppStore(cloud: const CloudSyncService.test());
    store.settings = store.settings.copyWith(cloudSync: cloudSettings);

    final uploaded = await _withRealHttp(() => store.uploadCloudBackup());
    expect(uploaded.ok, isTrue);
    final repeated = await _withRealHttp(() => store.uploadCloudBackup());
    expect(repeated.ok, isTrue);
    expect(repeated.skipped, isTrue);
    expect(server.putCount, 1);
    final unchanged = await _withRealHttp(
      () => store.downloadCloudBackup(silent: true),
    );
    expect(unchanged.ok, isTrue);
    expect(unchanged.conflict, isFalse);

    store.settings = store.settings.copyWith(currencyUnit: 'USD');
    final changed = await _withRealHttp(
      () => store.downloadCloudBackup(silent: true),
    );
    expect(changed.conflict, isTrue);
    expect(store.settings.currencyUnit, 'USD');
  });

  test(
    'a background upload does not leave foreground sync using a stale ETag',
    () async {
      final server = _FakeWebDav();
      final cloudSettings = await server.start();
      addTearDown(server.close);
      const channel = MethodChannel('valora/local_store');
      var persistedJson = '';
      Map<String, dynamic>? metadata;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
            switch (call.method) {
              case 'saveJson':
                persistedJson =
                    (call.arguments as Map<Object?, Object?>)['json'] as String;
                return true;
              case 'loadJson':
                return {'status': 'success', 'json': persistedJson};
              case 'markValidated':
                return true;
              case 'loadCloudMetadata':
                return metadata == null ? null : jsonEncode(metadata);
              case 'saveCloudMetadata':
                final args = call.arguments as Map<Object?, Object?>;
                metadata = Map<String, dynamic>.from(
                  jsonDecode(args['json'] as String),
                );
                return true;
            }
            return null;
          });
      addTearDown(
        () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, null),
      );
      final store = AppStore(cloud: const CloudSyncService.test());
      store.settings = store.settings.copyWith(cloudSync: cloudSettings);
      expect((await _withRealHttp(() => store.uploadCloudBackup())).ok, isTrue);

      // Simulate WorkManager finishing a later conditional upload while the
      // Flutter store remains alive with its older in-memory sync metadata.
      server.etag = '"background-v2"';
      metadata = {
        ...?metadata,
        'remoteEtag': server.etag,
        'remoteContentHash': 'background-payload-hash',
        'lastUploadAt': DateTime.now().toUtc().toIso8601String(),
      };
      store.settings = store.settings.copyWith(currencyUnit: 'USD');
      final result = await _withRealHttp(() => store.uploadCloudBackup());

      expect(result.ok, isTrue);
      expect(result.conflict, isFalse);
      expect(server.putCount, 2);
      expect(server.body, contains('USD'));
      expect(metadata?['remoteEtag'], server.etag);
    },
  );

  for (final waitingFor in ['metadata', 'status']) {
    test(
      'a delayed $waitingFor read cannot replace a newer successful upload',
      () async {
        final server = _FakeWebDav();
        final cloudSettings = await server.start();
        addTearDown(server.close);
        const channel = MethodChannel('valora/local_store');
        final firstReadStarted = Completer<void>();
        final firstReadGate = Completer<Object?>();
        var matchingReads = 0;
        var persisted = '';
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, (call) async {
              switch (call.method) {
                case 'loadCloudMetadata':
                case 'loadCloudBackupStatus':
                  final target = waitingFor == 'metadata'
                      ? 'loadCloudMetadata'
                      : 'loadCloudBackupStatus';
                  if (call.method == target && ++matchingReads == 1) {
                    firstReadStarted.complete();
                    return firstReadGate.future;
                  }
                  return null;
                case 'saveJson':
                  persisted =
                      (call.arguments as Map<Object?, Object?>)['json']
                          as String;
                  return true;
                case 'loadJson':
                  return {'status': 'success', 'json': persisted};
                case 'markValidated':
                case 'saveCloudMetadata':
                  return true;
              }
              return null;
            });
        addTearDown(
          () => TestDefaultBinaryMessengerBinding
              .instance
              .defaultBinaryMessenger
              .setMockMethodCallHandler(channel, null),
        );
        final store = AppStore(cloud: const CloudSyncService.test());
        store.settings = store.settings.copyWith(cloudSync: cloudSettings);

        final earlier = _withRealHttp(() => store.uploadCloudBackup());
        await firstReadStarted.future;
        final later = await _withRealHttp(() => store.uploadCloudBackup());
        expect(later.ok, isTrue);
        expect(store.settings.cloudSync.remoteEtag, server.etag);
        firstReadGate.complete(
          waitingFor == 'metadata' ? '{"remoteEtag":"old-version"}' : null,
        );
        final earlierResult = await earlier;

        expect(earlierResult.ok, isTrue);
        expect(earlierResult.conflict, isFalse);
        expect(store.settings.cloudSync.remoteEtag, server.etag);
        expect(server.putCount, 1);
      },
    );
  }

  test(
    'a delayed upload response cannot replace a newer remote cursor',
    () async {
      final server = _FakeWebDav()
        ..putApplied = Completer<void>()
        ..putResponseGate = Completer<void>();
      final cloudSettings = await server.start();
      addTearDown(server.close);
      const channel = MethodChannel('valora/local_store');
      var persisted = '';
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
            switch (call.method) {
              case 'saveJson':
                persisted =
                    (call.arguments as Map<Object?, Object?>)['json'] as String;
                return true;
              case 'loadJson':
                return {'status': 'success', 'json': persisted};
              case 'markValidated':
              case 'saveCloudMetadata':
                return true;
            }
            return null;
          });
      addTearDown(
        () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, null),
      );
      final store = AppStore(cloud: const CloudSyncService.test());
      store.settings = store.settings.copyWith(cloudSync: cloudSettings);
      final responseGate = server.putResponseGate!;

      final earlier = _withRealHttp(() => store.uploadCloudBackup());
      await server.putApplied!.future;
      final download = await _withRealHttp(
        () => store.downloadCloudBackup(silent: true),
      );
      expect(download.ok, isTrue);
      await store.updateSettings(store.settings.copyWith(currencyUnit: 'GBP'));
      final later = await _withRealHttp(() => store.uploadCloudBackup());
      expect(later.ok, isTrue);
      final newerEtag = server.etag;
      expect(store.settings.cloudSync.remoteEtag, newerEtag);
      responseGate.complete();
      expect((await earlier).ok, isTrue);

      expect(store.settings.cloudSync.remoteEtag, newerEtag);
      expect(store.settings.currencyUnit, 'GBP');
      expect(server.body, contains('GBP'));
    },
  );

  test(
    'a delayed metadata read cannot restore an ETag after credentials clear',
    () async {
      const channel = MethodChannel('valora/local_store');
      final metadataStarted = Completer<void>();
      final metadataGate = Completer<String>();
      var persisted = '';
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
            switch (call.method) {
              case 'loadCloudMetadata':
                metadataStarted.complete();
                return metadataGate.future;
              case 'clearCloudMetadata':
              case 'clearCredentials':
              case 'markValidated':
                return true;
              case 'saveJson':
                persisted =
                    (call.arguments as Map<Object?, Object?>)['json'] as String;
                return true;
              case 'loadJson':
                return {'status': 'success', 'json': persisted};
            }
            return null;
          });
      addTearDown(
        () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, null),
      );
      final cloud = _RecordingCloud();
      final store = AppStore(cloud: cloud);
      store.settings = store.settings.copyWith(
        cloudSync: const CloudSyncSettings(
          provider: CloudSyncProvider.webdav,
          serverUrl: 'https://example.com/dav/',
          password: 'password-only',
        ),
      );

      final uploading = store.uploadCloudBackup();
      await metadataStarted.future;
      await store.clearCloudCredentials();
      metadataGate.complete('{"remoteEtag":"old-version"}');
      await uploading;

      expect(store.settings.cloudSync.password, isEmpty);
      expect(store.settings.cloudSync.remoteEtag, isNull);
      expect(cloud.uploadedSettings, isNull);
    },
  );

  test(
    're-entering the same credentials still invalidates an earlier read',
    () async {
      const channel = MethodChannel('valora/local_store');
      final metadataStarted = Completer<void>();
      final metadataGate = Completer<String>();
      var persisted = '';
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
            switch (call.method) {
              case 'loadCloudMetadata':
                metadataStarted.complete();
                return metadataGate.future;
              case 'clearCloudMetadata':
              case 'clearCredentials':
              case 'saveCredentials':
              case 'markValidated':
                return true;
              case 'saveJson':
                persisted =
                    (call.arguments as Map<Object?, Object?>)['json'] as String;
                return true;
              case 'loadJson':
                return {'status': 'success', 'json': persisted};
            }
            return null;
          });
      addTearDown(
        () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, null),
      );
      final cloud = _RecordingCloud();
      const original = CloudSyncSettings(
        provider: CloudSyncProvider.webdav,
        serverUrl: 'https://example.com/dav/',
        password: 'password-only',
      );
      final store = AppStore(cloud: cloud);
      store.settings = store.settings.copyWith(cloudSync: original);

      final uploading = store.uploadCloudBackup();
      await metadataStarted.future;
      await store.clearCloudCredentials();
      await store.updateCloudSyncSettings(original);
      metadataGate.complete('{"remoteEtag":"old-version"}');
      await uploading;

      expect(store.settings.cloudSync.remoteEtag, isNull);
      expect(cloud.uploadedSettings, isNull);
    },
  );

  test(
    'a download from an old endpoint cannot overwrite a new configuration',
    () async {
      final server = _FakeWebDav()
        ..body = AppStore().exportJson()
        ..getStarted = Completer<void>()
        ..getGate = Completer<void>();
      final cloudSettings = await server.start();
      addTearDown(server.close);
      const channel = MethodChannel('valora/local_store');
      var persisted = '';
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
            if (call.method == 'saveJson') {
              persisted =
                  (call.arguments as Map<Object?, Object?>)['json'] as String;
              return true;
            }
            if (call.method == 'loadJson')
              return {'status': 'success', 'json': persisted};
            if (call.method == 'markValidated') return true;
            return null;
          });
      addTearDown(
        () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, null),
      );
      final store = AppStore(cloud: const CloudSyncService.test());
      store.settings = store.settings.copyWith(
        cloudSync: cloudSettings,
        currencyUnit: 'EUR',
      );

      final pending = _withRealHttp(() => store.downloadCloudBackup());
      await server.getStarted!.future;
      store.settings = store.settings.copyWith(
        currencyUnit: 'JPY',
        cloudSync: cloudSettings.copyWith(remotePath: 'different.json'),
      );
      server.getGate!.complete();
      final result = await pending;

      expect(result.ok, isFalse);
      expect(store.settings.currencyUnit, 'JPY');
      expect(store.settings.cloudSync.remotePath, 'different.json');
      expect(persisted, isEmpty);
    },
  );

  for (final waitingFor in ['status', 'download']) {
    test(
      'cloud restore preserves edits made while waiting for $waitingFor',
      () async {
        final incoming = AppStore();
        incoming.settings = incoming.settings.copyWith(currencyUnit: 'USD');
        final server = _FakeWebDav()..body = incoming.exportJson();
        if (waitingFor == 'download') {
          server
            ..getStarted = Completer<void>()
            ..getGate = Completer<void>();
        }
        final cloudSettings = await server.start();
        addTearDown(server.close);
        const channel = MethodChannel('valora/local_store');
        final statusStarted = Completer<void>();
        final statusGate = Completer<void>();
        var persisted = '';
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, (call) async {
              switch (call.method) {
                case 'loadCloudBackupStatus':
                  if (waitingFor == 'status') {
                    statusStarted.complete();
                    await statusGate.future;
                  }
                  return null;
                case 'saveJson':
                  persisted =
                      (call.arguments as Map<Object?, Object?>)['json']
                          as String;
                  return true;
                case 'loadJson':
                  return {'status': 'success', 'json': persisted};
                case 'markValidated':
                case 'saveCloudMetadata':
                  return true;
              }
              return null;
            });
        addTearDown(
          () => TestDefaultBinaryMessengerBinding
              .instance
              .defaultBinaryMessenger
              .setMockMethodCallHandler(channel, null),
        );
        final store = AppStore(cloud: const CloudSyncService.test());
        store.settings = store.settings.copyWith(
          cloudSync: cloudSettings,
          currencyUnit: 'EUR',
        );

        final restoring = _withRealHttp(() => store.downloadCloudBackup());
        if (waitingFor == 'status') {
          await statusStarted.future;
        } else {
          await server.getStarted!.future;
        }
        await store.updateSettings(
          store.settings.copyWith(currencyUnit: 'GBP'),
        );
        if (waitingFor == 'status') {
          statusGate.complete();
        } else {
          server.getGate!.complete();
        }

        final result = await restoring;
        expect(result.ok, isFalse);
        expect(result.conflict, isFalse);
        expect(result.message, tr('store.dataChangedDuringRestore'));
        expect(store.settings.currencyUnit, 'GBP');
        expect(
          (jsonDecode(persisted) as Map)['settings']['currencyUnit'],
          'GBP',
        );
      },
    );
  }

  for (final waitingFor in ['download', 'pre-restore snapshot']) {
    test(
      'cloud restore preserves a snapshot deleted during $waitingFor',
      () async {
        final snapshot = SnapshotRecord(
          id: 'deleted-during-download',
          label: 'Old snapshot',
          payload: AppStore().exportJson(includeSnapshots: false),
          createdAt: DateTime.utc(2026, 1, 1),
        );
        final incoming = AppStore()..snapshots.add(snapshot);
        final server = _FakeWebDav()
          ..body = incoming.exportJson()
          ..getStarted = Completer<void>()
          ..getGate = Completer<void>();
        final cloudSettings = await server.start();
        addTearDown(server.close);
        const channel = MethodChannel('valora/local_store');
        final saveStarted = Completer<void>();
        final saveGate = Completer<void>();
        var persisted = '';
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, (call) async {
              switch (call.method) {
                case 'saveJson':
                  if (waitingFor == 'pre-restore snapshot' &&
                      !saveStarted.isCompleted) {
                    saveStarted.complete();
                    await saveGate.future;
                  }
                  persisted =
                      (call.arguments as Map<Object?, Object?>)['json']
                          as String;
                  return true;
                case 'loadJson':
                  return {'status': 'success', 'json': persisted};
                case 'markValidated':
                case 'saveCloudMetadata':
                  return true;
              }
              return null;
            });
        addTearDown(
          () => TestDefaultBinaryMessengerBinding
              .instance
              .defaultBinaryMessenger
              .setMockMethodCallHandler(channel, null),
        );
        final store = AppStore(cloud: const CloudSyncService.test())
          ..settings = AppSettings(cloudSync: cloudSettings)
          ..snapshots.add(snapshot);

        final restoring = _withRealHttp(() => store.downloadCloudBackup());
        await server.getStarted!.future;
        server.getGate!.complete();
        if (waitingFor == 'pre-restore snapshot') await saveStarted.future;
        final deleting = store.deleteSnapshot(snapshot.id);
        if (waitingFor == 'pre-restore snapshot') saveGate.complete();
        final result = await restoring;
        await deleting;

        expect(result.ok, isFalse);
        expect(result.message, tr('store.dataChangedDuringRestore'));
        expect(store.snapshots.any((item) => item.id == snapshot.id), isFalse);
        expect(
          ((jsonDecode(persisted) as Map)['snapshots'] as List).any(
            (item) => (item as Map)['id'] == snapshot.id,
          ),
          isFalse,
        );
      },
    );
  }

  test('cloud restore retains anonymous local credentials state', () async {
    final incoming = AppStore();
    incoming.settings = incoming.settings.copyWith(
      defaultHomeViewMode: HomeViewMode.list,
      cloudSync: const CloudSyncSettings(
        provider: CloudSyncProvider.webdav,
        serverUrl: 'https://other.example/dav/',
        username: 'other-user',
        password: 'other-password',
      ),
    );
    final server = _FakeWebDav()..body = incoming.exportJson();
    final settings = (await server.start()).copyWith(clearCredentials: true);
    addTearDown(server.close);
    const channel = MethodChannel('valora/local_store');
    var persisted = '';
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          if (call.method == 'saveJson') {
            persisted =
                (call.arguments as Map<Object?, Object?>)['json'] as String;
            return true;
          }
          if (call.method == 'loadJson')
            return {'status': 'success', 'json': persisted};
          if (call.method == 'markValidated') return true;
          return null;
        });
    addTearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null),
    );
    final store = AppStore(cloud: const CloudSyncService.test());
    store.settings = store.settings.copyWith(cloudSync: settings);

    final result = await _withRealHttp(() => store.downloadCloudBackup());

    expect(result.ok, isTrue);
    expect(store.settings.cloudSync.serverUrl, settings.serverUrl);
    expect(store.settings.cloudSync.hasCredentials, isFalse);
    expect(store.cloudCredentialsUnavailable, isFalse);
    expect(store.viewMode, HomeViewMode.list);
  });

  test(
    'cloud restore preserves edits made while its snapshot is saving',
    () async {
      final server = _FakeWebDav()..body = AppStore().exportJson();
      final cloudSettings = await server.start();
      addTearDown(server.close);
      const channel = MethodChannel('valora/local_store');
      final saveStarted = Completer<void>();
      final saveGate = Completer<void>();
      var persisted = '';
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
            switch (call.method) {
              case 'saveJson':
                if (!saveStarted.isCompleted) {
                  saveStarted.complete();
                  await saveGate.future;
                }
                persisted =
                    (call.arguments as Map<Object?, Object?>)['json'] as String;
                return true;
              case 'loadJson':
                return {'status': 'success', 'json': persisted};
              case 'markValidated':
                return true;
            }
            return null;
          });
      addTearDown(
        () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, null),
      );
      final store = AppStore(cloud: const CloudSyncService.test());
      store.settings = store.settings.copyWith(cloudSync: cloudSettings);

      final pending = _withRealHttp(() => store.downloadCloudBackup());
      await saveStarted.future;
      expect(await store.restoreFromJson(AppStore().exportJson()), isFalse);
      store.settings = store.settings.copyWith(currencyUnit: 'USD');
      saveGate.complete();
      final result = await pending;

      expect(result.ok, isFalse);
      expect(store.settings.currencyUnit, 'USD');
    },
  );

  test(
    'failed cloud restore preserves an edit made during its data write',
    () async {
      final incoming = AppStore();
      incoming.settings = incoming.settings.copyWith(currencyUnit: 'USD');
      final server = _FakeWebDav()..body = incoming.exportJson();
      final cloudSettings = await server.start();
      addTearDown(server.close);
      const channel = MethodChannel('valora/local_store');
      final dataWriteStarted = Completer<void>();
      final dataWriteGate = Completer<void>();
      var writes = 0;
      var persisted = '';
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
            switch (call.method) {
              case 'saveJson':
                writes++;
                if (writes == 2) {
                  dataWriteStarted.complete();
                  await dataWriteGate.future;
                  throw PlatformException(code: 'storage_write_failed');
                }
                persisted =
                    (call.arguments as Map<Object?, Object?>)['json'] as String;
                return true;
              case 'loadJson':
                return {'status': 'success', 'json': persisted};
              case 'markValidated':
              case 'saveCloudMetadata':
                return true;
            }
            return null;
          });
      addTearDown(
        () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, null),
      );
      final store = AppStore(cloud: const CloudSyncService.test());
      store.settings = store.settings.copyWith(
        cloudSync: cloudSettings,
        currencyUnit: 'EUR',
      );

      final restoring = _withRealHttp(() => store.downloadCloudBackup());
      await dataWriteStarted.future;
      final editing = store.updateSettings(
        store.settings.copyWith(currencyUnit: 'GBP'),
      );
      dataWriteGate.complete();

      expect((await restoring).ok, isFalse);
      await editing;
      expect(store.settings.currencyUnit, 'GBP');
      expect((jsonDecode(persisted) as Map)['settings']['currencyUnit'], 'GBP');
    },
  );

  test('a later edit wins after the cloud restore data was saved', () async {
    final incoming = AppStore();
    incoming.settings = incoming.settings.copyWith(currencyUnit: 'USD');
    final server = _FakeWebDav()..body = incoming.exportJson();
    final cloudSettings = await server.start();
    addTearDown(server.close);
    const channel = MethodChannel('valora/local_store');
    final dataWriteStarted = Completer<void>();
    final dataWriteGate = Completer<void>();
    var writes = 0;
    var persisted = '';
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          switch (call.method) {
            case 'saveJson':
              writes++;
              if (writes == 2) {
                dataWriteStarted.complete();
                await dataWriteGate.future;
              }
              persisted =
                  (call.arguments as Map<Object?, Object?>)['json'] as String;
              return true;
            case 'loadJson':
              return {'status': 'success', 'json': persisted};
            case 'markValidated':
            case 'saveCloudMetadata':
              return true;
          }
          return null;
        });
    addTearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null),
    );
    final store = AppStore(cloud: const CloudSyncService.test());
    store.settings = store.settings.copyWith(
      cloudSync: cloudSettings,
      currencyUnit: 'EUR',
    );

    final restoring = _withRealHttp(() => store.downloadCloudBackup());
    await dataWriteStarted.future;
    expect(store.settings.currencyUnit, 'EUR');
    final editing = store.updateSettings(
      store.settings.copyWith(currencyUnit: 'GBP'),
    );
    dataWriteGate.complete();

    final result = await restoring;
    await editing;
    expect(result.ok, isFalse);
    expect(result.conflict, isFalse);
    expect(result.message, tr('store.dataChangedDuringRestore'));
    expect(store.settings.currencyUnit, 'GBP');
    expect((jsonDecode(persisted) as Map)['settings']['currencyUnit'], 'GBP');
  });

  test(
    'changing accounts clears cached server versions for both identities',
    () async {
      const channel = MethodChannel('valora/local_store');
      final clearedAccounts = <String>[];
      var persisted = '';
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
            final args = call.arguments as Map<Object?, Object?>?;
            switch (call.method) {
              case 'clearCloudMetadata':
                clearedAccounts.add(args?['username'] as String);
                return true;
              case 'saveCredentials':
                return true;
              case 'saveJson':
                persisted = args?['json'] as String;
                return true;
              case 'loadJson':
                return {'status': 'success', 'json': persisted};
              case 'markValidated':
                return true;
            }
            return null;
          });
      addTearDown(
        () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, null),
      );
      const oldCloud = CloudSyncSettings(
        provider: CloudSyncProvider.webdav,
        serverUrl: 'https://example.com/dav/',
        remotePath: 'backup.json',
        username: 'old',
        password: 'password',
        remoteEtag: '"old-version"',
        remoteContentHash: 'old-hash',
      );
      final store = AppStore();
      store.settings = store.settings.copyWith(cloudSync: oldCloud);

      await store.updateCloudSyncSettings(oldCloud.copyWith(username: 'new'));

      expect(clearedAccounts, containsAll(['old', 'new']));
      expect(store.settings.cloudSync.remoteEtag, isNull);
      expect(store.settings.cloudSync.remoteContentHash, isNull);
    },
  );

  test('overlapping cloud settings changes finish in request order', () async {
    const channel = MethodChannel('valora/local_store');
    const native = MethodChannel('valora/native');
    final firstStarted = Completer<void>();
    final firstGate = Completer<void>();
    var firstSave = true;
    var persisted = '';
    String? secureUser;
    var uploads = 0;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(native, (call) async {
          if (call.method == 'enqueueCloudBackup') uploads++;
          return true;
        });
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          final args = call.arguments as Map<Object?, Object?>?;
          switch (call.method) {
            case 'saveCredentials':
              if (firstSave) {
                firstSave = false;
                firstStarted.complete();
                await firstGate.future;
              }
              secureUser = args?['username'] as String;
              return true;
            case 'clearCloudMetadata':
            case 'markValidated':
              return true;
            case 'saveJson':
              persisted = args?['json'] as String;
              return true;
            case 'loadJson':
              return {'status': 'success', 'json': persisted};
          }
          return null;
        });
    addTearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null),
    );
    addTearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(native, null),
    );
    final cloud = _RecordingCloud();
    final store = AppStore(cloud: cloud);
    const first = CloudSyncSettings(
      provider: CloudSyncProvider.webdav,
      serverUrl: 'https://first.example/dav/',
      username: 'first',
      password: 'first-password',
      autoUploadOnSave: true,
    );
    final second = first.copyWith(
      serverUrl: 'https://second.example/dav/',
      username: 'second',
      password: 'second-password',
    );
    store.settings = store.settings.copyWith(
      cloudSync: first.copyWith(serverUrl: 'https://old.example/dav/'),
    );

    final firstChange = store.updateCloudSyncSettings(first);
    await firstStarted.future;
    final secondChange = store.updateCloudSyncSettings(second);
    await store.save();
    expect(uploads, 0);
    expect((await store.uploadCloudBackup()).ok, isFalse);
    expect(cloud.uploadedSettings, isNull);
    await Future<void>.delayed(Duration.zero);
    firstGate.complete();
    await Future.wait([firstChange, secondChange]);

    expect(uploads, 1);
    expect(store.settings.cloudSync.serverUrl, second.serverUrl);
    expect(store.settings.cloudSync.username, 'second');
    expect(secureUser, 'second');
    final savedCloud = (jsonDecode(persisted) as Map)['settings']['cloudSync'];
    expect(savedCloud['serverUrl'], second.serverUrl);
  });

  test('a failed cloud settings change does not block the next one', () async {
    const channel = MethodChannel('valora/local_store');
    final firstStarted = Completer<void>();
    final firstGate = Completer<void>();
    var firstSave = true;
    var persisted = '';
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          switch (call.method) {
            case 'saveCredentials':
              if (firstSave) {
                firstSave = false;
                firstStarted.complete();
                await firstGate.future;
                throw PlatformException(code: 'credentials_save_failed');
              }
              return true;
            case 'clearCredentials':
            case 'clearCloudMetadata':
            case 'markValidated':
              return true;
            case 'saveJson':
              persisted =
                  (call.arguments as Map<Object?, Object?>)['json'] as String;
              return true;
            case 'loadJson':
              return {'status': 'success', 'json': persisted};
          }
          return null;
        });
    addTearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null),
    );
    final store = AppStore();
    const first = CloudSyncSettings(
      provider: CloudSyncProvider.webdav,
      serverUrl: 'https://first.example/dav/',
      username: 'first',
    );
    final second = first.copyWith(
      serverUrl: 'https://second.example/dav/',
      username: 'second',
    );

    final firstResult = expectLater(
      store.updateCloudSyncSettings(first),
      throwsStateError,
    );
    await firstStarted.future;
    final secondResult = store.updateCloudSyncSettings(second);
    firstGate.complete();
    await firstResult;
    await secondResult;

    expect(store.settings.cloudSync.serverUrl, second.serverUrl);
    expect(store.settings.cloudSync.username, 'second');
  });

  test('backup restore waits for an earlier cloud settings change', () async {
    const channel = MethodChannel('valora/local_store');
    final savingCredentials = Completer<void>();
    final credentialsGate = Completer<void>();
    var persisted = '';
    String? secureBinding;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          final args = call.arguments as Map<Object?, Object?>?;
          switch (call.method) {
            case 'saveCredentials':
              secureBinding = args?['binding'] as String?;
              savingCredentials.complete();
              await credentialsGate.future;
              return true;
            case 'clearCloudMetadata':
            case 'markValidated':
              return true;
            case 'saveJson':
              persisted = args?['json'] as String;
              return true;
            case 'loadJson':
              return {'status': 'success', 'json': persisted};
          }
          return null;
        });
    addTearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null),
    );
    final store = AppStore();
    final incoming = AppStore();
    incoming.settings = incoming.settings.copyWith(currencyUnit: 'USD');
    const next = CloudSyncSettings(
      provider: CloudSyncProvider.webdav,
      serverUrl: 'https://new.example/dav/',
      username: 'new-user',
      password: 'new-password',
    );

    final updating = store.updateCloudSyncSettings(next);
    await savingCredentials.future;
    var restoreFinished = false;
    final restoring = store.restoreFromJson(incoming.exportJson()).then((
      value,
    ) {
      restoreFinished = true;
      return value;
    });
    await Future<void>.delayed(Duration.zero);
    expect(restoreFinished, isFalse);
    credentialsGate.complete();
    await updating;
    expect(await restoring, isTrue);
    expect(store.settings.currencyUnit, 'USD');
    expect(store.settings.cloudSync.username, 'new-user');
    expect(store.settings.cloudSync.password, 'new-password');
    expect(store.settings.cloudSync.credentialBinding, secureBinding);
  });

  test('reset proceeds after an earlier cloud settings change', () async {
    const channel = MethodChannel('valora/local_store');
    final savingCredentials = Completer<void>();
    final credentialsGate = Completer<void>();
    var persisted = '';
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          switch (call.method) {
            case 'saveCredentials':
              savingCredentials.complete();
              await credentialsGate.future;
              return true;
            case 'saveJson':
              persisted =
                  (call.arguments as Map<Object?, Object?>)['json'] as String;
              return true;
            case 'loadJson':
              return {'status': 'success', 'json': persisted};
            case 'clearCloudMetadata':
            case 'clearCredentials':
            case 'markValidated':
              return true;
          }
          return null;
        });
    addTearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null),
    );
    final store = AppStore();
    final updating = store.updateCloudSyncSettings(
      const CloudSyncSettings(
        provider: CloudSyncProvider.webdav,
        serverUrl: 'https://new.example/dav/',
        username: 'new-user',
        password: 'new-password',
      ),
    );
    await savingCredentials.future;
    final resetting = store.clearAllAndSeedWithUndo();
    credentialsGate.complete();
    await updating;

    expect(await resetting, isTrue);
    expect(store.settings.cloudSync.enabled, isFalse);
    expect(
      (jsonDecode(persisted) as Map)['settings']['cloudSync']['provider'],
      'off',
    );
  });

  for (final action in [
    'restore',
    'restore with snapshot',
    'reset',
    'reset without undo',
    'restore after snapshot deletion',
    'reset after snapshot creation',
  ]) {
    test(
      '$action preserves edits made while waiting for cloud settings',
      () async {
        const channel = MethodChannel('valora/local_store');
        final savingCredentials = Completer<void>();
        final credentialsGate = Completer<void>();
        var persisted = '';
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, (call) async {
              switch (call.method) {
                case 'saveCredentials':
                  savingCredentials.complete();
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
                case 'clearCredentials':
                case 'markValidated':
                  return true;
              }
              return null;
            });
        addTearDown(
          () => TestDefaultBinaryMessengerBinding
              .instance
              .defaultBinaryMessenger
              .setMockMethodCallHandler(channel, null),
        );
        final store = AppStore();
        store.settings = store.settings.copyWith(currencyUnit: 'EUR');
        if (action == 'restore after snapshot deletion') {
          store.snapshots.add(
            SnapshotRecord(
              id: 'local-snapshot',
              label: 'Local',
              payload: AppStore().exportJson(includeSnapshots: false),
              createdAt: DateTime.utc(2026, 1, 1),
            ),
          );
        }
        final incoming = AppStore();
        incoming.settings = incoming.settings.copyWith(currencyUnit: 'USD');
        const next = CloudSyncSettings(
          provider: CloudSyncProvider.webdav,
          serverUrl: 'https://new.example/dav/',
          username: 'new-user',
          password: 'new-password',
        );

        final updating = store.updateCloudSyncSettings(next);
        await savingCredentials.future;
        final isReset = action.startsWith('reset');
        final operation = isReset
            ? action == 'reset without undo'
                  ? store.clearAllAndSeed().then((_) => true)
                  : store.clearAllAndSeedWithUndo()
            : store.restoreFromJson(
                incoming.exportJson(),
                createPreRestoreSnapshot: action == 'restore with snapshot',
              );
        final resetRejected = isReset
            ? expectLater(operation, throwsStateError)
            : null;
        if (action == 'restore after snapshot deletion') {
          await store.deleteSnapshot('local-snapshot');
        } else if (action == 'reset after snapshot creation') {
          await store.createSnapshot('Created while queued');
        } else {
          await store.updateSettings(
            store.settings.copyWith(currencyUnit: 'GBP'),
          );
        }
        credentialsGate.complete();
        await updating;

        if (isReset) {
          await resetRejected;
        } else {
          expect(await operation, isFalse);
        }
        final saved = jsonDecode(persisted) as Map;
        if (action == 'restore after snapshot deletion') {
          expect(store.snapshots, isEmpty);
          expect(saved['snapshots'], isEmpty);
        } else if (action == 'reset after snapshot creation') {
          expect(store.snapshots.single.label, 'Created while queued');
          expect(
            (saved['snapshots'] as List).single['label'],
            'Created while queued',
          );
        } else {
          expect(store.settings.currencyUnit, 'GBP');
          expect(saved['settings']['currencyUnit'], 'GBP');
        }
      },
    );
  }

  test('independent cloud switches retain both rapid changes', () async {
    const channel = MethodChannel('valora/local_store');
    final started = Completer<void>();
    final gate = Completer<void>();
    var firstSave = true;
    var persisted = '';
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          switch (call.method) {
            case 'saveCredentials':
              if (firstSave) {
                firstSave = false;
                started.complete();
                await gate.future;
              }
              return true;
            case 'clearCloudMetadata':
            case 'markValidated':
              return true;
            case 'saveJson':
              persisted =
                  (call.arguments as Map<Object?, Object?>)['json'] as String;
              return true;
            case 'loadJson':
              return {'status': 'success', 'json': persisted};
          }
          return null;
        });
    addTearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null),
    );
    final store = AppStore();
    store.settings = store.settings.copyWith(
      cloudSync: const CloudSyncSettings(
        provider: CloudSyncProvider.webdav,
        serverUrl: 'https://example.com/dav/',
        username: 'user',
        password: 'password',
      ),
    );

    final first = store.setCloudAutoUpload(true);
    await started.future;
    final second = store.setCloudSyncOnLaunch(true);
    gate.complete();
    await Future.wait([first, second]);

    expect(store.settings.cloudSync.autoUploadOnSave, isTrue);
    expect(store.settings.cloudSync.syncOnLaunch, isTrue);
  });

  test(
    'an unrelated stale settings edit preserves an in-flight cloud change',
    () async {
      const channel = MethodChannel('valora/local_store');
      final started = Completer<void>();
      final gate = Completer<void>();
      var firstWrite = true;
      var persisted = '';
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
            switch (call.method) {
              case 'saveCredentials':
              case 'clearCloudMetadata':
              case 'markValidated':
                return true;
              case 'saveJson':
                if (firstWrite) {
                  firstWrite = false;
                  started.complete();
                  await gate.future;
                }
                persisted =
                    (call.arguments as Map<Object?, Object?>)['json'] as String;
                return true;
              case 'loadJson':
                return {'status': 'success', 'json': persisted};
            }
            return null;
          });
      addTearDown(
        () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, null),
      );
      final store = AppStore();
      final stale = store.settings;
      const cloud = CloudSyncSettings(
        provider: CloudSyncProvider.webdav,
        serverUrl: 'https://example.com/dav/',
        username: 'user',
        password: 'password',
      );

      final cloudChange = store.updateCloudSyncSettings(cloud);
      await started.future;
      final generalChange = store.updateSettings(
        stale.copyWith(currencyUnit: 'USD'),
      );
      gate.complete();
      await Future.wait([cloudChange, generalChange]);

      expect(store.settings.currencyUnit, 'USD');
      expect(store.settings.cloudSync.username, 'user');
      expect(store.settings.cloudSync.serverUrl, cloud.serverUrl);
      expect(
        (jsonDecode(persisted)
            as Map)['settings']['cloudSync']['credentialBinding'],
        store.settings.cloudSync.credentialBinding,
      );
    },
  );

  test(
    'restoring a different cloud endpoint does not trust its old ETag',
    () async {
      const channel = MethodChannel('valora/local_store');
      final clearedPaths = <String>[];
      var persisted = '';
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
            final args = call.arguments as Map<Object?, Object?>?;
            switch (call.method) {
              case 'clearCloudMetadata':
                clearedPaths.add(args?['remotePath'] as String);
                return true;
              case 'saveJson':
                persisted = args?['json'] as String;
                return true;
              case 'loadJson':
                return {'status': 'success', 'json': persisted};
              case 'markValidated':
                return true;
            }
            return null;
          });
      addTearDown(
        () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, null),
      );
      final local = AppStore();
      local.settings = local.settings.copyWith(
        cloudSync: const CloudSyncSettings(
          provider: CloudSyncProvider.webdav,
          serverUrl: 'https://example.com/dav/',
          remotePath: 'local.json',
        ),
      );
      final incoming = AppStore();
      incoming.settings = incoming.settings.copyWith(
        cloudSync: const CloudSyncSettings(
          provider: CloudSyncProvider.webdav,
          serverUrl: 'https://example.com/dav/',
          remotePath: 'old-backup.json',
          remoteEtag: '"stale"',
          remoteContentHash: 'old-hash',
        ),
      );

      expect(await local.restoreFromJson(incoming.exportJson()), isTrue);
      expect(local.settings.cloudSync.remotePath, 'old-backup.json');
      expect(local.settings.cloudSync.remoteEtag, isNull);
      expect(clearedPaths, contains('old-backup.json'));
    },
  );

  test(
    'a restored server receives no old credentials before reauthorization',
    () async {
      final target = _FakeWebDav();
      final targetSettings = await target.start();
      addTearDown(target.close);
      const channel = MethodChannel('valora/local_store');
      var persisted = '';
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
            switch (call.method) {
              case 'clearCloudMetadata':
              case 'markValidated':
              case 'saveCredentials':
                return true;
              case 'saveJson':
                persisted =
                    (call.arguments as Map<Object?, Object?>)['json'] as String;
                return true;
              case 'loadJson':
                return {'status': 'success', 'json': persisted};
            }
            return null;
          });
      addTearDown(
        () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, null),
      );
      final local = AppStore(cloud: const CloudSyncService.test());
      local.settings = local.settings.copyWith(
        cloudSync: const CloudSyncSettings(
          provider: CloudSyncProvider.customWebdav,
          serverUrl: 'http://127.0.0.1:1/old/',
          username: 'old-user',
          password: 'old-secret',
          credentialBinding: 'old-binding',
        ),
      );
      final incoming = AppStore();
      incoming.settings = incoming.settings.copyWith(cloudSync: targetSettings);

      expect(await local.restoreFromJson(incoming.exportJson()), isTrue);
      expect((await _withRealHttp(local.testCloudConnection)).ok, isFalse);
      expect((await _withRealHttp(local.uploadCloudBackup)).ok, isFalse);
      expect((await _withRealHttp(local.downloadCloudBackup)).ok, isFalse);
      expect(target.requestCount, 0);

      await local.updateCloudSyncSettings(
        local.settings.cloudSync.copyWith(
          username: 'new-user',
          password: 'new-secret',
        ),
      );
      expect((await _withRealHttp(local.testCloudConnection)).ok, isTrue);
      expect(
        target.lastAuthorization,
        'Basic ${base64Encode(utf8.encode('new-user:new-secret'))}',
      );
    },
  );
}
