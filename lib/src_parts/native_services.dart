part of '../main.dart';

class NativeBridge {
  static const MethodChannel _channel = MethodChannel('valora/native');
  static const Duration _callTimeout = Duration(seconds: 30);
  static const Duration _backgroundCallTimeout = Duration(minutes: 5);
  static final _operationProgress =
      StreamController<NativeOperationProgress>.broadcast();
  static final _cloudBackupStatusChanges = StreamController<void>.broadcast();
  static Stream<NativeOperationProgress> get operationProgress =>
      _operationProgress.stream;
  static Stream<void> get cloudBackupStatusChanges =>
      _cloudBackupStatusChanges.stream;

  static Future<NativeBridgeResult<T>> _callResult<T>(
    String method, {
    Map<String, dynamic>? args,
    bool nullMeansCancellation = false,
    Duration? timeout = _callTimeout,
  }) async {
    Object? raw;
    try {
      final pending = _channel.invokeMethod<Object?>(method, args);
      raw = await (timeout == null ? pending : pending.timeout(timeout));
    } on PlatformException catch (error) {
      return NativeBridgeResult.failure(
        NativeBridgeError(NativeBridgeErrorCodeX.fromWire(error.code)),
      );
    } on MissingPluginException {
      return const NativeBridgeResult.failure(
        NativeBridgeError(NativeBridgeErrorCode.notImplemented),
      );
    } on TimeoutException {
      return const NativeBridgeResult.failure(
        NativeBridgeError(NativeBridgeErrorCode.timeout),
      );
    } catch (_) {
      return const NativeBridgeResult.failure(
        NativeBridgeError(NativeBridgeErrorCode.unknown),
      );
    }

    if (raw is Map && raw['status'] != null) {
      final status = raw['status']?.toString().trim().toLowerCase();
      if (status == 'cancelled') return const NativeBridgeResult.cancelled();
      if (status == 'error' || status == 'failure') {
        final errorMap = raw['error'];
        final code = errorMap is Map ? errorMap['code'] : errorMap;
        return NativeBridgeResult.failure(
          NativeBridgeError(NativeBridgeErrorCodeX.fromWire(code)),
        );
      }
      if (status == 'success') raw = raw['data'];
    }

    if (raw == null && nullMeansCancellation) {
      return const NativeBridgeResult.cancelled();
    }
    if (raw != null && raw is! T) {
      return const NativeBridgeResult.failure(
        NativeBridgeError(NativeBridgeErrorCode.invalidFormat),
      );
    }
    return NativeBridgeResult.success(raw as T?);
  }

  static Future<T?> _call<T>(
    String method, [
    Map<String, dynamic>? args,
  ]) async {
    return (await _callResult<T>(method, args: args)).value;
  }

  static NativeBridgeResult<Map<String, dynamic>> _decodeJsonMapResult(
    NativeBridgeResult<String> result,
  ) {
    if (result.isCancelled) return const NativeBridgeResult.cancelled();
    if (!result.isSuccess) {
      return NativeBridgeResult.failure(
        result.error ?? const NativeBridgeError(NativeBridgeErrorCode.unknown),
      );
    }
    final raw = result.value;
    if (raw == null || raw.trim().isEmpty) {
      return const NativeBridgeResult.failure(
        NativeBridgeError(NativeBridgeErrorCode.invalidFormat),
      );
    }
    final decoded = nativeJsonMap(raw);
    if (decoded.isEmpty) {
      return const NativeBridgeResult.failure(
        NativeBridgeError(NativeBridgeErrorCode.invalidFormat),
      );
    }
    return NativeBridgeResult.success(decoded);
  }

  static NativeBridgeResult<Map<String, dynamic>> _decodeMapResult(
    NativeBridgeResult<Object> result,
  ) {
    if (!result.isSuccess) {
      return NativeBridgeResult.failure(
        result.error ??
            const NativeBridgeError(NativeBridgeErrorCode.invalidFormat),
      );
    }
    final value = result.value;
    if (value is! Map) {
      return const NativeBridgeResult.failure(
        NativeBridgeError(NativeBridgeErrorCode.invalidFormat),
      );
    }
    return NativeBridgeResult.success(Map<String, dynamic>.from(value));
  }

  static Future<void> configureSystemUi() async {
    await _fireAndForget('configureSystemUi');
  }

  static Future<void> haptic(String style) async {
    await _fireAndForget('haptic', {'style': style});
  }

  static Future<void> _fireAndForget(
    String method, [
    Map<String, dynamic>? args,
  ]) async {
    try {
      await _channel.invokeMethod<Object?>(method, args);
    } catch (_) {
      // Haptics and system UI setup are best-effort side effects. They must
      // never surface a native error or leave a timeout timer behind.
    }
  }

  // Android resolves media requests when the user leaves the system picker.
  // Inference has its own native timeout after a photo is selected.
  static Future<NativeBridgeResult<String>> pickImageResult() =>
      _callResult<String>(
        'pickImage',
        nullMeansCancellation: true,
        timeout: null,
      );

  static Future<String?> pickImage() async => (await pickImageResult()).value;

  static Future<String?> pickNativeDate({String? initialDate, String? title}) =>
      _call<String>('pickNativeDate', {
        'initialDate': initialDate ?? '',
        'title': title ?? tr('common.pickDate'),
      });

  static Future<NativeBridgeResult<String>> capturePhotoResult() =>
      _callResult<String>(
        'capturePhoto',
        nullMeansCancellation: true,
        timeout: null,
      );

  static Future<String?> capturePhoto() async =>
      (await capturePhotoResult()).value;

  static Future<NativeBridgeResult<String>> scanBarcodeFromImageResult() =>
      _callResult<String>(
        'scanBarcodeFromImage',
        nullMeansCancellation: true,
        timeout: null,
      );

  static Future<String?> scanBarcodeFromImage() async =>
      (await scanBarcodeFromImageResult()).value;

  static Future<NativeBridgeResult<String>> recognizeReceiptFromImageResult() =>
      _callResult<String>(
        'recognizeReceiptFromImage',
        nullMeansCancellation: true,
        timeout: null,
      );

  static Future<String?> recognizeReceiptFromImage() async =>
      (await recognizeReceiptFromImageResult()).value;

  static Future<NativeBridgeResult<Map<String, dynamic>>> cutoutImageDetailed(
    String sourceUri,
    String operationId,
  ) async {
    final result = await _callResult<String>(
      'cutoutImageDetailed',
      args: {'sourceUri': sourceUri, 'operationId': operationId},
    );
    return _decodeJsonMapResult(result);
  }

  static Future<void> discardStickerCutout(String operationId) async {
    await _callResult<bool>(
      'discardStickerCutout',
      args: {'operationId': operationId},
    );
  }

  static Future<NativeBridgeResult<Object>> setStickerEngineConfigResult({
    required String mode,
    required bool keepCandidates,
  }) async {
    return _callResult<Object>(
      'setStickerEngineConfig',
      args: {'mode': mode, 'keepCandidates': keepCandidates},
    );
  }

  static Future<void> setStickerEngineConfig({
    required String mode,
    required bool keepCandidates,
  }) async {
    await setStickerEngineConfigResult(
      mode: mode,
      keepCandidates: keepCandidates,
    );
  }

  static Future<Map<String, dynamic>> getStickerEngineConfig() async =>
      nativeJsonMap(await _call<String>('getStickerEngineConfig'));

  static Future<NativeBridgeResult<Map<String, dynamic>>>
  getSubjectSegmentationStatusResult() async {
    final result = await _callResult<String>('getSubjectSegmentationStatus');
    return _decodeJsonMapResult(result);
  }

  static Future<NativeBridgeResult<String>> persistImageUriResult(String uri) =>
      _callResult<String>(
        'persistImageUri',
        args: {'uri': uri},
        nullMeansCancellation: true,
        timeout: _backgroundCallTimeout,
      );

  static Future<String?> persistImageUri(String uri) async =>
      (await persistImageUriResult(uri)).value;

  static Future<NativeBridgeResult<String>> readClipboardResult() =>
      _callResult<String>('readClipboard', nullMeansCancellation: true);

  static Future<String?> readClipboard() async =>
      (await readClipboardResult()).value;

  static Future<NativeBridgeResult<Object>> writeClipboardResult(String text) =>
      _callResult<Object>('writeClipboard', args: {'text': text});

  static Future<void> writeClipboard(String text) async {
    await writeClipboardResult(text);
  }

  static Future<NativeBridgeResult<String>> importTextFileResult({
    String mimeType = '*/*',
  }) => _callResult<String>(
    'importTextFile',
    args: {'mimeType': mimeType},
    nullMeansCancellation: true,
    timeout: null,
  );

  static Future<String?> importTextFile({String mimeType = '*/*'}) async =>
      (await importTextFileResult(mimeType: mimeType)).value;

  static Future<NativeBridgeResult<String>> exportTextFileResult({
    required String fileName,
    required String text,
    String mimeType = 'text/plain',
  }) => _callResult<String>(
    'exportTextFile',
    args: {'fileName': fileName, 'mimeType': mimeType, 'text': text},
    nullMeansCancellation: true,
    timeout: null,
  );

  static Future<String?> exportTextFile({
    required String fileName,
    required String text,
    String mimeType = 'text/plain',
  }) async => (await exportTextFileResult(
    fileName: fileName,
    text: text,
    mimeType: mimeType,
  )).value;

  static Future<NativeBridgeResult<Object>> shareTextResult({
    required String title,
    required String text,
  }) async {
    return _callResult<Object>(
      'shareText',
      args: {'title': title, 'text': text},
    );
  }

  static Future<void> shareText({
    required String title,
    required String text,
  }) async {
    await shareTextResult(title: title, text: text);
  }

  static Future<NativeBridgeResult<Object>> shareDataArchiveResult({
    required String title,
    required String json,
    required String csv,
    required String markdown,
    required List<String> mediaPaths,
    required String fileName,
  }) async {
    final operationId = newId('archive_share');
    final result = await _callResult<Object>(
      'shareDataArchive',
      args: {
        'operationId': operationId,
        'title': title,
        'json': json,
        'csv': csv,
        'markdown': markdown,
        'mediaPaths': mediaPaths,
        'fileName': fileName,
      },
      timeout: _backgroundCallTimeout,
    );
    if (result.error?.code == NativeBridgeErrorCode.timeout) {
      unawaited(cancelNativeOperationResult(operationId));
    }
    return result;
  }

  static Future<void> shareDataArchive({
    required String title,
    required String json,
    required String csv,
    required String markdown,
    required List<String> mediaPaths,
    required String fileName,
  }) async {
    await shareDataArchiveResult(
      title: title,
      json: json,
      csv: csv,
      markdown: markdown,
      mediaPaths: mediaPaths,
      fileName: fileName,
    );
  }

  static Future<NativeBridgeResult<Map<String, dynamic>>>
  importDataArchiveResult() async => _decodeJsonMapResult(
    await _callResult<String>(
      'importDataArchive',
      nullMeansCancellation: true,
      timeout: null,
    ),
  );

  static Future<Map<String, dynamic>> importDataArchive() async =>
      (await importDataArchiveResult()).value ?? <String, dynamic>{};

  static Future<NativeBridgeResult<Map<String, dynamic>>>
  commitDataArchiveResult(String stagingId) async {
    final pending = _callResult<String>(
      'commitDataArchive',
      args: {'stagingId': stagingId},
      timeout: null,
    );
    final result = await pending.timeout(
      _backgroundCallTimeout,
      onTimeout: () {
        unawaited(_rollbackLateArchiveCommit(pending, stagingId));
        return const NativeBridgeResult.failure(
          NativeBridgeError(NativeBridgeErrorCode.timeout),
        );
      },
    );
    return _decodeJsonMapResult(result);
  }

  static Future<void> _rollbackLateArchiveCommit(
    Future<NativeBridgeResult<String>> pending,
    String stagingId,
  ) async {
    try {
      final result = _decodeJsonMapResult(await pending);
      if (result.isSuccess && result.value?['ok'] == true) {
        await rollbackDataArchiveResult(stagingId);
      }
    } catch (_) {
      // Native commit failures already clean up their staged files.
    }
  }

  static Future<Map<String, dynamic>> commitDataArchive(
    String stagingId,
  ) async =>
      (await commitDataArchiveResult(stagingId)).value ?? <String, dynamic>{};

  static Future<NativeBridgeResult<Map<String, dynamic>>>
  discardDataArchiveResult(String stagingId) async => _decodeJsonMapResult(
    await _callResult<String>(
      'discardDataArchive',
      args: {'stagingId': stagingId},
      timeout: _backgroundCallTimeout,
    ),
  );

  static Future<Map<String, dynamic>> discardDataArchive(
    String stagingId,
  ) async =>
      (await discardDataArchiveResult(stagingId)).value ?? <String, dynamic>{};

  static Future<NativeBridgeResult<Map<String, dynamic>>>
  rollbackDataArchiveResult(String stagingId) async => _decodeJsonMapResult(
    await _callResult<String>(
      'rollbackDataArchive',
      args: {'stagingId': stagingId},
      timeout: _backgroundCallTimeout,
    ),
  );

  static Future<Map<String, dynamic>> rollbackDataArchive(
    String stagingId,
  ) async =>
      (await rollbackDataArchiveResult(stagingId)).value ?? <String, dynamic>{};

  static Future<NativeBridgeResult<Map<String, dynamic>>>
  finalizeDataArchiveResult(String stagingId) async => _decodeJsonMapResult(
    await _callResult<String>(
      'finalizeDataArchive',
      args: {'stagingId': stagingId},
      timeout: _backgroundCallTimeout,
    ),
  );

  static Future<Map<String, dynamic>> finalizeDataArchive(
    String stagingId,
  ) async =>
      (await finalizeDataArchiveResult(stagingId)).value ?? <String, dynamic>{};

  static Future<NativeBridgeResult<String>> readPrivateTextFileResult(
    String path,
  ) => _callResult<String>(
    'readPrivateTextFile',
    args: {'path': path},
    nullMeansCancellation: true,
    timeout: _backgroundCallTimeout,
  );

  static Future<String?> readPrivateTextFile(String path) async =>
      (await readPrivateTextFileResult(path)).value;

  static Future<NativeBridgeResult<bool>> scheduleNotificationResult({
    required String title,
    required String text,
    int delayMillis = 60000,
  }) => _callResult<bool>(
    'scheduleNotification',
    args: {'title': title, 'text': text, 'delayMillis': delayMillis},
  );

  static Future<bool> scheduleNotification({
    required String title,
    required String text,
    int delayMillis = 60000,
  }) async =>
      (await scheduleNotificationResult(
        title: title,
        text: text,
        delayMillis: delayMillis,
      )).value ??
      false;

  static Future<NativeBridgeResult<bool>> cancelNotificationsResult() =>
      _callResult<bool>('cancelNotifications');

  static Future<bool> cancelNotifications() async =>
      (await cancelNotificationsResult()).value ?? false;

  static Future<NativeBridgeResult<Map<String, dynamic>>>
  syncRemindersResult() async =>
      _decodeMapResult(await _callResult<Object>('syncReminders'));

  static Future<NativeBridgeResult<Map<String, dynamic>>>
  finishReminderResetResult(String resetId, {required bool committed}) async =>
      _decodeMapResult(
        await _callResult<Object>(
          'finishReminderReset',
          args: {'resetId': resetId, 'committed': committed},
        ),
      );

  static Future<NativeBridgeResult<Map<String, dynamic>>>
  getReminderStatusResult() async =>
      _decodeMapResult(await _callResult<Object>('getReminderStatus'));

  static Future<NativeBridgeResult<bool>> createShortcutsResult() =>
      _callResult<bool>('createShortcuts');

  static Future<bool> createShortcuts() async =>
      (await createShortcutsResult()).value ?? false;

  static Future<NativeBridgeResult<Object>> updateHomeWidgetResult({
    required int assetCount,
    required int wishCount,
    required double totalAssetValue,
    required double averageDailyCost,
    required String currency,
    int servingCount = 0,
    int retiredCount = 0,
    int soldCount = 0,
    int dueSoonCount = 0,
    int leakCount = 0,
    int snapshotCount = 0,
    Set<WidgetRefreshTarget>? targets,
  }) {
    final args = <String, dynamic>{
      'assetCount': assetCount,
      'wishCount': wishCount,
      'totalAssetValue': totalAssetValue,
      'averageDailyCost': averageDailyCost,
      'currency': currency,
      'servingCount': servingCount,
      'retiredCount': retiredCount,
      'soldCount': soldCount,
      'dueSoonCount': dueSoonCount,
      'leakCount': leakCount,
      'snapshotCount': snapshotCount,
    };
    if (targets != null) {
      args['targets'] = targets.map((target) => target.wireName).toList();
    }
    return _callResult<Object>('updateHomeWidget', args: args);
  }

  static Future<void> updateHomeWidget({
    required int assetCount,
    required int wishCount,
    required double totalAssetValue,
    required double averageDailyCost,
    required String currency,
    int servingCount = 0,
    int retiredCount = 0,
    int soldCount = 0,
    int dueSoonCount = 0,
    int leakCount = 0,
    int snapshotCount = 0,
    Set<WidgetRefreshTarget>? targets,
  }) async {
    await updateHomeWidgetResult(
      assetCount: assetCount,
      wishCount: wishCount,
      totalAssetValue: totalAssetValue,
      averageDailyCost: averageDailyCost,
      currency: currency,
      servingCount: servingCount,
      retiredCount: retiredCount,
      soldCount: soldCount,
      dueSoonCount: dueSoonCount,
      leakCount: leakCount,
      snapshotCount: snapshotCount,
      targets: targets,
    );
  }

  static Future<NativeBridgeResult<bool>> enqueueCloudBackupResult() =>
      _callResult<bool>('enqueueCloudBackup');

  static Future<bool> enqueueCloudBackup() async =>
      (await enqueueCloudBackupResult()).value ?? false;

  static Future<NativeBridgeResult<String>> getInitialIntentInfoResult() =>
      _callResult<String>('getInitialIntentInfo');

  static Future<String?> getInitialIntentInfo() async =>
      (await getInitialIntentInfoResult()).value;

  static void listenIncomingIntents(
    ValueChanged<String> onInfo, {
    ValueChanged<NativeOperationProgress>? onProgress,
    VoidCallback? onCloudBackupStatusChanged,
  }) {
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'incomingShareChanged') {
        onInfo(call.arguments?.toString() ?? '');
      } else if (call.method == 'nativeOperationProgress') {
        final event = NativeOperationProgress.fromWire(call.arguments);
        onProgress?.call(event);
        _operationProgress.add(event);
      } else if (call.method == 'cloudBackupStatusChanged') {
        _cloudBackupStatusChanges.add(null);
        onCloudBackupStatusChanged?.call();
      }
    });
  }

  static Future<NativeBridgeResult<bool>> cancelNativeOperationResult(
    String operationId,
  ) => _callResult<bool>(
    'cancelNativeOperation',
    args: {'operationId': operationId},
  );

  static Future<bool> cancelNativeOperation(String operationId) async =>
      (await cancelNativeOperationResult(operationId)).value ?? false;

  static Future<NativeBridgeResult<bool>>
  requestNotificationPermissionResult() =>
      _callResult<bool>('requestNotificationPermission');

  static Future<bool> requestNotificationPermission() async =>
      (await requestNotificationPermissionResult()).value ?? false;

  static Future<NativeBridgeResult<bool>> openNotificationSettingsResult() =>
      _callResult<bool>('openNotificationSettings');

  static Future<bool> openNotificationSettings() async =>
      (await openNotificationSettingsResult()).value ?? false;

  static Future<NativeBridgeResult<bool>> openAppSettingsResult() =>
      _callResult<bool>('openAppSettings');

  static Future<bool> openAppSettings() async =>
      (await openAppSettingsResult()).value ?? false;
}

String nativeBridgeErrorText(NativeBridgeError? error) {
  switch (error?.code) {
    case NativeBridgeErrorCode.cancelled:
      return tr('native.error.cancelled');
    case NativeBridgeErrorCode.busy:
      return tr('native.error.busy');
    case NativeBridgeErrorCode.permissionDenied:
      return tr('native.error.permissionDenied');
    case NativeBridgeErrorCode.insufficientStorage:
      return tr('native.error.insufficientStorage');
    case NativeBridgeErrorCode.archiveMediaMissing:
      return tr('native.error.archiveMediaMissing');
    case NativeBridgeErrorCode.invalidFormat:
      return tr('native.error.invalidFormat');
    case NativeBridgeErrorCode.modelUnavailable:
      return tr('native.error.modelUnavailable');
    case NativeBridgeErrorCode.timeout:
      return tr('native.error.timeout');
    case NativeBridgeErrorCode.unavailable:
      return tr('native.error.unavailable');
    case NativeBridgeErrorCode.processingFailed:
      return tr('native.error.processingFailed');
    case NativeBridgeErrorCode.notImplemented:
      return tr('native.error.notImplemented');
    case NativeBridgeErrorCode.nativeFailure:
    case NativeBridgeErrorCode.unknown:
    case null:
      return tr('native.error.unknown');
  }
}

bool showNativeBridgeFailure(
  BuildContext context,
  NativeBridgeResult<dynamic> result,
) {
  if (!result.isFailure || !context.mounted) return false;
  showNativeSnack(context, nativeBridgeErrorText(result.error));
  return true;
}

String buildAssetsCsv(AppStore store) {
  String cell(String value) {
    var safe = value.replaceAll('"', '""');
    if (RegExp(r'^\s*[=+\-@]').hasMatch(safe)) safe = "'$safe";
    return '"$safe"';
  }

  final rows = <List<String>>[
    [
      tr('csv.name'),
      tr('csv.category'),
      tr('csv.price'),
      tr('csv.currentValue'),
      tr('csv.date'),
      tr('csv.status'),
      tr('csv.dailyCost'),
      tr('csv.tags'),
      tr('csv.note'),
    ],
    ...store.assets.map(
      (a) => [
        a.name,
        store.categoryName(a.categoryId),
        a.isPriceless ? '∞' : a.price.toStringAsFixed(2),
        a.isPriceless ? '∞' : a.assetValue.toStringAsFixed(2),
        dateText(a.purchaseDate),
        a.statusLabel,
        a.isPriceless
            ? tr('common.noDailyCost')
            : a.dailyCost.toStringAsFixed(2),
        a.tagIds.map(store.tagName).join('/'),
        a.note,
      ],
    ),
  ];
  return rows.map((r) => r.map(cell).join(',')).join('\n');
}

String markdownInlineText(String value) {
  Uint16List? output;
  var used = 0;
  for (var i = 0; i < value.length; i++) {
    final code = value.codeUnitAt(i);
    final escape =
        code == 92 ||
        code == 124 ||
        code == 96 ||
        code == 42 ||
        code == 95 ||
        code == 91 ||
        code == 93;
    final lineBreak = code == 13 || code == 10;
    if (output == null) {
      if (!escape && !lineBreak) continue;
      output = Uint16List(value.length * 2);
      for (var j = 0; j < i; j++) {
        output[j] = value.codeUnitAt(j);
      }
      used = i;
    }
    if (escape) output[used++] = 92;
    output[used++] = lineBreak ? 32 : code;
  }
  return output == null ? value : String.fromCharCodes(output, 0, used);
}

String buildMarkdownReport(AppStore store) {
  final buffer = StringBuffer();
  buffer.writeln('# ${tr('report.title')}');
  buffer.writeln();
  buffer.writeln(
    '- ${tr('report.generatedAt')}${DateTime.now().toIso8601String()}',
  );
  buffer.writeln('- ${tr('report.assetCount')}${store.assets.length}');
  buffer.writeln(
    '- ${tr('report.wishCount')}${store.wishes.where((w) => !w.archived).length}',
  );
  buffer.writeln(
    '- ${tr('report.totalValue')}${money(store.getTotalAssetValue(), store.settings)}',
  );
  buffer.writeln(
    '- ${tr('report.avgDailyCost')}${money(store.getAverageDailyCost(), store.settings)}',
  );
  buffer.writeln();
  buffer.writeln('## ${tr('report.assetList')}');
  buffer.writeln();
  if (store.assets.isEmpty) {
    buffer.writeln(tr('report.noAssets'));
  } else {
    buffer.writeln(
      '| ${tr('csv.name')} | ${tr('csv.category')} | ${tr('csv.status')} | ${tr('csv.currentValue')} | ${tr('csv.dailyCost')} |',
    );
    buffer.writeln('|---|---|---|---:|---:|');
    for (final a in store.assets) {
      buffer.writeln(
        '| ${markdownInlineText(a.iconValue)} ${markdownInlineText(a.name)} | ${markdownInlineText(store.categoryName(a.categoryId))} | ${markdownInlineText(a.statusLabel)} | ${a.isPriceless ? '∞' : money(a.assetValue, store.settings)} | ${a.isPriceless ? tr('common.noDailyCost') : money(a.dailyCost, store.settings)} |',
      );
    }
  }
  buffer.writeln();
  buffer.writeln('## ${tr('report.walletLeaks')}');
  final leaks = store.walletLeaks(limit: 8);
  if (leaks.isEmpty) {
    buffer.writeln(tr('report.noLeaks'));
  } else {
    for (final item in leaks) {
      buffer.writeln(
        '- **${markdownInlineText(item.asset.name)}**：${markdownInlineText(item.reason)}。${markdownInlineText(item.suggestion)}',
      );
    }
  }
  return buffer.toString();
}

String dateStamp() {
  final now = DateTime.now();
  String two(int v) => v.toString().padLeft(2, '0');
  return '${now.year}${two(now.month)}${two(now.day)}_${two(now.hour)}${two(now.minute)}';
}

void showNativeSnack(BuildContext context, String text) {
  final messenger = ScaffoldMessenger.of(context);
  messenger.clearSnackBars();
  final bottom =
      MediaQuery.paddingOf(context).bottom +
      (valoraCompactSnackbars ? 92.0 : 24.0);
  messenger.showSnackBar(
    SnackBar(
      content: Text(text, maxLines: 2, overflow: TextOverflow.ellipsis),
      duration: const Duration(milliseconds: 1800),
      behavior: SnackBarBehavior.floating,
      margin: EdgeInsets.fromLTRB(16, 0, 16, bottom),
      dismissDirection: DismissDirection.horizontal,
      action: SnackBarAction(
        label: tr('common.close'),
        textColor: const Color(0xFF7CC6F2),
        onPressed: () => messenger.hideCurrentSnackBar(),
      ),
    ),
    snackBarAnimationStyle: _valoraAnimationStyle(
      context,
      enter: _ValoraMotion.control,
      exit: _ValoraMotion.press,
      spatial: true,
    ),
  );
}

String destructiveImpactText(DestructiveImpact impact) {
  final lines = <String>[];
  void add(String key, int count) {
    if (count > 0) {
      lines.add(tlf(tr(key), {'count': '$count'}));
    }
  }

  add('destructive.target', impact.targetCount);
  add('destructive.assets', impact.affectedAssets);
  add('destructive.wishes', impact.affectedWishes);
  add('destructive.categories', impact.affectedCategories);
  add('destructive.tags', impact.affectedTags);
  add('destructive.recoveryRecords', impact.affectedRecoveryRecords);
  add('destructive.snapshots', impact.affectedSnapshots);
  return lines.join(' · ');
}

Future<bool?> showDestructiveActionSheet(
  BuildContext context, {
  required String title,
  required String message,
  required String actionLabel,
  String? impactSummary,
}) {
  return showModalBottomSheet<bool>(
    context: context,
    useSafeArea: true,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    sheetAnimationStyle: _valoraSheetAnimationStyle(context),
    barrierLabel: tr('common.cancel'),
    builder: (sheetContext) {
      var submitting = false;
      return StatefulBuilder(
        builder: (context, setLocalState) => Semantics(
          container: true,
          scopesRoute: true,
          explicitChildNodes: true,
          label: title,
          child: ValoraGlassSheetSurface(
            radius: 30,
            child: Container(
              padding: EdgeInsets.fromLTRB(
                18,
                12,
                18,
                18 + MediaQuery.viewInsetsOf(context).bottom,
              ),
              decoration: BoxDecoration(
                color: valoraUseSceneLiquidGlass(context)
                    ? Colors.transparent
                    : Theme.of(context).scaffoldBackgroundColor,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(30),
                ),
                border: Border.all(
                  color: Theme.of(context).dividerColor.withOpacity(.35),
                ),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 42,
                      height: 4,
                      decoration: BoxDecoration(
                        color: kMuted.withOpacity(.45),
                        borderRadius: BorderRadius.circular(99),
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          color: const Color(0xFFFF6B5E).withOpacity(.15),
                          borderRadius: BorderRadius.circular(15),
                        ),
                        child: const Icon(
                          Icons.warning_amber_rounded,
                          color: Color(0xFFD84A3A),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          title,
                          style: const TextStyle(
                            fontSize: 19,
                            fontWeight: FontWeight.normal,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(message, style: const TextStyle(height: 1.45)),
                  if (impactSummary != null &&
                      impactSummary.trim().isNotEmpty) ...[
                    const SizedBox(height: 14),
                    Text(
                      tr('destructive.impact'),
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.normal,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFF6B5E).withOpacity(.08),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Text(
                        impactSummary,
                        style: const TextStyle(color: kMuted, height: 1.4),
                      ),
                    ),
                  ],
                  const SizedBox(height: 10),
                  Text(
                    tr('destructive.cancelNoChange'),
                    style: const TextStyle(color: kMuted, fontSize: 12),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: submitting
                              ? null
                              : () => Navigator.pop(sheetContext, false),
                          child: Text(tr('common.cancel')),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: FilledButton(
                          style: FilledButton.styleFrom(
                            backgroundColor: const Color(0xFFD84A3A),
                          ),
                          onPressed: submitting
                              ? null
                              : () {
                                  setLocalState(() => submitting = true);
                                  Navigator.pop(sheetContext, true);
                                },
                          child: Text(actionLabel),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    },
  );
}

void showUndoSnack(BuildContext context, String text) {
  final messenger = ScaffoldMessenger.of(context);
  final store = context.store;
  if (!store.canUndo) {
    showNativeSnack(context, text);
    return;
  }
  messenger.clearSnackBars();
  final bottom =
      MediaQuery.paddingOf(context).bottom +
      (valoraCompactSnackbars ? 92.0 : 24.0);
  messenger.showSnackBar(
    SnackBar(
      content: Text(text, maxLines: 2, overflow: TextOverflow.ellipsis),
      duration: const Duration(seconds: 5),
      behavior: SnackBarBehavior.floating,
      margin: EdgeInsets.fromLTRB(16, 0, 16, bottom),
      dismissDirection: DismissDirection.horizontal,
      action: SnackBarAction(
        label: tr('common.undo'),
        textColor: const Color(0xFF7CC6F2),
        onPressed: () async {
          final restored = await store.undoLastAction();
          if (!context.mounted) return;
          if (restored) {
            successHaptic();
            showNativeSnack(context, tr('common.undone'));
          } else {
            warningHaptic();
            showNativeSnack(context, tr('common.undoUnavailable'));
          }
        },
      ),
    ),
    snackBarAnimationStyle: _valoraAnimationStyle(
      context,
      enter: _ValoraMotion.control,
      exit: _ValoraMotion.press,
      spatial: true,
    ),
  );
}

Map<String, dynamic> nativeJsonMap(String? raw) {
  if (raw == null || raw.trim().isEmpty) return <String, dynamic>{};
  try {
    final decoded = jsonDecode(raw);
    if (decoded is Map<String, dynamic>) return decoded;
    if (decoded is Map)
      return decoded.map((key, value) => MapEntry(key.toString(), value));
  } catch (_) {}
  return <String, dynamic>{};
}

String appendLine(String current, String line) {
  final trimmed = line.trim();
  if (trimmed.isEmpty) return current;
  if (current.trim().isEmpty) return trimmed;
  return '${current.trim()}\n$trimmed';
}

String filePathFromUriText(String uri) {
  if (uri.startsWith('file://')) {
    try {
      return Uri.parse(uri).toFilePath();
    } catch (_) {}
  }
  return uri;
}

Future<bool> _importBarcode(
  BuildContext context, {
  required TextEditingController name,
  required TextEditingController note,
  required Set<String> tags,
}) async {
  mediumHaptic();
  final result = await NativeBridge.scanBarcodeFromImageResult();
  if (!context.mounted ||
      result.isCancelled ||
      showNativeBridgeFailure(context, result)) {
    return false;
  }
  final data = nativeJsonMap(result.value);
  final displayValue = data['displayValue']?.toString().trim() ?? '';
  final value = displayValue.isEmpty
      ? data['rawValue']?.toString().trim() ?? ''
      : displayValue;
  if (data['found'] != true || value.isEmpty) {
    showNativeSnack(context, tr('compose.barcodeNotFound'));
    return false;
  }
  if (name.text.trim().isEmpty) name.text = value.take(32);
  if (!tags.contains(tr('compose.tagScan'))) tags.add(tr('editor.tagScanned'));
  final line = tlf('compose.barcodeNote', {'value': value});
  final lines = const LineSplitter().convert(note.text);
  if (!lines.contains(line)) note.text = appendLine(note.text, line);
  showNativeSnack(context, tr('compose.barcodeWritten'));
  return true;
}

Future<bool> _importReceipt(
  BuildContext context, {
  required TextEditingController name,
  required TextEditingController price,
  required TextEditingController date,
  required TextEditingController note,
  required Set<String> tags,
  required bool suggestToday,
}) async {
  mediumHaptic();
  final result = await NativeBridge.recognizeReceiptFromImageResult();
  if (!context.mounted || showNativeBridgeFailure(context, result))
    return false;
  final data = nativeJsonMap(result.value);
  if (data['found'] != true) {
    showNativeSnack(context, tr('editor.ocrNoText'));
    return false;
  }
  final values = <TextEditingController, String>{
    name: (data['nameCandidate'] ?? '').toString().take(24),
    price: (data['priceCandidate'] ?? '').toString(),
    date: (data['dateCandidate'] ?? '').toString(),
    note: (data['fullText'] ?? '').toString().take(500),
  }..removeWhere((_, value) => value.trim().isEmpty);
  final labels = {
    name: tr('editor.assetName'),
    price: tr('editor.buyPrice'),
    date: tr('editor.purchaseDate'),
    note: tr('editor.ocrLabel'),
  };
  final selected = values.keys
      .where(
        (field) =>
            field == note ||
            field.text.trim().isEmpty ||
            (field == date &&
                suggestToday &&
                field.text == dateText(DateTime.now())),
      )
      .toSet();
  final confirmed = await showDialog<bool>(
    context: context,
    animationStyle: _valoraDialogAnimationStyle(context),
    builder: (dialogContext) => StatefulBuilder(
      builder: (context, setLocal) => AlertDialog(
        title: Text(tr('compose.receiptOcr')),
        scrollable: true,
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final entry in values.entries)
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                title: Text(labels[entry.key]!),
                subtitle: Text(
                  entry.key == note ||
                          entry.key.text.isEmpty ||
                          entry.key.text == entry.value
                      ? entry.value
                      : '${entry.key.text} → ${entry.value}',
                  maxLines: entry.key == note ? 4 : null,
                  overflow: TextOverflow.ellipsis,
                ),
                value: selected.contains(entry.key),
                onChanged: (checked) => setLocal(() {
                  if (checked == true) {
                    selected.add(entry.key);
                  } else {
                    selected.remove(entry.key);
                  }
                }),
              ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(tr('common.cancel')),
          ),
          FilledButton(
            onPressed: selected.isEmpty
                ? null
                : () => Navigator.pop(dialogContext, true),
            child: Text(tr('common.confirm')),
          ),
        ],
      ),
    ),
  );
  if (!context.mounted || confirmed != true) return false;
  for (final field in selected) {
    final value = values[field]!;
    field.text = field == note
        ? appendLine(field.text, '${tr('editor.ocrLabel')}\n$value')
        : value;
  }
  tags.add(tr('editor.tagReceiptOcr'));
  return true;
}

class _StickerBrushStroke {
  // Store the transform at the start of the stroke so later moves and zooms
  // keep the correction on the same source pixels.
  final bool contain;
  final double scale, dx, dy;
  final String mode;
  final List<Offset> points;
  final double radiusFactor;
  const _StickerBrushStroke({
    required this.mode,
    required this.points,
    required this.radiusFactor,
    required this.contain,
    required this.scale,
    required this.dx,
    required this.dy,
  });
}

class _StickerStrokePainter extends CustomPainter {
  final _StickerBrushStroke? activeStroke;
  const _StickerStrokePainter(this.activeStroke);

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = activeStroke;
    if (stroke == null || stroke.points.isEmpty) return;
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = math.max(1.0, stroke.radiusFactor * size.shortestSide * 2)
      ..color =
          (stroke.mode == 'restore'
                  ? const Color(0xFF44C27A)
                  : const Color(0xFFFF6B6B))
              .withOpacity(.72);
    final path = Path();
    final first = Offset(
      stroke.points.first.dx * size.width,
      stroke.points.first.dy * size.height,
    );
    path.moveTo(first.dx, first.dy);
    for (final point in stroke.points.skip(1)) {
      path.lineTo(point.dx * size.width, point.dy * size.height);
    }
    if (stroke.points.length == 1) {
      canvas.drawCircle(
        first,
        paint.strokeWidth / 2,
        Paint()..color = paint.color,
      );
    } else {
      canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _StickerStrokePainter oldDelegate) =>
      oldDelegate.activeStroke != activeStroke;
}

Future<ui.Image> _imageFromRgba(Uint8List pixels, int width, int height) {
  final completer = Completer<ui.Image>();
  decodeImageFromPixels(
    pixels,
    width,
    height,
    PixelFormat.rgba8888,
    (image) => completer.complete(image),
  );
  return completer.future;
}

Color _sampleCornerCleanupColor(Uint8List rgba, int width, int height) {
  const border = 18;
  int r = 0, g = 0, b = 0, count = 0;
  bool isBorder(int x, int y) =>
      x < border || y < border || x >= width - border || y >= height - border;
  for (int y = 0; y < height; y++) {
    for (int x = 0; x < width; x++) {
      if (!isBorder(x, y)) continue;
      final i = (y * width + x) * 4;
      final a = rgba[i + 3];
      if (a < 8) continue;
      r += rgba[i];
      g += rgba[i + 1];
      b += rgba[i + 2];
      count++;
    }
  }
  if (count == 0) return Colors.white;
  return Color.fromARGB(
    255,
    (r / count).round(),
    (g / count).round(),
    (b / count).round(),
  );
}

void _applyStickerPixelCleanup(
  Uint8List rgba,
  int width,
  int height, {
  required double edgeTune,
  required String cleanupMode,
  required double colorTolerance,
  required String recognitionMode,
}) {
  if (rgba.isEmpty || width <= 0 || height <= 0) return;
  final alpha = Uint8List(width * height);
  for (int p = 0, i = 3; p < alpha.length && i < rgba.length; p++, i += 4) {
    alpha[p] = rgba[i];
  }

  bool nearTransparent(int x, int y) {
    for (
      int yy = math.max(0, y - 1).toInt();
      yy <= math.min(height - 1, y + 1).toInt();
      yy++
    ) {
      for (
        int xx = math.max(0, x - 1).toInt();
        xx <= math.min(width - 1, x + 1).toInt();
        xx++
      ) {
        if (alpha[yy * width + xx] < 22) return true;
      }
    }
    return false;
  }

  final mode = recognitionMode;
  final baseCutoff = mode == 'aggressive'
      ? 46
      : mode == 'subject'
      ? 22
      : mode == 'edge'
      ? 28
      : 34;
  final cutoff = (baseCutoff - edgeTune * 24).clamp(4, 96).round();
  Color? targetColor;
  switch (cleanupMode) {
    case 'white':
      targetColor = Colors.white;
      break;
    case 'black':
      targetColor = Colors.black;
      break;
    case 'corner':
      targetColor = _sampleCornerCleanupColor(rgba, width, height);
      break;
  }
  final tolFactor = mode == 'aggressive'
      ? 1.25
      : mode == 'subject'
      ? 0.85
      : mode == 'edge'
      ? 1.0
      : 1.0;
  final tol = (colorTolerance * 130 * tolFactor).clamp(0, 130).toDouble();
  final tolSq = tol * tol;
  final edgeNegativeStrength = mode == 'aggressive'
      ? 0.90
      : mode == 'subject'
      ? 0.38
      : mode == 'edge'
      ? 0.60
      : 0.72;
  final edgePositiveStrength = mode == 'subject'
      ? 0.85
      : mode == 'edge'
      ? 0.70
      : mode == 'aggressive'
      ? 0.48
      : 0.55;
  final alphaZeroThreshold = mode == 'subject'
      ? 40
      : mode == 'edge'
      ? 58
      : mode == 'aggressive'
      ? 76
      : 68;

  for (int y = 0; y < height; y++) {
    for (int x = 0; x < width; x++) {
      final p = y * width + x;
      final i = p * 4;
      var a = alpha[p];
      if (a == 0) continue;
      final boundary = nearTransparent(x, y);

      if (a < cutoff) {
        rgba[i] = 0;
        rgba[i + 1] = 0;
        rgba[i + 2] = 0;
        rgba[i + 3] = 0;
        continue;
      }

      if (boundary && edgeTune.abs() > 0.01) {
        if (edgeTune < 0) {
          final factor = (1.0 + edgeTune * edgeNegativeStrength)
              .clamp(0.12, 1.0)
              .toDouble();
          a = (a * factor).round().clamp(0, 255).toInt();
          if (a < alphaZeroThreshold) a = 0;
        } else {
          final factor = (1.0 + edgeTune * edgePositiveStrength)
              .clamp(1.0, mode == 'subject' ? 1.95 : 1.75)
              .toDouble();
          a = (a * factor).round().clamp(0, 255).toInt();
        }
        rgba[i + 3] = a;
        if (a == 0) {
          rgba[i] = 0;
          rgba[i + 1] = 0;
          rgba[i + 2] = 0;
          continue;
        }
      }

      if (targetColor != null && tol > 0 && (boundary || a < 246)) {
        final dr = rgba[i] - targetColor.red;
        final dg = rgba[i + 1] - targetColor.green;
        final db = rgba[i + 2] - targetColor.blue;
        final distSq = (dr * dr + dg * dg + db * db).toDouble();
        if (distSq <= tolSq) {
          final distanceFactor = distSq <= 1 ? 0.0 : math.sqrt(distSq) / tol;
          final boundaryBoost = boundary
              ? (mode == 'aggressive'
                    ? 0.88
                    : mode == 'subject'
                    ? 0.52
                    : 0.72)
              : (mode == 'subject' ? 0.26 : 0.38);
          final newAlpha = (rgba[i + 3] * (distanceFactor * boundaryBoost))
              .round()
              .clamp(0, 255)
              .toInt();
          rgba[i + 3] = newAlpha;
          if (newAlpha == 0) {
            rgba[i] = 0;
            rgba[i + 1] = 0;
            rgba[i + 2] = 0;
          }
        }
      }
    }
  }
}

void _applyLightStickerEdgeEnhancement(
  Uint8List rgba,
  int width,
  int height, {
  required String recognitionMode,
  required double edgeTune,
}) {
  if (rgba.isEmpty || width <= 2 || height <= 2) return;
  final nextRgb = Uint8List.fromList(rgba);
  final rowStride = width * 4;
  final isEdgeMode = recognitionMode == 'edge';
  final smoothMix = (isEdgeMode ? .34 : .22) + edgeTune.clamp(0.0, 1.0) * .10;

  for (int y = 1; y < height - 1; y++) {
    for (int x = 1; x < width - 1; x++) {
      final p = y * width + x;
      final i = p * 4;
      final a = rgba[i + 3];
      final above = i - rowStride + 3;
      final middle = i + 3;
      final below = i + rowStride + 3;
      // No transparent neighbor means none of the edge rules can fire.
      if (a >= 22 &&
          rgba[above - 4] >= 22 &&
          rgba[above] >= 22 &&
          rgba[above + 4] >= 22 &&
          rgba[middle - 4] >= 22 &&
          rgba[middle + 4] >= 22 &&
          rgba[below - 4] >= 22 &&
          rgba[below] >= 22 &&
          rgba[below + 4] >= 22) {
        continue;
      }
      // Fully clear pixels without a solid neighbor stay unchanged.
      if (a == 0 &&
          rgba[above - 4] < 22 &&
          rgba[above] < 22 &&
          rgba[above + 4] < 22 &&
          rgba[middle - 4] < 22 &&
          rgba[middle + 4] < 22 &&
          rgba[below - 4] < 22 &&
          rgba[below] < 22 &&
          rgba[below + 4] < 22) {
        continue;
      }
      var solid = 0;
      var transparent = 0;
      var alphaSum = 0;
      var rSum = 0;
      var gSum = 0;
      var bSum = 0;
      var rgbCount = 0;
      for (int yy = -1; yy <= 1; yy++) {
        for (int xx = -1; xx <= 1; xx++) {
          final np = (y + yy) * width + (x + xx);
          final ni = np * 4;
          final na = rgba[ni + 3];
          alphaSum += na;
          if (na > 156) {
            solid++;
            rSum += rgba[ni];
            gSum += rgba[ni + 1];
            bSum += rgba[ni + 2];
            rgbCount++;
          } else if (na < 22) {
            transparent++;
          }
        }
      }

      // Remove isolated mask noise around the cutout edge.
      if (a > 0 && solid <= 1 && transparent >= 6) {
        nextRgb[i] = 0;
        nextRgb[i + 1] = 0;
        nextRgb[i + 2] = 0;
        nextRgb[i + 3] = 0;
        continue;
      }

      // Close tiny pin-holes generated by automatic segmentation. This is
      // intentionally conservative so manual erase strokes remain respected.
      if (a < 18 && solid >= 8 && rgbCount > 0) {
        final nextA = (alphaSum / 9).round().clamp(96, 255).toInt();
        nextRgb[i] = (rSum / rgbCount).round().clamp(0, 255).toInt();
        nextRgb[i + 1] = (gSum / rgbCount).round().clamp(0, 255).toInt();
        nextRgb[i + 2] = (bSum / rgbCount).round().clamp(0, 255).toInt();
        nextRgb[i + 3] = nextA;
        continue;
      }

      // Sub-pixel feathering near transparent pixels makes sticker edges less
      // jagged without adding a model dependency or APK size.
      final boundary = solid > 0 && transparent > 0;
      if (boundary && a > 0) {
        final avgA = (alphaSum / 9).round().clamp(0, 255).toInt();
        final mixed = (a * (1 - smoothMix) + avgA * smoothMix)
            .round()
            .clamp(0, 255)
            .toInt();
        final nextA = mixed < 16 ? 0 : mixed;
        nextRgb[i + 3] = nextA;
        if (nextA == 0) {
          nextRgb[i] = 0;
          nextRgb[i + 1] = 0;
          nextRgb[i + 2] = 0;
        }
      }
    }
  }

  rgba.setAll(0, nextRgb);
}

void _drawStickerWhiteEdge(
  Canvas canvas,
  ui.Image image,
  Rect dst,
  double srcW,
  double srcH,
  int canvasSize,
  double outlineWidth,
) {
  if (outlineWidth <= 0) return;
  final outlinePaint = Paint()
    ..isAntiAlias = true
    ..filterQuality = FilterQuality.high
    ..colorFilter = const ColorFilter.mode(Colors.white, BlendMode.srcIn);
  final radius = canvasSize * outlineWidth;
  final src = Rect.fromLTWH(0, 0, srcW, srcH);
  for (int step = 0; step < 16; step++) {
    final o = Offset.fromDirection(step * math.pi / 8, radius);
    canvas.drawImageRect(image, src, dst.shift(o), outlinePaint);
  }
}

void _applyBrushStrokesToSourceRgba(
  Uint8List targetRgba,
  Uint8List originalRgba,
  int width,
  int height,
  List<_StickerBrushStroke> strokes, {
  required int canvasSize,
}) {
  void applyPoint(int cx, int cy, int radius, String mode) {
    final r2 = radius * radius;
    final y0 = math.max(0, cy - radius);
    final y1 = math.min(height - 1, cy + radius);
    final x0 = math.max(0, cx - radius);
    final x1 = math.min(width - 1, cx + radius);
    for (int y = y0; y <= y1; y++) {
      for (int x = x0; x <= x1; x++) {
        final dx = x - cx;
        final dy = y - cy;
        if (dx * dx + dy * dy > r2) continue;
        final idx = (y * width + x) * 4;
        if (mode == 'erase') {
          targetRgba[idx] = 0;
          targetRgba[idx + 1] = 0;
          targetRgba[idx + 2] = 0;
          targetRgba[idx + 3] = 0;
        } else {
          targetRgba[idx] = originalRgba[idx];
          targetRgba[idx + 1] = originalRgba[idx + 1];
          targetRgba[idx + 2] = originalRgba[idx + 2];
          targetRgba[idx + 3] = originalRgba[idx + 3];
        }
      }
    }
  }

  for (final stroke in strokes) {
    if (stroke.points.isEmpty) continue;
    final drawScale =
        stroke.scale *
        canvasSize /
        (stroke.contain ? math.max(width, height) : math.min(width, height));
    final left =
        (canvasSize - width * drawScale) / 2 + stroke.dx * canvasSize * .42;
    final top =
        (canvasSize - height * drawScale) / 2 + stroke.dy * canvasSize * .42;
    for (int i = 0; i < stroke.points.length; i++) {
      final p = stroke.points[i];
      final canvasX = p.dx.clamp(0.0, 1.0) * canvasSize;
      final canvasY = p.dy.clamp(0.0, 1.0) * canvasSize;
      final imgX = ((canvasX - left) / drawScale).round();
      final imgY = ((canvasY - top) / drawScale).round();
      final radius = math.max(
        2,
        (stroke.radiusFactor * canvasSize / math.max(drawScale, 0.001)).round(),
      );
      applyPoint(imgX, imgY, radius, stroke.mode);
      if (i > 0) {
        final prev = stroke.points[i - 1];
        final prevCanvasX = prev.dx.clamp(0.0, 1.0) * canvasSize;
        final prevCanvasY = prev.dy.clamp(0.0, 1.0) * canvasSize;
        final prevImgX = ((prevCanvasX - left) / drawScale).round();
        final prevImgY = ((prevCanvasY - top) / drawScale).round();
        final steps = math.max(
          (math.max((imgX - prevImgX).abs(), (imgY - prevImgY).abs()) /
                  math.max(1, radius / 2))
              .ceil(),
          1,
        );
        for (int s = 1; s < steps; s++) {
          final t = s / steps;
          final ix = (prevImgX + (imgX - prevImgX) * t).round();
          final iy = (prevImgY + (imgY - prevImgY) * t).round();
          applyPoint(ix, iy, radius, stroke.mode);
        }
      }
    }
  }
}

typedef _StickerPixels = ({
  Uint8List rgba,
  int width,
  int height,
  int canvasSize,
  Rect visibleSource,
  double edgeTune,
  String cleanupMode,
  double colorTolerance,
  String recognitionMode,
  List<_StickerBrushStroke> strokes,
});

Uint8List _processStickerPixels(_StickerPixels job) {
  final pixels = job.rgba;
  _applyStickerPixelCleanup(
    pixels,
    job.width,
    job.height,
    edgeTune: job.edgeTune,
    cleanupMode: job.cleanupMode,
    colorTolerance: job.colorTolerance,
    recognitionMode: job.recognitionMode,
  );
  if (job.strokes.isNotEmpty) {
    final original =
        job.strokes.any(
          (stroke) => stroke.mode != 'erase' && stroke.points.isNotEmpty,
        )
        ? Uint8List.fromList(pixels)
        : pixels;
    _applyBrushStrokesToSourceRgba(
      pixels,
      original,
      job.width,
      job.height,
      job.strokes,
      canvasSize: job.canvasSize,
    );
  }
  _applyLightStickerEdgeEnhancement(
    pixels,
    job.width,
    job.height,
    recognitionMode: job.recognitionMode,
    edgeTune: job.edgeTune,
  );
  // Don't replace a valid cover with an empty mask or an off-canvas subject.
  final visible = job.visibleSource;
  for (var y = visible.top.floor(); y < visible.bottom; y++) {
    for (var x = visible.left.floor(); x < visible.right; x++) {
      if (pixels[(y * job.width + x) * 4 + 3] > 0) return pixels;
    }
  }
  throw StateError('Sticker has no visible pixels');
}

Future<Uint8List> renderAdjustedStickerPngBytes(
  String sourceUri, {
  required bool contain,
  required double scale,
  required double offsetXFactor,
  required double offsetYFactor,
  required double edgeTune,
  required String cleanupMode,
  required double colorTolerance,
  required String recognitionMode,
  List<_StickerBrushStroke> brushStrokes = const [],
  double outlineWidth = .02,
  int canvasSize = 1024,
}) async {
  final image = await _decodeCoverImage(
    sourceUri,
    canvasSize <= 384 ? 768 : 1536,
  );
  var processedImage = image;
  try {
    final raw = await image.toByteData(format: ImageByteFormat.rawRgba);
    if (raw == null) throw StateError('Could not read sticker pixels');
    final canvasSizeDouble = canvasSize.toDouble();
    final srcW = image.width.toDouble();
    final srcH = image.height.toDouble();
    final baseScale = contain
        ? math.min(canvasSizeDouble / srcW, canvasSizeDouble / srcH)
        : math.max(canvasSizeDouble / srcW, canvasSizeDouble / srcH);
    final drawScale = baseScale * scale;
    final drawW = srcW * drawScale;
    final drawH = srcH * drawScale;
    final left =
        (canvasSizeDouble - drawW) / 2 +
        offsetXFactor * canvasSizeDouble * 0.42;
    final top =
        (canvasSizeDouble - drawH) / 2 +
        offsetYFactor * canvasSizeDouble * 0.42;
    final job = (
      rgba: raw.buffer.asUint8List(raw.offsetInBytes, raw.lengthInBytes),
      width: image.width,
      height: image.height,
      canvasSize: canvasSize,
      visibleSource: Rect.fromLTWH(
        -left / drawScale,
        -top / drawScale,
        canvasSize / drawScale,
        canvasSize / drawScale,
      ).intersect(Rect.fromLTWH(0, 0, srcW, srcH)),
      edgeTune: edgeTune,
      cleanupMode: cleanupMode,
      colorTolerance: colorTolerance,
      recognitionMode: recognitionMode,
      strokes: brushStrokes,
    );
    final pixels = image.width * image.height > 65536
        ? await compute(_processStickerPixels, job)
        : _processStickerPixels(job);
    processedImage = await _imageFromRgba(pixels, image.width, image.height);
    final recorder = PictureRecorder();
    final canvas = Canvas(recorder);
    final dst = Rect.fromLTWH(left, top, drawW, drawH);
    _drawStickerWhiteEdge(
      canvas,
      processedImage,
      dst,
      srcW,
      srcH,
      canvasSize,
      outlineWidth,
    );
    canvas.drawImageRect(
      processedImage,
      Rect.fromLTWH(0, 0, srcW, srcH),
      dst,
      Paint()..filterQuality = FilterQuality.high,
    );
    return await _encodeCoverPicture(
      recorder.endRecording(),
      canvasSize,
      canvasSize,
    );
  } finally {
    if (!identical(processedImage, image)) processedImage.dispose();
    image.dispose();
  }
}

Future<String> saveAdjustedStickerImage(
  String sourceUri, {
  required bool contain,
  required double scale,
  required double offsetXFactor,
  required double offsetYFactor,
  required double edgeTune,
  required String cleanupMode,
  required double colorTolerance,
  required String recognitionMode,
  List<_StickerBrushStroke> brushStrokes = const [],
  String? destinationSource,
  double outlineWidth = .02,
}) async {
  final pngBytes = await renderAdjustedStickerPngBytes(
    sourceUri,
    contain: contain,
    scale: scale,
    offsetXFactor: offsetXFactor,
    offsetYFactor: offsetYFactor,
    edgeTune: edgeTune,
    cleanupMode: cleanupMode,
    colorTolerance: colorTolerance,
    recognitionMode: recognitionMode,
    brushStrokes: brushStrokes,
    outlineWidth: outlineWidth,
  );
  return _writeIconPng(
    destinationSource ?? sourceUri,
    'adjusted_sticker',
    pngBytes,
  );
}

class _StickerAdjustPreview extends StatefulWidget {
  final double outlineWidth;
  final String uri;
  final bool contain;
  final double scale;
  final double offsetXFactor;
  final double offsetYFactor;
  final double edgeTune;
  final String cleanupMode;
  final double colorTolerance;
  final String recognitionMode;
  final List<_StickerBrushStroke> strokes;
  final _StickerBrushStroke? activeStroke;
  final String toolMode;
  final double brushRadiusFactor;
  final ValueChanged<Offset>? onPanMove;
  final ValueChanged<Offset>? onStrokeStart;
  final ValueChanged<Offset>? onStrokeAppend;
  final VoidCallback? onStrokeEnd;
  const _StickerAdjustPreview({
    super.key,
    required this.outlineWidth,
    required this.uri,
    required this.contain,
    required this.scale,
    required this.offsetXFactor,
    required this.offsetYFactor,
    required this.edgeTune,
    required this.cleanupMode,
    required this.colorTolerance,
    required this.recognitionMode,
    required this.strokes,
    required this.activeStroke,
    required this.toolMode,
    required this.brushRadiusFactor,
    this.onPanMove,
    this.onStrokeStart,
    this.onStrokeAppend,
    this.onStrokeEnd,
  });

  @override
  State<_StickerAdjustPreview> createState() => _StickerAdjustPreviewState();
}

class _StickerAdjustPreviewState extends State<_StickerAdjustPreview> {
  Future<Uint8List>? _previewFuture;
  Uint8List? _lastPreviewBytes;
  int _revision = 0;
  bool _rendering = false;

  @override
  void initState() {
    super.initState();
    _refreshPreview();
  }

  @override
  void didUpdateWidget(covariant _StickerAdjustPreview oldWidget) {
    super.didUpdateWidget(oldWidget);
    final strokesChanged = !listEquals(oldWidget.strokes, widget.strokes);
    if (oldWidget.uri != widget.uri ||
        oldWidget.outlineWidth != widget.outlineWidth ||
        oldWidget.contain != widget.contain ||
        oldWidget.scale != widget.scale ||
        oldWidget.offsetXFactor != widget.offsetXFactor ||
        oldWidget.offsetYFactor != widget.offsetYFactor ||
        oldWidget.edgeTune != widget.edgeTune ||
        oldWidget.cleanupMode != widget.cleanupMode ||
        oldWidget.colorTolerance != widget.colorTolerance ||
        oldWidget.recognitionMode != widget.recognitionMode ||
        strokesChanged) {
      _refreshPreview();
    }
  }

  void _refreshPreview() {
    _revision++;
    if (!_rendering) unawaited(_renderPreviews());
  }

  Future<void> _renderPreviews() async {
    _rendering = true;
    try {
      while (mounted) {
        final revision = _revision;
        final future = _buildPreview();
        setState(() {
          _previewFuture = future;
        });
        try {
          final bytes = await future;
          if (mounted && revision == _revision) {
            setState(() {
              _lastPreviewBytes = bytes;
            });
          }
        } catch (_) {
          // FutureBuilder keeps the last successful preview visible.
        }
        if (revision == _revision) break;
      }
    } finally {
      _rendering = false;
    }
  }

  Future<Uint8List> _buildPreview() {
    return renderAdjustedStickerPngBytes(
      widget.uri,
      contain: widget.contain,
      scale: widget.scale,
      offsetXFactor: widget.offsetXFactor,
      offsetYFactor: widget.offsetYFactor,
      edgeTune: widget.edgeTune,
      cleanupMode: widget.cleanupMode,
      colorTolerance: widget.colorTolerance,
      recognitionMode: widget.recognitionMode,
      brushStrokes: widget.strokes,
      outlineWidth: widget.outlineWidth,
      canvasSize: 384,
    );
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final size = math.min(constraints.maxWidth, constraints.maxHeight);
        Offset normalize(Offset local) => Offset(
          (local.dx / math.max(1, size)).clamp(0.0, 1.0),
          (local.dy / math.max(1, size)).clamp(0.0, 1.0),
        );
        return GestureDetector(
          onPanCancel: widget.onStrokeEnd,
          onPanStart: (details) {
            if (widget.toolMode != 'move')
              widget.onStrokeStart?.call(normalize(details.localPosition));
          },
          onPanUpdate: (details) {
            if (widget.toolMode == 'move') {
              widget.onPanMove?.call(
                Offset(
                  details.delta.dx / math.max(1, size),
                  details.delta.dy / math.max(1, size),
                ),
              );
            } else {
              widget.onStrokeAppend?.call(normalize(details.localPosition));
            }
          },
          onPanEnd: (_) {
            if (widget.toolMode != 'move') widget.onStrokeEnd?.call();
          },
          child: ClipRRect(
            borderRadius: BorderRadius.circular(26),
            child: Container(
              color: _iconCanvasColor(context),
              child: Stack(
                children: [
                  Positioned.fill(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        border: Border.all(
                          color: (context.isDark ? Colors.white : Colors.black)
                              .withOpacity(.05),
                        ),
                        borderRadius: BorderRadius.circular(26),
                      ),
                    ),
                  ),
                  Positioned.fill(
                    child: FutureBuilder<Uint8List>(
                      future: _previewFuture,
                      initialData: _lastPreviewBytes,
                      builder: (context, snapshot) {
                        final bytes = snapshot.data ?? _lastPreviewBytes;
                        if (snapshot.hasError) {
                          return Center(
                            child: Text(tr('iconEditor.invalidPhoto')),
                          );
                        }
                        if (bytes == null || bytes.isEmpty) {
                          return const Center(
                            child: _ValoraBusyIndicator(strokeWidth: 2),
                          );
                        }
                        return Image.memory(
                          bytes,
                          fit: BoxFit.contain,
                          gaplessPlayback: true,
                        );
                      },
                    ),
                  ),
                  if (_lastPreviewBytes != null)
                    Positioned(
                      right: 12,
                      bottom: 12,
                      child: FutureBuilder<Uint8List>(
                        future: _previewFuture,
                        builder: (context, snapshot) {
                          if (snapshot.connectionState !=
                              ConnectionState.waiting) {
                            return const SizedBox.shrink();
                          }
                          return Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.black.withOpacity(.38),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const SizedBox(
                                  width: 12,
                                  height: 12,
                                  child: _ValoraBusyIndicator(
                                    strokeWidth: 1.6,
                                    color: Colors.white,
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  tr('sticker.updating'),
                                  style: const TextStyle(
                                    fontSize: 11,
                                    color: Colors.white,
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    ),
                  Positioned.fill(
                    child: IgnorePointer(
                      child: RepaintBoundary(
                        child: CustomPaint(
                          painter: _StickerStrokePainter(widget.activeStroke),
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    right: 10,
                    top: 10,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black.withOpacity(.42),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        widget.contain
                            ? tr('sticker.contain')
                            : tr('sticker.fill'),
                        style: const TextStyle(
                          fontSize: 11,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    left: 10,
                    top: 10,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black.withOpacity(.42),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        widget.toolMode == 'move'
                            ? tr('sticker.livePreview')
                            : widget.toolMode == 'erase'
                            ? tr('sticker.eraseTrim')
                            : tr('sticker.restoreTrim'),
                        style: const TextStyle(
                          fontSize: 11,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

Future<Size> _decodeImageSizeFromUri(String sourceUri) async {
  final buffer = await ui.ImmutableBuffer.fromFilePath(
    filePathFromUriText(sourceUri),
  );
  try {
    final descriptor = await ui.ImageDescriptor.encoded(buffer);
    try {
      return Size(descriptor.width.toDouble(), descriptor.height.toDouble());
    } finally {
      descriptor.dispose();
    }
  } finally {
    buffer.dispose();
  }
}

Future<ui.Image> _decodeCoverImage(String sourceUri, int maxSide) async {
  final buffer = await ui.ImmutableBuffer.fromFilePath(
    filePathFromUriText(sourceUri),
  );
  try {
    final descriptor = await ui.ImageDescriptor.encoded(buffer);
    try {
      final longest = math.max(descriptor.width, descriptor.height);
      final codec = await descriptor.instantiateCodec(
        targetWidth: longest > maxSide
            ? math.max(1, (maxSide * descriptor.width / longest).round())
            : descriptor.width,
        targetHeight: longest > maxSide
            ? math.max(1, (maxSide * descriptor.height / longest).round())
            : descriptor.height,
      );
      try {
        return (await codec.getNextFrame()).image;
      } finally {
        codec.dispose();
      }
    } finally {
      descriptor.dispose();
    }
  } finally {
    buffer.dispose();
  }
}

Future<Uint8List> _encodeCoverPicture(
  ui.Picture picture,
  int width,
  int height,
) async {
  try {
    final image = await picture.toImage(width, height);
    try {
      final png = await image.toByteData(format: ImageByteFormat.png);
      if (png == null) throw StateError('PNG encoding failed');
      return png.buffer.asUint8List(png.offsetInBytes, png.lengthInBytes);
    } finally {
      image.dispose();
    }
  } finally {
    picture.dispose();
  }
}

Future<String> _writeIconPng(
  String sourceUri,
  String prefix,
  Uint8List bytes,
) async {
  final parent = File(filePathFromUriText(sourceUri)).parent.path;
  final id = newId(prefix);
  final temporary = File('$parent/.$id.png');
  try {
    await temporary.writeAsBytes(bytes, flush: true);
    final output = await temporary.rename('$parent/$id.png');
    return output.uri.toString();
  } finally {
    await _deleteEditorFile(temporary.uri.toString());
  }
}

Rect _fitContainRect(Size imageSize, Size boxSize) {
  if (imageSize.width <= 0 ||
      imageSize.height <= 0 ||
      boxSize.width <= 0 ||
      boxSize.height <= 0) {
    return Rect.zero;
  }
  final scale = math.min(
    boxSize.width / imageSize.width,
    boxSize.height / imageSize.height,
  );
  final drawW = imageSize.width * scale;
  final drawH = imageSize.height * scale;
  final left = (boxSize.width - drawW) / 2;
  final top = (boxSize.height - drawH) / 2;
  return Rect.fromLTWH(left, top, drawW, drawH);
}

Rect _defaultSquareCropForImageSize(Size imageSize) {
  const visibleSide = 0.76;
  if (imageSize.width <= 0 || imageSize.height <= 0) {
    return const Rect.fromLTWH(0.12, 0.12, 0.76, 0.76);
  }
  final shortest = math.min(imageSize.width, imageSize.height);
  final sidePx = shortest * visibleSide;
  final w = sidePx / imageSize.width;
  final h = sidePx / imageSize.height;
  return Rect.fromLTWH((1 - w) / 2, (1 - h) / 2, w, h);
}

/// Resizes a square in display pixels and returns normalized image coordinates.
Rect resizeSquareCrop(
  Rect crop,
  Size displayedImage,
  Alignment corner,
  Offset drag,
) {
  final w = displayedImage.width, h = displayedImage.height;
  if (w <= 0 || h <= 0) return crop;
  final left = corner.x < 0, top = corner.y < 0;
  final anchorX = (left ? crop.right : crop.left) * w;
  final anchorY = (top ? crop.bottom : crop.top) * h;
  final limit = math.min(
    left ? anchorX : w - anchorX,
    top ? anchorY : h - anchorY,
  );
  final delta = (corner.x * drag.dx + corner.y * drag.dy) / 2;
  final side = (crop.width * w + delta).clamp(
    math.min(limit, math.min(w, h) * .16),
    limit,
  );
  return Rect.fromLTWH(
    (left ? anchorX - side : anchorX) / w,
    (top ? anchorY - side : anchorY) / h,
    side / w,
    side / h,
  );
}

Offset _normalizedPointFromLocal(Offset local, Rect imageRect) {
  if (imageRect.width <= 0 || imageRect.height <= 0)
    return const Offset(.5, .5);
  final dx = ((local.dx - imageRect.left) / imageRect.width)
      .clamp(0.0, 1.0)
      .toDouble();
  final dy = ((local.dy - imageRect.top) / imageRect.height)
      .clamp(0.0, 1.0)
      .toDouble();
  return Offset(dx, dy);
}

(RRect, RRect) _frameGeometry(
  double canvasSizeDouble,
  double frameWidthFactor,
  double cornerRadiusFactor,
  double cardInsetFactor,
) {
  final outerInset = canvasSizeDouble * cardInsetFactor;
  final cardRect = Rect.fromLTWH(
    outerInset,
    outerInset,
    canvasSizeDouble - outerInset * 2,
    canvasSizeDouble - outerInset * 2,
  );
  final radius = (canvasSizeDouble * cornerRadiusFactor)
      .clamp(0.0, cardRect.shortestSide / 2)
      .toDouble();
  final cardRRect = RRect.fromRectAndRadius(cardRect, Radius.circular(radius));
  final frameWidth = (canvasSizeDouble * frameWidthFactor)
      .clamp(0.0, cardRect.shortestSide * .48)
      .toDouble();
  final innerRect = cardRect.deflate(frameWidth);
  final innerRadius = (radius - frameWidth)
      .clamp(0.0, innerRect.shortestSide / 2)
      .toDouble();

  return (
    cardRRect,
    RRect.fromRectAndRadius(innerRect, Radius.circular(innerRadius)),
  );
}

Future<Uint8List> renderFramedCoverPngBytes(
  String sourceUri, {
  required Rect cropRect,
  required double frameWidthFactor,
  required double cornerRadiusFactor,
  required double cardInsetFactor,
  bool addFrame = true,
  int canvasSize = 1024,
}) async {
  final image = await _decodeCoverImage(sourceUri, 2048);
  try {
    final recorder = PictureRecorder();
    final canvas = Canvas(recorder);
    final side = canvasSize.toDouble();
    final source = Rect.fromLTRB(
      cropRect.left * image.width,
      cropRect.top * image.height,
      cropRect.right * image.width,
      cropRect.bottom * image.height,
    );
    var destination = Offset.zero & Size.square(side);
    if (addFrame) {
      final (card, photo) = _frameGeometry(
        side,
        frameWidthFactor,
        cornerRadiusFactor,
        cardInsetFactor,
      );
      canvas.drawShadow(
        Path()..addRRect(card),
        Colors.black.withOpacity(.18),
        18,
        true,
      );
      canvas.drawRRect(card, Paint()..color = Colors.white);
      canvas.clipRRect(photo);
      destination = photo.outerRect;
    }
    canvas.drawImageRect(
      image,
      source,
      destination,
      Paint()..filterQuality = FilterQuality.high,
    );
    return await _encodeCoverPicture(
      recorder.endRecording(),
      canvasSize,
      canvasSize,
    );
  } finally {
    image.dispose();
  }
}

Future<String> saveFramedCoverImage(
  String sourceUri, {
  required Rect cropRect,
  required double frameWidthFactor,
  required double cornerRadiusFactor,
  required double cardInsetFactor,
  bool addFrame = true,
}) async {
  final png = await renderFramedCoverPngBytes(
    sourceUri,
    cropRect: cropRect,
    frameWidthFactor: frameWidthFactor,
    cornerRadiusFactor: cornerRadiusFactor,
    cardInsetFactor: cardInsetFactor,
    addFrame: addFrame,
  );
  return _writeIconPng(
    sourceUri,
    addFrame ? 'framed_cover' : 'cropped_cover',
    png,
  );
}

class _CropSelectionPainter extends CustomPainter {
  final Rect imageRect;
  final Rect cropRect;
  final double borderRadius;
  const _CropSelectionPainter({
    required this.imageRect,
    required this.cropRect,
    required this.borderRadius,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final full = Path()..addRect(Offset.zero & size);
    final crop = Path()
      ..addRRect(
        RRect.fromRectAndRadius(cropRect, Radius.circular(borderRadius)),
      );
    final mask = Path.combine(PathOperation.difference, full, crop);
    canvas.drawPath(mask, Paint()..color = Colors.black.withOpacity(.38));
    final grid = Paint()
      ..color = Colors.white54
      ..strokeWidth = 1;
    canvas.save();
    canvas.clipPath(crop);
    for (final fraction in [1 / 3, 2 / 3]) {
      final x = cropRect.left + cropRect.width * fraction;
      final y = cropRect.top + cropRect.height * fraction;
      canvas.drawLine(
        Offset(x, cropRect.top),
        Offset(x, cropRect.bottom),
        grid,
      );
      canvas.drawLine(
        Offset(cropRect.left, y),
        Offset(cropRect.right, y),
        grid,
      );
    }
    canvas.restore();
    canvas.drawRRect(
      RRect.fromRectAndRadius(cropRect, Radius.circular(borderRadius)),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = Colors.white,
    );
  }

  @override
  bool shouldRepaint(covariant _CropSelectionPainter oldDelegate) =>
      oldDelegate.imageRect != imageRect ||
      oldDelegate.cropRect != cropRect ||
      oldDelegate.borderRadius != borderRadius;
}

class _DirectCropSelectionPreview extends StatefulWidget {
  final String uri;
  final Size imageSize;
  final Rect cropRect;
  final double borderRadius;
  final ValueChanged<Rect> onCropRectChanged;
  const _DirectCropSelectionPreview({
    required this.uri,
    required this.imageSize,
    required this.cropRect,
    required this.borderRadius,
    required this.onCropRectChanged,
  });

  @override
  State<_DirectCropSelectionPreview> createState() =>
      _DirectCropSelectionPreviewState();
}

class _DirectCropSelectionPreviewState
    extends State<_DirectCropSelectionPreview> {
  late Offset _origin;
  late Rect _initial;

  void _start(DragStartDetails details) {
    _origin = details.globalPosition;
    _initial = widget.cropRect;
  }

  @override
  Widget build(BuildContext context) {
    final cropRect = widget.cropRect;
    final imageSize = widget.imageSize;
    final file = File(filePathFromUriText(widget.uri));
    return LayoutBuilder(
      builder: (context, constraints) {
        final areaSize = Size(constraints.maxWidth, constraints.maxHeight);
        final imageRect = _fitContainRect(imageSize, areaSize);
        final cropDisplayRect = Rect.fromLTRB(
          imageRect.left + cropRect.left * imageRect.width,
          imageRect.top + cropRect.top * imageRect.height,
          imageRect.left + cropRect.right * imageRect.width,
          imageRect.top + cropRect.bottom * imageRect.height,
        );

        Rect movedBy(Offset delta) {
          final x = (_initial.left + delta.dx / imageRect.width).clamp(
            0.0,
            math.max(0.0, 1 - _initial.width),
          );
          final y = (_initial.top + delta.dy / imageRect.height).clamp(
            0.0,
            math.max(0.0, 1 - _initial.height),
          );
          return Rect.fromLTWH(
            x.toDouble(),
            y.toDouble(),
            _initial.width,
            _initial.height,
          );
        }

        Widget handle(Alignment corner) {
          final point = corner.withinRect(cropDisplayRect);
          return Positioned(
            left: point.dx - 24,
            top: point.dy - 24,
            width: 48,
            height: 48,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onPanStart: _start,
              onPanUpdate: (details) => widget.onCropRectChanged(
                resizeSquareCrop(
                  _initial,
                  imageRect.size,
                  corner,
                  details.globalPosition - _origin,
                ),
              ),
              child: Center(
                child: Container(
                  width: 14,
                  height: 14,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.black26),
                    boxShadow: const [
                      BoxShadow(color: Colors.black26, blurRadius: 3),
                    ],
                  ),
                ),
              ),
            ),
          );
        }

        return ClipRRect(
          borderRadius: BorderRadius.circular(26),
          child: Container(
            color: _iconCanvasColor(context),
            child: Stack(
              children: [
                Positioned.fill(
                  child: Image.file(
                    file,
                    fit: BoxFit.contain,
                    cacheWidth: _coverPreviewWidth(imageSize),
                  ),
                ),
                Positioned.fill(
                  child: CustomPaint(
                    painter: _CropSelectionPainter(
                      imageRect: imageRect,
                      cropRect: cropDisplayRect,
                      borderRadius: widget.borderRadius,
                    ),
                  ),
                ),
                Positioned.fromRect(
                  rect: cropDisplayRect,
                  child: GestureDetector(
                    onPanStart: _start,
                    onPanUpdate: (details) => widget.onCropRectChanged(
                      movedBy(details.globalPosition - _origin),
                    ),
                    child: Container(color: Colors.transparent),
                  ),
                ),
                handle(Alignment.topLeft),
                handle(Alignment.topRight),
                handle(Alignment.bottomLeft),
                handle(Alignment.bottomRight),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _FramedCoverThumbnail extends StatelessWidget {
  const _FramedCoverThumbnail({
    required this.uri,
    required this.imageSize,
    required this.crop,
    required this.frameWidth,
    required this.radius,
    required this.inset,
  });

  final String uri;
  final Size imageSize;
  final Rect crop;
  final double frameWidth, radius, inset;

  @override
  Widget build(BuildContext context) {
    const side = 68.0;
    final (card, photo) = _frameGeometry(side, frameWidth, radius, inset);
    return ExcludeSemantics(
      child: SizedBox.square(
        dimension: side,
        child: Stack(
          children: [
            Positioned.fromRect(
              rect: card.outerRect,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(card.tlRadiusX),
                  boxShadow: const [
                    BoxShadow(color: Colors.black26, blurRadius: 2),
                  ],
                ),
              ),
            ),
            Positioned.fromRect(
              rect: photo.outerRect,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(photo.tlRadiusX),
                child: Stack(
                  children: [
                    Positioned(
                      left: -crop.left * photo.width / crop.width,
                      top: -crop.top * photo.height / crop.height,
                      width: photo.width / crop.width,
                      height: photo.height / crop.height,
                      child: Image.file(
                        File(filePathFromUriText(uri)),
                        fit: BoxFit.fill,
                        cacheWidth: _coverPreviewWidth(imageSize),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

List<Offset> _smoothTracePoints(List<Offset> raw, {int iterations = 2}) {
  if (raw.length < 3) return List<Offset>.from(raw);
  var points = List<Offset>.from(raw);
  for (int it = 0; it < iterations; it++) {
    final next = <Offset>[];
    for (int i = 0; i < points.length; i++) {
      final p0 = points[i];
      final p1 = points[(i + 1) % points.length];
      final q = Offset(p0.dx * .75 + p1.dx * .25, p0.dy * .75 + p1.dy * .25);
      final r = Offset(p0.dx * .25 + p1.dx * .75, p0.dy * .25 + p1.dy * .75);
      next
        ..add(q)
        ..add(r);
    }
    points = next;
  }
  return points
      .map(
        (p) => Offset(
          p.dx.clamp(0.0, 1.0).toDouble(),
          p.dy.clamp(0.0, 1.0).toDouble(),
        ),
      )
      .toList();
}

Path _pathFromPoints(List<Offset> points, {required bool close}) {
  final path = Path();
  if (points.isEmpty) return path;
  path.moveTo(points.first.dx, points.first.dy);
  for (final point in points.skip(1)) {
    path.lineTo(point.dx, point.dy);
  }
  if (close && points.length > 2) path.close();
  return path;
}

class _TraceOverlayPainter extends CustomPainter {
  final Rect imageRect;
  final List<Offset> points;
  const _TraceOverlayPainter({required this.imageRect, required this.points});

  @override
  void paint(Canvas canvas, Size size) {
    if (points.isEmpty) return;
    final normalized = points.length > 3
        ? _smoothTracePoints(points, iterations: 1)
        : points;
    final mapped = normalized
        .map(
          (p) => Offset(
            imageRect.left + p.dx * imageRect.width,
            imageRect.top + p.dy * imageRect.height,
          ),
        )
        .toList();
    final path = _pathFromPoints(mapped, close: mapped.length > 2);
    if (mapped.length > 2) {
      final full = Path()..addRect(Offset.zero & size);
      final mask = Path.combine(PathOperation.difference, full, path);
      canvas.drawPath(mask, Paint()..color = Colors.black.withOpacity(.28));
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.fill
          ..color = const Color(0xFF7CC6F2).withOpacity(.10),
      );
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 8
          ..strokeJoin = StrokeJoin.round
          ..strokeCap = StrokeCap.round
          ..color = Colors.white.withOpacity(.88),
      );
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.2
          ..strokeJoin = StrokeJoin.round
          ..strokeCap = StrokeCap.round
          ..color = const Color(0xFF7CC6F2),
      );
    } else {
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..strokeJoin = StrokeJoin.round
          ..strokeCap = StrokeCap.round
          ..color = const Color(0xFF7CC6F2),
      );
    }
    // Show only a few anchor dots so the preview does not look jagged/noisy.
    final stride = math.max(1, (mapped.length / 18).ceil());
    for (int i = 0; i < mapped.length; i += stride) {
      final p = mapped[i];
      canvas.drawCircle(p, 3.6, Paint()..color = Colors.white);
      canvas.drawCircle(
        p,
        3.6,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2
          ..color = const Color(0xFF7CC6F2),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _TraceOverlayPainter oldDelegate) {
    if (oldDelegate.imageRect != imageRect ||
        oldDelegate.points.length != points.length)
      return true;
    if (points.isEmpty) return false;
    return oldDelegate.points.first != points.first ||
        oldDelegate.points.last != points.last;
  }
}

class _ManualTracePreview extends StatelessWidget {
  final String uri;
  final Size imageSize;
  final List<Offset> points;
  final ValueChanged<Offset> onPointStart;
  final ValueChanged<Offset> onPointAppend;
  const _ManualTracePreview({
    required this.uri,
    required this.imageSize,
    required this.points,
    required this.onPointStart,
    required this.onPointAppend,
  });

  @override
  Widget build(BuildContext context) {
    final file = File(filePathFromUriText(uri));
    return LayoutBuilder(
      builder: (context, constraints) {
        final areaSize = Size(constraints.maxWidth, constraints.maxHeight);
        final imageRect = _fitContainRect(imageSize, areaSize);
        return ClipRRect(
          borderRadius: BorderRadius.circular(26),
          child: Container(
            color: _iconCanvasColor(context),
            child: GestureDetector(
              onPanStart: (details) => onPointStart(
                _normalizedPointFromLocal(details.localPosition, imageRect),
              ),
              onPanUpdate: (details) => onPointAppend(
                _normalizedPointFromLocal(details.localPosition, imageRect),
              ),
              child: Stack(
                children: [
                  Positioned.fill(
                    child: RepaintBoundary(
                      child: Image.file(
                        file,
                        fit: BoxFit.contain,
                        cacheWidth: _coverPreviewWidth(imageSize),
                        gaplessPlayback: true,
                        filterQuality: FilterQuality.medium,
                      ),
                    ),
                  ),
                  Positioned.fill(
                    child: RepaintBoundary(
                      child: CustomPaint(
                        isComplex: true,
                        willChange: true,
                        painter: _TraceOverlayPainter(
                          imageRect: imageRect,
                          points: List<Offset>.of(points),
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    left: 10,
                    top: 10,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black.withOpacity(.42),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        tr('sticker.manualTrace'),
                        style: TextStyle(fontSize: 11, color: Colors.white),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

Future<String> saveTracedStickerImage(
  String sourceUri,
  List<Offset> points,
) async {
  final image = await _decodeCoverImage(sourceUri, 1800);
  try {
    final smooth = _smoothTracePoints(points, iterations: 2);
    final pixelPoints = smooth
        .map((p) => Offset(p.dx * image.width, p.dy * image.height))
        .toList();
    double minX = pixelPoints.map((e) => e.dx).reduce(math.min);
    double maxX = pixelPoints.map((e) => e.dx).reduce(math.max);
    double minY = pixelPoints.map((e) => e.dy).reduce(math.min);
    double maxY = pixelPoints.map((e) => e.dy).reduce(math.max);
    if (maxX - minX < 1 || maxY - minY < 1) {
      throw ArgumentError('Trace must enclose an area');
    }
    // The final render adds the adjustable white rim once. Keep transparent
    // space around the raw selection even where it touches a photo edge.
    final padding = math.max(maxX - minX, maxY - minY) * .045;
    minX -= padding;
    minY -= padding;
    maxX += padding;
    maxY += padding;
    final outW = math.max(1, (maxX - minX).ceil());
    final outH = math.max(1, (maxY - minY).ceil());
    final recorder = PictureRecorder();
    final canvas = Canvas(recorder);
    final path = _pathFromPoints(
      pixelPoints.map((p) => Offset(p.dx - minX, p.dy - minY)).toList(),
      close: true,
    );
    canvas.save();
    canvas.clipPath(path);
    canvas.drawImage(
      image,
      Offset(-minX, -minY),
      Paint()..filterQuality = FilterQuality.high,
    );
    canvas.restore();
    final bytes = await _encodeCoverPicture(
      recorder.endRecording(),
      outW,
      outH,
    );
    return await _writeIconPng(sourceUri, 'manual_trace_sticker', bytes);
  } finally {
    image.dispose();
  }
}

Future<void> restoreJsonFromText(BuildContext context, String? text) async {
  if (text == null || text.trim().isEmpty) {
    showNativeSnack(context, tr('restore.noData'));
    return;
  }
  final store = context.store;
  final outcome = await store.restoreFromJsonResult(
    text,
    createPreRestoreSnapshot: true,
    preRestoreLabel: tlf('恢复前快照 {date}', {'date': dateStamp()}),
  );
  if (!context.mounted) return;
  if (outcome == RestoreOutcome.success) {
    successHaptic();
    if (Navigator.canPop(context)) Navigator.pop(context);
    showNativeSnack(context, tr('restore.nativeSuccess'));
  } else {
    warningHaptic();
    final message = switch (outcome) {
      RestoreOutcome.dataChanged => 'store.dataChangedDuringRestore',
      RestoreOutcome.invalidData => 'restore.invalidJson',
      _ => 'restore.failed',
    };
    showNativeSnack(context, tr(message));
  }
}

Future<void> restoreDataArchiveFromPicker(BuildContext context) async {
  final store = context.store;
  final importResult = await NativeBridge.importDataArchiveResult();
  if (!context.mounted) {
    final stagingId = importResult.value?['stagingId']?.toString() ?? '';
    if (stagingId.trim().isNotEmpty) {
      await NativeBridge.discardDataArchive(stagingId);
    }
    return;
  }
  if (showNativeBridgeFailure(context, importResult)) return;
  final payload = importResult.value ?? <String, dynamic>{};
  if (payload.isEmpty) {
    if (context.mounted) showNativeSnack(context, tr('restore.noZip'));
    return;
  }
  final ok = payload['ok'] == true;
  final message = (payload['message'] ?? '').toString();
  final stagingId = (payload['stagingId'] ?? '').toString();
  Future<void> discardStaging() async {
    if (stagingId.trim().isNotEmpty)
      await NativeBridge.discardDataArchive(stagingId);
  }

  if (!ok) {
    warningHaptic();
    if (context.mounted)
      showNativeSnack(
        context,
        message.isEmpty ? tr('restore.zipReadFailed') : message,
      );
    return;
  }
  if (stagingId.trim().isEmpty) {
    warningHaptic();
    if (context.mounted) showNativeSnack(context, tr('restore.zipReadFailed'));
    return;
  }
  var jsonText = (payload['json'] ?? '').toString();
  final jsonPath = (payload['jsonPath'] ?? '').toString();
  if (jsonText.trim().isEmpty && jsonPath.trim().isNotEmpty) {
    try {
      jsonText = await File(filePathFromUriText(jsonPath)).readAsString();
    } catch (_) {
      jsonText = await NativeBridge.readPrivateTextFile(jsonPath) ?? '';
    }
  }
  if (jsonText.trim().isEmpty) {
    await discardStaging();
    warningHaptic();
    if (context.mounted) showNativeSnack(context, tr('restore.zipNoJson'));
    return;
  }
  Map<String, dynamic> prepared;
  try {
    prepared = store.prepareRestoreJson(jsonText);
  } catch (_) {
    await discardStaging();
    warningHaptic();
    if (context.mounted) showNativeSnack(context, tr('restore.zipJsonFailed'));
    return;
  }
  int countList(String key) {
    final value = prepared[key];
    if (value is List) return value.length;
    return 0;
  }

  final mediaCount = payload['mediaCount'] is num
      ? (payload['mediaCount'] as num).toInt()
      : 0;
  final sqliteCount = payload['sqliteCount'] is num
      ? (payload['sqliteCount'] as num).toInt()
      : 0;
  final entryCount = payload['entryCount'] is num
      ? (payload['entryCount'] as num).toInt()
      : 0;
  final assetCount = countList('assets');
  final wishCount = countList('wishes');
  final categoryCount = countList('categories');
  final tagCount = countList('tags');

  if (!context.mounted) {
    await discardStaging();
    return;
  }
  final confirmed = await showDialog<bool>(
    context: context,
    animationStyle: _valoraDialogAnimationStyle(context),
    builder: (dialogContext) => AlertDialog(
      title: Text(tr('restore.confirmTitle')),
      content: Text(
        tr('restore.confirmContent')
            .replaceAll('{assets}', '$assetCount')
            .replaceAll('{wishes}', '$wishCount')
            .replaceAll('{categories}', '$categoryCount')
            .replaceAll('{tags}', '$tagCount')
            .replaceAll('{media}', '$mediaCount')
            .replaceAll('{entries}', '$entryCount')
            .replaceAll('{sqlite}', '$sqliteCount'),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext, false),
          child: Text(tr('common.cancel')),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(dialogContext, true),
          child: Text(tr('restore.confirm')),
        ),
      ],
    ),
  );
  if (confirmed != true || !context.mounted) {
    await discardStaging();
    return;
  }

  final restoreBaseline = store._captureRestoreBaseline();
  final commitResult = await NativeBridge.commitDataArchiveResult(stagingId);
  if (!commitResult.isSuccess) {
    if (context.mounted) showNativeBridgeFailure(context, commitResult);
    return;
  }
  final committed = commitResult.value ?? <String, dynamic>{};
  if (committed['ok'] != true) {
    warningHaptic();
    if (context.mounted) {
      showNativeSnack(
        context,
        (committed['message'] ?? tr('restore.zipReadFailed')).toString(),
      );
    }
    return;
  }
  var committedJson = (committed['json'] ?? '').toString();
  final committedPath = (committed['jsonPath'] ?? '').toString();
  if (committedJson.trim().isEmpty && committedPath.trim().isNotEmpty) {
    try {
      committedJson = await File(filePathFromUriText(committedPath))
          .readAsString();
    } catch (_) {
      committedJson =
          await NativeBridge.readPrivateTextFile(committedPath) ?? '';
    }
  }
  if (!store._sameRestoreBaseline(restoreBaseline, store.exportMap())) {
    await NativeBridge.rollbackDataArchiveResult(stagingId);
    if (context.mounted) {
      warningHaptic();
      showNativeSnack(context, tr('store.dataChangedDuringRestore'));
    }
    return;
  }
  final outcome = committedJson.trim().isEmpty
      ? RestoreOutcome.failed
      : await store.restoreFromJsonResult(
          committedJson,
          createPreRestoreSnapshot: true,
          preRestoreLabel: '${tr('restore.autoSnapshot')} ${dateStamp()}',
        );
  final restored = outcome == RestoreOutcome.success;
  if (!restored) {
    await NativeBridge.rollbackDataArchiveResult(stagingId);
  } else {
    await NativeBridge.finalizeDataArchiveResult(stagingId);
  }
  if (!context.mounted) return;
  if (restored) {
    successHaptic();
    if (Navigator.canPop(context)) Navigator.pop(context);
    showNativeSnack(
      context,
      '${tr('restore.zipSuccess').replaceAll('{a}', '$assetCount').replaceAll('{m}', '$mediaCount')}',
    );
  } else {
    warningHaptic();
    showNativeSnack(
      context,
      tr(
        outcome == RestoreOutcome.dataChanged
            ? 'store.dataChangedDuringRestore'
            : 'restore.zipJsonFailed',
      ),
    );
  }
}

void showClipboardImportSheet(BuildContext context) {
  appSheet(
    context,
    title: tr('clipboard.title'),
    subtitle: tr('clipboard.subtitle'),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FilledButton.icon(
          onPressed: () async {
            final result = await NativeBridge.readClipboardResult();
            if (!context.mounted) return;
            if (showNativeBridgeFailure(context, result)) return;
            final text = result.value;
            if (result.isCancelled || text == null || text.trim().isEmpty) {
              showNativeSnack(context, tr('clipboard.empty'));
              return;
            }
            if (text.trimLeft().startsWith('{')) {
              if (context.mounted) await restoreJsonFromText(context, text);
            } else {
              if (!context.mounted) return;
              Navigator.pop(context);
              Navigator.of(context).push(
                softRoute(
                  ComposePage(
                    initialTab: ComposeTab.asset,
                    initialName: text.trim().split('\n').first.take(24),
                  ),
                ),
              );
            }
          },
          icon: const Icon(Icons.content_paste_go_rounded),
          label: Text(tr('clipboard.read')),
        ),
      ],
    ),
  );
}

List<String> collectLocalMediaPaths(AppStore store) {
  final paths = <String>{};
  void addValue(Object? value) {
    if (value is! String) return;
    final v = value.trim();
    if (v.isEmpty || !isValoraImageIcon(v)) return;
    final path = v.startsWith('file://') ? Uri.tryParse(v)?.path : v;
    if (path != null && path.startsWith('/')) paths.add(v);
  }

  void collectSnapshot(String raw, int depth) {
    if (depth >= 16) return;
    Object? decoded;
    try {
      decoded = jsonDecode(raw);
    } on FormatException {
      return;
    }
    if (decoded is! Map) return;
    for (final collection in ['assets', 'wishes']) {
      final records = decoded[collection];
      if (records is! List) continue;
      for (final record in records) {
        if (record is Map) addValue(record['iconValue'] ?? record['emoji']);
      }
    }
    final nested = decoded['snapshots'];
    if (nested is List) {
      for (final record in nested) {
        if (record is Map && record['payload'] is String) {
          collectSnapshot(record['payload'] as String, depth + 1);
        }
      }
    }
  }

  for (final asset in store.assets) {
    addValue(asset.iconValue);
  }
  for (final wish in store.wishes) {
    addValue(wish.iconValue);
  }
  for (final snapshot in store.snapshots) {
    collectSnapshot(snapshot.payload, 0);
  }
  return paths.toList();
}

String? checkedBackupJson(BuildContext context, AppStore store) {
  if (store.hasUnsafeSnapshots) {
    showNativeSnack(context, tr('store.unsafeSnapshotBackup'));
    return null;
  }
  return store.exportBackupJson();
}

Future<void> shareCompleteDataArchive(BuildContext context) async {
  final store = context.store;
  final json = checkedBackupJson(context, store);
  if (json == null) return;
  final mediaPaths = collectLocalMediaPaths(store);
  final result = await NativeBridge.shareDataArchiveResult(
    title: tr('archive.title'),
    fileName: 'zhipu_complete_backup_${dateStamp()}.zip',
    json: json,
    csv: buildAssetsCsv(store),
    markdown: buildMarkdownReport(store),
    mediaPaths: mediaPaths,
  );
  if (!context.mounted) return;
  if (showNativeBridgeFailure(context, result)) return;
  showNativeSnack(
    context,
    mediaPaths.isEmpty
        ? tr('archive.generated')
        : '${tr('archive.generatedWithMedia').replaceAll('{n}', '${mediaPaths.length}')}',
  );
}

void showReportExportSheet(BuildContext context) {
  final report = buildMarkdownReport(context.store);
  appSheet(
    context,
    title: tr('report.exportTitle'),
    subtitle: tr('report.exportSubtitle'),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FilledButton.icon(
          onPressed: () async {
            final result = await NativeBridge.exportTextFileResult(
              fileName: 'valora_report_${dateStamp()}.md',
              text: report,
              mimeType: 'text/markdown',
            );
            if (!context.mounted) return;
            if (showNativeBridgeFailure(context, result)) return;
            showNativeSnack(
              context,
              result.isCancelled || result.value == null
                  ? tr('common.exportCancelled')
                  : tr('report.exported'),
            );
          },
          icon: const Icon(Icons.save_alt_rounded),
          label: Text(tr('report.saveFile')),
        ),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: () async => NativeBridge.shareText(
            title: tr('report.shareTitle'),
            text: report,
          ),
          icon: const Icon(Icons.share_rounded),
          label: Text(tr('report.shareVia')),
        ),
      ],
    ),
  );
}
