package com.valora.assets;

import android.Manifest;
import android.app.Activity;
import android.app.AlarmManager;
import android.app.PendingIntent;
import android.appwidget.AppWidgetManager;
import android.content.ClipData;
import android.content.ClipboardManager;
import android.content.Context;
import android.content.Intent;
import android.content.SharedPreferences;
import android.content.ContentValues;
import android.database.Cursor;
import android.database.sqlite.SQLiteDatabase;
import android.database.sqlite.SQLiteOpenHelper;
import android.content.pm.PackageManager;
import android.content.pm.ShortcutInfo;
import android.content.pm.ShortcutManager;
import android.graphics.Color;
import android.graphics.drawable.Icon;
import android.net.Uri;
import android.os.Build;
import android.os.Bundle;
import android.os.VibrationEffect;
import android.os.Vibrator;
import android.provider.MediaStore;
import android.provider.Settings;
import android.view.View;
import android.view.Gravity;
import android.view.Window;
import android.view.WindowInsets;
import android.view.WindowInsetsController;

import androidx.annotation.NonNull;
import androidx.annotation.Nullable;
import androidx.activity.result.ActivityResult;
import androidx.activity.result.ActivityResultLauncher;
import androidx.activity.result.ActivityResultRegistry;
import androidx.activity.result.ActivityResultRegistryOwner;
import androidx.activity.result.contract.ActivityResultContract;
import androidx.activity.result.contract.ActivityResultContracts;
import androidx.core.app.ActivityOptionsCompat;
import androidx.core.content.FileProvider;

import androidx.lifecycle.Lifecycle;
import androidx.lifecycle.LifecycleOwner;
import androidx.lifecycle.LifecycleRegistry;

import com.google.mlkit.vision.text.chinese.ChineseTextRecognizerOptions;

import com.google.mlkit.vision.text.TextRecognizer;

import com.google.mlkit.vision.text.TextRecognition;

import com.google.mlkit.vision.text.Text;

import com.google.mlkit.vision.common.InputImage;


import com.google.mlkit.vision.barcode.common.Barcode;

import com.google.mlkit.vision.barcode.BarcodeScanning;

import com.google.mlkit.vision.barcode.BarcodeScanner;

import com.google.android.gms.tasks.Tasks;

import java.io.FileOutputStream;
import java.io.FileInputStream;
import java.io.FileWriter;
import java.io.FilterInputStream;
import java.io.IOException;

import java.io.File;

import android.security.keystore.KeyGenParameterSpec;
import android.security.keystore.KeyProperties;
import android.util.Base64;

import java.io.ByteArrayOutputStream;
import java.io.InputStream;
import java.io.OutputStream;
import java.nio.charset.StandardCharsets;
import java.security.KeyStore;
import java.security.GeneralSecurityException;
import java.security.MessageDigest;
import java.util.Arrays;
import java.util.Calendar;
import java.util.HashMap;
import java.util.ArrayList;
import java.util.Collections;
import java.util.Comparator;
import java.util.List;
import java.util.Map;
import java.util.LinkedHashSet;
import java.util.LinkedHashMap;
import java.util.Set;
import java.util.TimeZone;
import java.util.UUID;
import java.util.concurrent.ConcurrentHashMap;
import java.util.concurrent.ConcurrentMap;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import java.util.concurrent.Future;
import java.util.concurrent.FutureTask;
import java.util.concurrent.ThreadFactory;
import java.util.concurrent.TimeUnit;
import java.util.concurrent.atomic.AtomicBoolean;
import java.util.zip.ZipEntry;
import java.util.zip.ZipOutputStream;
import java.util.zip.ZipInputStream;

import javax.crypto.Cipher;
import javax.crypto.KeyGenerator;
import javax.crypto.SecretKey;
import javax.crypto.spec.GCMParameterSpec;

import org.json.JSONObject;
import org.json.JSONArray;
import org.json.JSONException;

import java.util.Iterator;

import io.flutter.embedding.android.FlutterActivity;
import io.flutter.embedding.engine.FlutterEngine;
import io.flutter.plugin.common.MethodChannel;

public class MainActivity extends FlutterActivity implements ActivityResultRegistryOwner, LifecycleOwner {
    private static final String STORE_CHANNEL = "valora/local_store";
    private static final String NATIVE_CHANNEL = "valora/native";
    private static final String PREFS_NAME = "valora_assets_store";
    private static final String STICKER_PREFS_NAME = "valora_sticker_engine";
    static final String SECURE_PREFS_NAME = "valora_secure_credentials";
    static final String SECURE_KEY_ALIAS = "valora_cloud_credentials_v1";
    static final String SECURE_IV = "iv";
    static final String SECURE_CIPHERTEXT = "ciphertext";
    private static final String KEY_JSON = "payload_json";
    private static final String ARCHIVE_STAGE_ROOT = "valora_archive_staging";
    private static final long ARCHIVE_MAX_COMPRESSED_BYTES = 50L * 1024L * 1024L;
    private static final long ARCHIVE_MAX_UNCOMPRESSED_BYTES = 250L * 1024L * 1024L;
    private static final long ARCHIVE_MAX_ENTRY_BYTES = 100L * 1024L * 1024L;
    private static final int ARCHIVE_MAX_ENTRIES = 2048;

    private static final int REQ_PICK_IMAGE = 4101;
    private static final int REQ_CAPTURE_PHOTO = 4102;
    private static final int REQ_OPEN_TEXT = 4103;
    private static final int REQ_CREATE_TEXT = 4104;
    private static final int REQ_SCAN_BARCODE = 4105;
    private static final int REQ_OCR_IMAGE = 4106;
    private static final int REQ_CUTOUT_IMAGE = 4107;
    private static final int REQ_CUTOUT_IMAGE_DETAILED = 4108;
    private static final int REQ_OPEN_ARCHIVE = 4109;
    private static final int REQ_CAMERA_PERMISSION = 7911;
    private static final long MAX_MEDIA_BYTES = 256L * 1024L * 1024L;
    private static final String MEDIA_CAPTURE_DIR = "valora_capture";
    private static final String MEDIA_PREFS_NAME = "valora_media_operation";
    private static final String MEDIA_PREF_PENDING_REQUEST = "pending_request";
    private static final String MEDIA_PREF_OPERATION = "operation";
    private static final String MEDIA_PREF_CAPTURE_PATH = "capture_path";
    private static final String MEDIA_PREF_CAPTURE_URI = "capture_uri";
    private static final String STATE_ACTIVITY_RESULT_REGISTRY = "valora.activity_result_registry";
    private static final String STATE_PENDING_REQUEST = "valora.pending_request";
    private static final String STATE_PENDING_OPERATION = "valora.pending_operation";
    private static final String STATE_CAPTURE_PATH = "valora.capture_path";
    private static final String STATE_CAPTURE_URI = "valora.capture_uri";
    private static final String SEGMENTATION_PREFS_NAME = "valora_subject_segmentation";
    private static final String SEGMENTATION_STATUS = "status";
    private static final String SEGMENTATION_DETAIL = "detail";
    private static final String SEGMENTATION_STATUS_DOWNLOADING = "downloading";
    private static final String SEGMENTATION_STATUS_READY = "ready";
    private static final String SEGMENTATION_STATUS_UNAVAILABLE = "unavailable";

    private LocalStoreDb storeDb;
    private MethodChannel nativeChannel;
    private SharedPreferences cloudBackupStatusPreferences;
    private SharedPreferences.OnSharedPreferenceChangeListener cloudBackupStatusListener;
    private MethodChannel.Result pendingResult;
    private int pendingRequestCode;
    private String pendingOperation;
    private String pendingCapturePath;
    private String pendingCaptureUri;
    private Intent pendingLaunchIntent;
    private boolean pendingLegacyImageFallback;
    private boolean restoredMediaOperation;
    private final AtomicBoolean stickerCutoutRunning = new AtomicBoolean();
    private String pendingSaveText;
    private String pendingSaveMimeType;
    private String lastIntentInfo = "";
    private volatile String storageMigrationErrorCode;
    private volatile String storageMigrationErrorMessage;

    // SQLite writes stay on one queue so Flutter's save and validation revisions
    // cannot overtake one another. Archive/media work uses a separate pool so a
    // large file never blocks the database queue or the Android main thread.
    private final ExecutorService databaseExecutor = Executors.newSingleThreadExecutor(
            namedThreadFactory("valora-db"));
    private final ExecutorService backgroundExecutor = Executors.newFixedThreadPool(
            2, namedThreadFactory("valora-worker"));
    private final ConcurrentMap<String, Future<?>> runningOperations = new ConcurrentHashMap<>();
    private final ConcurrentMap<String, AtomicBoolean> operationCompletions = new ConcurrentHashMap<>();
    private final ConcurrentMap<String, MethodChannel.Result> operationResults = new ConcurrentHashMap<>();
    private final ConcurrentMap<String, String> operationNames = new ConcurrentHashMap<>();
    private final ThreadLocal<String> activeOperationId = new ThreadLocal<>();
    private final ThreadLocal<String> activeOperationName = new ThreadLocal<>();

    private interface BackgroundWork {
        Object run() throws Exception;
    }

    private interface BackgroundSuccess {
        void accept(Object value);
    }

    private static ThreadFactory namedThreadFactory(final String prefix) {
        return runnable -> {
            Thread thread = new Thread(runnable, prefix + "-" + UUID.randomUUID());
            thread.setDaemon(true);
            return thread;
        };
    }

    private final LifecycleRegistry lifecycleRegistry = new LifecycleRegistry(this);
    private final ActivityResultRegistry activityResultRegistry = new ActivityResultRegistry() {
        @Override
        public <I, O> void onLaunch(int requestCode,
                                    @NonNull ActivityResultContract<I, O> contract,
                                    I input,
                                    @Nullable ActivityOptionsCompat options) {
            Intent intent = contract.createIntent(MainActivity.this, input);
            if (options != null && Build.VERSION.SDK_INT >= 16) {
                MainActivity.this.startActivityForResult(intent, requestCode, options.toBundle());
            } else {
                MainActivity.this.startActivityForResult(intent, requestCode);
            }
        }
    };
    private ActivityResultLauncher<Intent> nativeActivityLauncher;

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        // Keep native Material dialogs on the same app theme instead of the launch theme.
        setTheme(R.style.NormalTheme);
        super.onCreate(savedInstanceState);
        lifecycleRegistry.handleLifecycleEvent(Lifecycle.Event.ON_CREATE);
        restoreMediaOperation(savedInstanceState);
        nativeActivityLauncher = activityResultRegistry.register(
                "valora.native.activity_result",
                this,
                new ActivityResultContracts.StartActivityForResult(),
                this::handleActivityResult);
        if (savedInstanceState != null) {
            Bundle registryState = savedInstanceState.getBundle(STATE_ACTIVITY_RESULT_REGISTRY);
            if (registryState != null) activityResultRegistry.onRestoreInstanceState(registryState);
        }
        cleanupStaleCaptureFiles();
        lastIntentInfo = intentToJson(getIntent());
    }

    @Override
    protected void onStart() {
        super.onStart();
        lifecycleRegistry.handleLifecycleEvent(Lifecycle.Event.ON_START);
    }

    @Override
    protected void onResume() {
        super.onResume();
        lifecycleRegistry.handleLifecycleEvent(Lifecycle.Event.ON_RESUME);
        // Notification permission can change in system settings without a
        // permission-result callback. Reconcile persisted reminders on return.
        databaseExecutor.execute(() -> ReminderScheduler.sync(getApplicationContext()));
    }

    @Override
    public void onPostResume() {
        super.onPostResume();
        // A MethodChannel.Result cannot survive process death. If the activity was
        // restored without a callback, surface a recoverable cancellation instead
        // of leaving Dart's original operation waiting forever.
        if (restoredMediaOperation && pendingResult == null && pendingRequestCode != 0
                && nativeChannel != null) {
            emitRecoveredOperation(pendingRequestCode, "abandoned_after_restart");
            clearPendingOperation();
        }
    }

    @Override
    protected void onPause() {
        lifecycleRegistry.handleLifecycleEvent(Lifecycle.Event.ON_PAUSE);
        super.onPause();
    }

    @Override
    protected void onStop() {
        lifecycleRegistry.handleLifecycleEvent(Lifecycle.Event.ON_STOP);
        super.onStop();
    }

    @Override
    protected void onDestroy() {
        for (Map.Entry<String, Future<?>> entry : runningOperations.entrySet()) {
            final String operationId = entry.getKey();
            final AtomicBoolean completion = operationCompletions.get(operationId);
            if (completion != null && completion.compareAndSet(false, true)) {
                entry.getValue().cancel(true);
                final MethodChannel.Result result = operationResults.get(operationId);
                if (result != null) result.error("cancelled", "Native operation cancelled", null);
            }
        }
        runningOperations.clear();
        operationCompletions.clear();
        operationResults.clear();
        operationNames.clear();
        if (cloudBackupStatusPreferences != null && cloudBackupStatusListener != null) {
            cloudBackupStatusPreferences.unregisterOnSharedPreferenceChangeListener(cloudBackupStatusListener);
        }
        cloudBackupStatusPreferences = null;
        cloudBackupStatusListener = null;
        nativeChannel = null;
        ReminderScheduler.abandonProvisionalReset();
        databaseExecutor.shutdownNow();
        backgroundExecutor.shutdownNow();
        lifecycleRegistry.handleLifecycleEvent(Lifecycle.Event.ON_DESTROY);
        super.onDestroy();
    }

    private void postToMain(Runnable callback) {
        if (callback == null) return;
        runOnUiThread(callback);
    }

    private void emitNativeProgress(final String operationId,
                                    final String operation,
                                    final String status,
                                    final long processed,
                                    final long total,
                                    final String message) {
        if (nativeChannel == null || operationId == null) return;
        final Map<String, Object> payload = new HashMap<>();
        payload.put("operationId", operationId);
        payload.put("operation", operation == null ? "native" : operation);
        payload.put("status", status == null ? "running" : status);
        payload.put("processed", processed);
        payload.put("total", total);
        if (message != null && !message.trim().isEmpty()) payload.put("message", message);
        postToMain(() -> {
            if (nativeChannel == null) return;
            try {
                nativeChannel.invokeMethod("nativeOperationProgress", payload);
            } catch (Exception ignored) {
                // Progress is advisory. The MethodChannel result remains authoritative.
            }
        });
    }

    private void reportProgress(long processed, long total, String message) {
        final String operationId = activeOperationId.get();
        if (operationId == null) return;
        emitNativeProgress(operationId, activeOperationName.get(), "running", processed, total, message);
    }

    private void submitBackground(final String operation,
                                  final ExecutorService executor,
                                  final BackgroundWork work,
                                  final MethodChannel.Result result) {
        submitBackground(operation, executor, work, result, operation + "_failed", null);
    }

    private void submitBackground(final String operation,
                                  final ExecutorService executor,
                                  final BackgroundWork work,
                                  final MethodChannel.Result result,
                                  final String failureCode,
                                  final BackgroundSuccess success) {
        submitBackground(operation, executor, work, result, failureCode, success, null);
    }

    private void submitBackground(final String operation,
                                  final ExecutorService executor,
                                  final BackgroundWork work,
                                  final MethodChannel.Result result,
                                  final String failureCode,
                                  final BackgroundSuccess success,
                                  final String requestedId) {
        final String operationId = requestedId != null ? requestedId : (operation == null || operation.trim().isEmpty()
                ? "native" : operation) + "_" + UUID.randomUUID().toString().replace("-", "");
        if (operationCompletions.putIfAbsent(operationId, new AtomicBoolean(false)) != null) {
            result.error(failureCode, "An operation with this ID is already running", null);
            return;
        }
        operationResults.put(operationId, result);
        operationNames.put(operationId, operation);
        final FutureTask<Void> task = new FutureTask<>(() -> {
            activeOperationId.set(operationId);
            activeOperationName.set(operation);
            emitNativeProgress(operationId, operation, "started", 0, -1, null);
            try {
                final Object value = work.run();
                postToMain(() -> {
                    if (!claimOperationCompletion(operationId)) {
                        discardAbandonedResult(value);
                        return;
                    }
                    removeOperation(operationId);
                    emitNativeProgress(operationId, operation, "completed", 1, 1, null);
                    if (success == null) result.success(value); else success.accept(value);
                });
            } catch (Exception error) {
                final boolean cancelled = Thread.currentThread().isInterrupted()
                        || isCancellationFailure(error);
                final String code = cancelled ? "cancelled"
                        : error instanceof ArchiveSharePaths.MissingMediaException
                        ? "archive_media_missing" : failureCode;
                final String message = cancelled
                        ? "Native operation cancelled"
                        : (error.getMessage() == null ? "Native operation failed" : error.getMessage());
                postToMain(() -> {
                    if (!claimOperationCompletion(operationId)) return;
                    removeOperation(operationId);
                    emitNativeProgress(operationId, operation, cancelled ? "cancelled" : "failed", 0, -1, null);
                    result.error(code, message, null);
                });
            } finally {
                activeOperationId.remove();
                activeOperationName.remove();
            }
            return null;
        });
        runningOperations.put(operationId, task);
        try {
            executor.execute(task);
        } catch (RuntimeException error) {
            postToMain(() -> {
                if (!claimOperationCompletion(operationId)) return;
                removeOperation(operationId);
                result.error(failureCode, "Native executor is unavailable", null);
            });
        }
    }

    private void discardAbandonedResult(Object value) {
        if (!(value instanceof ArchiveSharePayload)) return;
        File file = ((ArchiveSharePayload) value).file;
        if (file == null) return;
        file.delete();
        File operationDir = file.getParentFile();
        if (operationDir != null) operationDir.delete();
    }

    private boolean isCancellationFailure(Exception error) {
        return error instanceof InterruptedException
                || (error.getMessage() != null && "Operation cancelled".equals(error.getMessage()));
    }

    private void throwIfInterrupted() throws IOException {
        if (Thread.currentThread().isInterrupted()) throw new IOException("Operation cancelled");
    }

    private boolean claimOperationCompletion(String operationId) {
        final AtomicBoolean completion = operationCompletions.get(operationId);
        return completion != null && completion.compareAndSet(false, true);
    }

    private void removeOperation(String operationId) {
        runningOperations.remove(operationId);
        operationCompletions.remove(operationId);
        operationResults.remove(operationId);
        operationNames.remove(operationId);
    }

    @Override
    protected void onSaveInstanceState(@NonNull Bundle outState) {
        super.onSaveInstanceState(outState);
        Bundle registryState = new Bundle();
        activityResultRegistry.onSaveInstanceState(registryState);
        outState.putBundle(STATE_ACTIVITY_RESULT_REGISTRY, registryState);
        outState.putInt(STATE_PENDING_REQUEST, pendingRequestCode);
        outState.putString(STATE_PENDING_OPERATION, pendingOperation);
        outState.putString(STATE_CAPTURE_PATH, pendingCapturePath);
        outState.putString(STATE_CAPTURE_URI, pendingCaptureUri);
    }

    @Override
    public ActivityResultRegistry getActivityResultRegistry() {
        return activityResultRegistry;
    }

    @Override
    public Lifecycle getLifecycle() {
        return lifecycleRegistry;
    }

    @Override
    protected void onNewIntent(Intent intent) {
        super.onNewIntent(intent);
        setIntent(intent);
        lastIntentInfo = intentToJson(intent);
        if (nativeChannel != null) {
            nativeChannel.invokeMethod("incomingShareChanged", lastIntentInfo);
        }
    }

    @Override
    public void onRequestPermissionsResult(int requestCode, String[] permissions,
                                           int[] grantResults) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults);
        if (requestCode == 7901) {
            databaseExecutor.execute(() -> ReminderScheduler.sync(getApplicationContext()));
        } else if (requestCode == REQ_CAMERA_PERMISSION
                && pendingRequestCode == REQ_CAPTURE_PHOTO
                && pendingResult != null) {
            if (grantResults.length > 0 && grantResults[0] == PackageManager.PERMISSION_GRANTED) {
                launchPendingActivity();
            } else {
                completePendingFailure("permission_denied", "Camera permission denied");
            }
        }
    }

    @Override
    public void configureFlutterEngine(@NonNull FlutterEngine flutterEngine) {
        super.configureFlutterEngine(flutterEngine);
        CoverTransition.register(this, flutterEngine);
        storeDb = new LocalStoreDb(this);
        databaseExecutor.execute(this::migrateSharedPreferencesToSqlite);

        new MethodChannel(flutterEngine.getDartExecutor().getBinaryMessenger(), STORE_CHANNEL)
                .setMethodCallHandler((call, result) -> {
                    if ("loadJson".equals(call.method)) {
                        submitBackground("database_load", databaseExecutor, () -> {
                            if (storageMigrationErrorCode != null) migrateSharedPreferencesToSqlite();
                            if (storageMigrationErrorCode != null) {
                                throw new IOException(storageMigrationErrorMessage == null
                                        ? "Storage migration failed" : storageMigrationErrorMessage);
                            }
                            return storeDb.loadResult();
                        }, result, "storage_read_failed", null);
                    } else if ("saveJson".equals(call.method)) {
                        submitBackground("database_save", databaseExecutor, () -> {
                            String json = call.argument("json");
                            String cloudJson = call.argument("cloudJson");
                            boolean provisional = Boolean.TRUE.equals(
                                    call.argument("provisionalReminderReset"));
                            String resetId = provisional
                                    ? ReminderScheduler.resetIdFromPayload(json) : null;
                            if (provisional && resetId == null) {
                                throw new IllegalArgumentException("Invalid provisional reminder reset");
                            }
                            if (provisional) ReminderScheduler.beginProvisionalReset(resetId);
                            try {
                                boolean saved = storeDb.saveJson(
                                        json == null ? "" : json, cloudJson, resetId);
                                if (!provisional && saved) {
                                    ReminderScheduler.savedAfterResetAbort(getApplicationContext());
                                }
                                return saved;
                            } catch (RuntimeException error) {
                                if (provisional) ReminderScheduler.abandonProvisionalReset();
                                throw error;
                            }
                        }, result, "storage_write_failed", null);
                    } else if ("saveJsonIfCurrent".equals(call.method)) {
                        submitBackground("database_compare_save", databaseExecutor, () ->
                                storeDb.saveJsonIfCurrent(
                                        call.argument("expectedJson"),
                                        call.argument("replacementJson")),
                                result, "storage_write_failed", null);
                    } else if ("markValidated".equals(call.method)) {
                        submitBackground("database_validate", databaseExecutor, () -> {
                            String json = call.argument("json");
                            return storeDb.markValidated(json == null ? "" : json);
                        }, result, "storage_snapshot_failed", null);
                    } else if ("restoreValidatedSnapshot".equals(call.method)) {
                        submitBackground("database_recover", databaseExecutor, () ->
                                storeDb.restoreValidatedSnapshot(
                                        call.argument("expectedJson"),
                                        call.argument("expectedValidatedJson")),
                                result, "storage_recovery_failed", null);
                    } else if ("loadCloudMetadata".equals(call.method)) {
                        submitBackground("cloud_metadata_load", databaseExecutor, () -> {
                            JSONObject metadata = CloudSyncMetadata.read(this,
                                    arg(call.argument("provider"), ""),
                                    arg(call.argument("serverUrl"), ""),
                                    arg(call.argument("remotePath"), ""),
                                    arg(call.argument("username"), ""));
                            return metadata == null ? null : metadata.toString();
                        }, result, "storage_read_failed", null);
                    } else if ("saveCloudMetadata".equals(call.method)) {
                        submitBackground("cloud_metadata_save", databaseExecutor, () ->
                                CloudSyncMetadata.write(this,
                                        arg(call.argument("provider"), ""),
                                        arg(call.argument("serverUrl"), ""),
                                        arg(call.argument("remotePath"), ""),
                                        arg(call.argument("username"), ""),
                                        new JSONObject(arg(call.argument("json"), "{}"))),
                                result, "storage_write_failed", null);
                    } else if ("takeCloudMetadata".equals(call.method)) {
                        submitBackground("cloud_metadata_take", databaseExecutor, () ->
                                CloudSyncMetadata.takeAndClear(this,
                                        arg(call.argument("provider"), ""),
                                        arg(call.argument("serverUrl"), ""),
                                        arg(call.argument("remotePath"), ""),
                                        arg(call.argument("username"), "")).toString(),
                                result, "storage_write_failed", null);
                    } else if ("restoreTakenCloudMetadata".equals(call.method)) {
                        submitBackground("cloud_metadata_restore", databaseExecutor, () -> {
                            Number revision = call.argument("revision");
                            if (revision == null) throw new IOException("Missing cloud metadata revision");
                            String raw = call.argument("metadata");
                            return CloudSyncMetadata.restoreIfCleared(this,
                                    arg(call.argument("provider"), ""),
                                    arg(call.argument("serverUrl"), ""),
                                    arg(call.argument("remotePath"), ""),
                                    arg(call.argument("username"), ""),
                                    revision.longValue(), raw == null ? null : new JSONObject(raw));
                        }, result, "storage_write_failed", null);
                    } else if ("clearCloudMetadata".equals(call.method)) {
                        submitBackground("cloud_metadata_clear", databaseExecutor, () ->
                                CloudSyncMetadata.clear(this,
                                        arg(call.argument("provider"), ""),
                                        arg(call.argument("serverUrl"), ""),
                                        arg(call.argument("remotePath"), ""),
                                        arg(call.argument("username"), "")),
                                result, "storage_write_failed", null);
                    } else if ("loadCloudBackupStatus".equals(call.method)) {
                        submitBackground("cloud_backup_status_load", databaseExecutor, () ->
                                CloudBackupStatus.read(this,
                                        arg(call.argument("provider"), ""),
                                        arg(call.argument("serverUrl"), ""),
                                        arg(call.argument("remotePath"), ""),
                                        arg(call.argument("credentialBinding"), "")),
                                result, "storage_read_failed", null);
                    } else if ("clearCloudBackupStatus".equals(call.method)) {
                        submitBackground("cloud_backup_status_clear", databaseExecutor, () ->
                                CloudBackupStatus.clearIfCurrent(this,
                                        arg(call.argument("provider"), ""),
                                        arg(call.argument("serverUrl"), ""),
                                        arg(call.argument("remotePath"), ""),
                                        arg(call.argument("credentialBinding"), ""),
                                        arg(call.argument("token"), "")),
                                result, "storage_write_failed", null);
                    } else if ("loadCredentials".equals(call.method)) {
                        submitBackground("credentials_load", databaseExecutor,
                                () -> loadSecureCredentials(), result,
                                "credentials_read_failed", null);
                    } else if ("saveCredentials".equals(call.method)) {
                        submitBackground("credentials_save", databaseExecutor, () -> {
                            String username = call.argument("username");
                            String password = call.argument("password");
                            String binding = call.argument("binding");
                            return saveSecureCredentials(
                                    username == null ? "" : username,
                                    password == null ? "" : password,
                                    binding);
                        }, result, "credentials_write_failed", null);
                    } else if ("clearCredentials".equals(call.method)) {
                        submitBackground("credentials_clear", databaseExecutor,
                                () -> clearSecureCredentials(), result,
                                "credentials_clear_failed", null);
                    } else if ("clearJson".equals(call.method)) {
                        submitBackground("database_clear", databaseExecutor,
                                () -> storeDb.clearJson(), result,
                                "storage_clear_failed", null);
                    } else {
                        result.notImplemented();
                    }
                });

        nativeChannel = new MethodChannel(flutterEngine.getDartExecutor().getBinaryMessenger(), NATIVE_CHANNEL);
        if (cloudBackupStatusPreferences != null && cloudBackupStatusListener != null) {
            cloudBackupStatusPreferences.unregisterOnSharedPreferenceChangeListener(cloudBackupStatusListener);
        }
        cloudBackupStatusPreferences = CloudBackupStatus.preferences(this);
        cloudBackupStatusListener = (preferences, key) -> postToMain(() -> {
            if (nativeChannel != null) nativeChannel.invokeMethod("cloudBackupStatusChanged", null);
        });
        cloudBackupStatusPreferences.registerOnSharedPreferenceChangeListener(cloudBackupStatusListener);
        nativeChannel.setMethodCallHandler((call, result) -> {
            result = NativeBridgeContract.wrap(result);
            switch (call.method) {
                case "configureSystemUi":
                    configureSystemUi();
                    result.success(true);
                    break;
                case "haptic":
                    triggerHaptic(arg(call.argument("style"), "light"));
                    result.success(true);
                    break;
                case "pickImage":
                    startSingleResult(result, REQ_PICK_IMAGE, buildPickImageIntent());
                    break;
                case "pickNativeDate":
                    // Date picking is implemented by the custom Flutter iOS-style picker.
                    // Keep the method for old Dart callers, but avoid shipping Material DatePicker.
                    result.success(null);
                    break;
                case "capturePhoto":
                    startCameraResult(result);
                    break;
                case "scanBarcodeFromImage":
                    startSingleResult(result, REQ_SCAN_BARCODE, buildPickImageIntent());
                    break;
                case "recognizeReceiptFromImage":
                    startSingleResult(result, REQ_OCR_IMAGE, buildPickImageIntent());
                    break;
                case "cutoutImageFromPicker":
                    startSingleResult(result, REQ_CUTOUT_IMAGE, buildPickImageIntent());
                    break;
                case "cutoutImageFromPickerDetailed":
                    startSingleResult(result, REQ_CUTOUT_IMAGE_DETAILED, buildPickImageIntent());
                    break;
                case "cutoutImageDetailed": {
                    String operationId = arg(call.argument("operationId"), "");
                    String sourceUri = arg(call.argument("sourceUri"), "");
                    if (!validStickerOperationId(operationId) || sourceUri.isEmpty()) {
                        result.error("invalid_input", "Cutout requires an image and operation ID", null);
                    } else {
                        startStickerCutout(Uri.parse(sourceUri), operationId, true, false, result);
                    }
                    break;
                }
                case "discardStickerCutout": {
                    String operationId = arg(call.argument("operationId"), "");
                    submitBackground("sticker_cleanup", backgroundExecutor, () -> {
                        deleteRecursively(stickerWorkDirectory(operationId));
                        return true;
                    }, result);
                    break;
                }
                case "setStickerEngineConfig":
                    setStickerEngineConfig(call.arguments);
                    result.success(true);
                    break;
                case "getStickerEngineConfig":
                    result.success(buildStickerEngineConfigJson());
                    break;
                case "getSubjectSegmentationStatus":
                    result.success(getSubjectSegmentationStatusJson());
                    break;
                case "persistImageUri":
                    submitBackground("image_persist", backgroundExecutor,
                            () -> persistImageUri(arg(call.argument("uri"), "")), result,
                            "persist_image_error", null);
                    break;
                case "importTextFile":
                    Intent open = new Intent(Intent.ACTION_OPEN_DOCUMENT);
                    open.addCategory(Intent.CATEGORY_OPENABLE);
                    open.setType(arg(call.argument("mimeType"), "*/*"));
                    startSingleResult(result, REQ_OPEN_TEXT, open);
                    break;
                case "exportTextFile":
                    pendingSaveText = arg(call.argument("text"), "");
                    pendingSaveMimeType = arg(call.argument("mimeType"), "text/plain");
                    Intent create = new Intent(Intent.ACTION_CREATE_DOCUMENT);
                    create.addCategory(Intent.CATEGORY_OPENABLE);
                    create.setType(pendingSaveMimeType);
                    create.putExtra(Intent.EXTRA_TITLE, arg(call.argument("fileName"), "valora_export.txt"));
                    startSingleResult(result, REQ_CREATE_TEXT, create);
                    break;
                case "shareText":
                    shareText(arg(call.argument("title"), "Valora"), arg(call.argument("text"), ""));
                    result.success(true);
                    break;
                case "shareDataArchive":
                    shareDataArchive(call.arguments, result);
                    break;
                case "importDataArchive":
                    Intent openArchive = new Intent(Intent.ACTION_OPEN_DOCUMENT);
                    openArchive.addCategory(Intent.CATEGORY_OPENABLE);
                    // 不限制 MIME。許多國產檔案管理器會把 .zip 標成 application/octet-stream、application/x-zip，甚至 */*，
                    // 之前加 EXTRA_MIME_TYPES 會導致部分裝置根本選不到 ZIP。
                    openArchive.setType("*/*");
                    openArchive.addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION);
                    openArchive.addFlags(Intent.FLAG_GRANT_PERSISTABLE_URI_PERMISSION);
                    startSingleResult(result, REQ_OPEN_ARCHIVE, openArchive);
                    break;
                case "commitDataArchive":
                    submitBackground("archive_commit", backgroundExecutor,
                            () -> commitDataArchive(arg(call.argument("stagingId"), "")), result);
                    break;
                case "discardDataArchive":
                    submitBackground("archive_discard", backgroundExecutor,
                            () -> discardDataArchive(arg(call.argument("stagingId"), "")), result);
                    break;
                case "rollbackDataArchive":
                    submitBackground("archive_rollback", backgroundExecutor,
                            () -> rollbackDataArchive(arg(call.argument("stagingId"), "")), result);
                    break;
                case "finalizeDataArchive":
                    submitBackground("archive_finalize", backgroundExecutor,
                            () -> finalizeDataArchive(arg(call.argument("stagingId"), "")), result);
                    break;
                case "readPrivateTextFile":
                    submitBackground("private_file_read", backgroundExecutor,
                            () -> readPrivateTextFile(arg(call.argument("path"), "")), result);
                    break;
                case "cancelNativeOperation":
                    String operationId = arg(call.argument("operationId"), "");
                    Future<?> operation = runningOperations.get(operationId);
                    AtomicBoolean completion = operationCompletions.get(operationId);
                    boolean cancelled = operation != null
                            && completion != null
                            && completion.compareAndSet(false, true);
                    if (cancelled) {
                        operation.cancel(true);
                        MethodChannel.Result operationResult = operationResults.get(operationId);
                        String operationName = operationNames.get(operationId);
                        removeOperation(operationId);
                        emitNativeProgress(operationId, operationName, "cancelled", 0, -1, null);
                        if (operationResult != null) {
                            operationResult.error("cancelled", "Native operation cancelled", null);
                        }
                    }
                    result.success(cancelled);
                    break;
                case "readClipboard":
                    result.success(readClipboardText());
                    break;
                case "writeClipboard":
                    writeClipboardText(arg(call.argument("text"), ""));
                    result.success(true);
                    break;
                case "scheduleNotification":
                    scheduleNotification(
                            arg(call.argument("title"), getString(R.string.notification_default_title)),
                            arg(call.argument("text"), getString(R.string.notification_default_text)),
                            longArg(call.argument("delayMillis"), 60000L)
                    );
                    result.success(true);
                    break;
                case "cancelNotifications":
                    cancelNotification();
                    result.success(true);
                    break;
                case "syncReminders":
                    submitBackground("reminder_sync", databaseExecutor,
                            () -> ReminderScheduler.sync(getApplicationContext()),
                            result, "reminder_sync_failed", null);
                    break;
                case "finishReminderReset":
                    submitBackground("reminder_reset", databaseExecutor,
                            () -> ReminderScheduler.finishProvisionalReset(getApplicationContext(),
                                    Boolean.TRUE.equals(call.argument("committed")),
                                    call.argument("resetId")),
                            result, "reminder_reset_failed", null);
                    break;
                case "getReminderStatus":
                    result.success(ReminderScheduler.status(this));
                    break;
                case "createShortcuts":
                    result.success(createDynamicShortcuts());
                    break;
                case "updateHomeWidget":
                    updateHomeWidget(call.arguments);
                    result.success(true);
                    break;
                case "enqueueCloudBackup": {
                    Future<?> backupEnqueue = CloudBackupWorker.enqueueAsync(getApplicationContext());
                    submitBackground("cloud_backup_enqueue", backgroundExecutor, () -> {
                        backupEnqueue.get();
                        return true;
                    }, result, "cloud_backup_enqueue_failed", null);
                    break;
                }
                case "getInitialIntentInfo":
                    result.success(lastIntentInfo);
                    break;
                case "requestNotificationPermission":
                    result.success(requestNotificationPermission());
                    break;
                case "openNotificationSettings":
                    openNotificationSettings();
                    result.success(true);
                    break;
                case "openAppSettings":
                    openAppSettings();
                    result.success(true);
                    break;
                default:
                    result.notImplemented();
            }
        });
    }


    private void migrateSharedPreferencesToSqlite() {
        storageMigrationErrorCode = null;
        storageMigrationErrorMessage = null;
        try {
            if (storeDb == null) return;
            SharedPreferences prefs = getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE);
            if (!storeDb.isEmpty()) {
                if (prefs.contains(KEY_JSON) && !prefs.edit().remove(KEY_JSON).commit()) {
                    throw new IllegalStateException("Legacy Valora data was not cleared");
                }
                return;
            }
            String legacy = prefs.getString(KEY_JSON, "");
            if (legacy != null && legacy.trim().length() > 0) {
                if (!storeDb.saveJson(legacy)) {
                    throw new IllegalStateException("Legacy Valora data was not saved");
                }
            }
            if (!prefs.edit().remove(KEY_JSON).commit()) {
                throw new IllegalStateException("Legacy Valora data was not cleared");
            }
        } catch (Exception e) {
            storageMigrationErrorCode = "storage_migration_failed";
            storageMigrationErrorMessage = e.getMessage();
        }
    }

    private Map<String, Object> loadSecureCredentials() throws Exception {
        return loadSecureCredentials(this);
    }

    static Map<String, Object> loadSecureCredentials(Context context) throws Exception {
        SharedPreferences prefs = context.getSharedPreferences(SECURE_PREFS_NAME, Context.MODE_PRIVATE);
        String ivText = prefs.getString(SECURE_IV, "");
        String ciphertextText = prefs.getString(SECURE_CIPHERTEXT, "");
        Map<String, Object> result = new HashMap<>();
        if (ivText == null || ivText.trim().isEmpty()
                || ciphertextText == null || ciphertextText.trim().isEmpty()) {
            result.put("status", "empty");
            return result;
        }
        String json = decryptSecurePayload(ivText, ciphertextText);
        JSONObject object = new JSONObject(json);
        result.put("status", "success");
        result.put("username", object.optString("username", ""));
        result.put("password", object.optString("password", ""));
        if (object.has("binding") && !object.isNull("binding")) {
            result.put("binding", object.optString("binding", ""));
        }
        return result;
    }

    private boolean saveSecureCredentials(String username, String password, String binding) throws Exception {
        if (username == null) username = "";
        if (password == null) password = "";
        if (username.trim().isEmpty() && password.isEmpty()) {
            return clearSecureCredentials();
        }
        JSONObject object = new JSONObject();
        object.put("username", username.trim());
        object.put("password", password);
        if (binding != null && !binding.isEmpty()) object.put("binding", binding);
        Cipher cipher = Cipher.getInstance("AES/GCM/NoPadding");
        cipher.init(Cipher.ENCRYPT_MODE, getSecureCredentialsKey());
        byte[] ciphertext = cipher.doFinal(object.toString().getBytes(StandardCharsets.UTF_8));
        SharedPreferences prefs = getSharedPreferences(SECURE_PREFS_NAME, Context.MODE_PRIVATE);
        boolean saved = prefs.edit()
                .putString(SECURE_IV, Base64.encodeToString(cipher.getIV(), Base64.NO_WRAP))
                .putString(SECURE_CIPHERTEXT, Base64.encodeToString(ciphertext, Base64.NO_WRAP))
                .commit();
        if (!saved) throw new IllegalStateException("Secure credentials were not persisted");
        return true;
    }

    private boolean clearSecureCredentials() {
        return getSharedPreferences(SECURE_PREFS_NAME, Context.MODE_PRIVATE)
                .edit()
                .clear()
                .commit();
    }

    static String decryptSecurePayload(String ivText, String ciphertextText) throws Exception {
        byte[] iv = Base64.decode(ivText, Base64.DEFAULT);
        byte[] ciphertext = Base64.decode(ciphertextText, Base64.DEFAULT);
        Cipher cipher = Cipher.getInstance("AES/GCM/NoPadding");
        cipher.init(Cipher.DECRYPT_MODE, getSecureCredentialsKey(), new GCMParameterSpec(128, iv));
        return new String(cipher.doFinal(ciphertext), StandardCharsets.UTF_8);
    }

    static SecretKey getSecureCredentialsKey() throws GeneralSecurityException {
        try {
            KeyStore keyStore = KeyStore.getInstance("AndroidKeyStore");
            keyStore.load(null);
            if (keyStore.containsAlias(SECURE_KEY_ALIAS)) {
                KeyStore.Entry entry = keyStore.getEntry(SECURE_KEY_ALIAS, null);
                if (entry instanceof KeyStore.SecretKeyEntry) {
                    return ((KeyStore.SecretKeyEntry) entry).getSecretKey();
                }
            }
            KeyGenerator generator = KeyGenerator.getInstance(
                    KeyProperties.KEY_ALGORITHM_AES, "AndroidKeyStore");
            generator.init(new KeyGenParameterSpec.Builder(
                    SECURE_KEY_ALIAS,
                    KeyProperties.PURPOSE_ENCRYPT | KeyProperties.PURPOSE_DECRYPT)
                    .setBlockModes(KeyProperties.BLOCK_MODE_GCM)
                    .setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE)
                    .build());
            return generator.generateKey();
        } catch (Exception e) {
            throw new GeneralSecurityException("Android Keystore is unavailable", e);
        }
    }

    static final class LocalStoreDb extends SQLiteOpenHelper {
        private static final String DB_NAME = "valora_assets_local.db";
        private static final int DB_VERSION = 1;
        private static final String TABLE = "kv_store";
        private static final String KEY = "app_payload_json";
        private static final String KEY_LAST_VALIDATED = "last_validated_payload_json";
        private static final String KEY_CLOUD_EXPORT = "cloud_export_json";
        private static final String KEY_REMINDER_RESET = "pending_reminder_reset";
        private final Context appContext;

        static final class CloudSnapshot {
            final String json;
            final String cloudJson;
            final String validatedJson;

            CloudSnapshot(String json, String cloudJson, String validatedJson) {
                this.json = json;
                this.cloudJson = cloudJson;
                this.validatedJson = validatedJson;
            }
        }

        static final class ReminderState {
            final String json;
            final String resetJournal;

            ReminderState(String json, String resetJournal) {
                this.json = json;
                this.resetJournal = resetJournal;
            }
        }

        LocalStoreDb(Context context) {
            super(context.getApplicationContext(), DB_NAME, null, DB_VERSION);
            appContext = context.getApplicationContext();
        }

        @Override
        public void onCreate(SQLiteDatabase db) {
            db.execSQL("CREATE TABLE IF NOT EXISTS " + TABLE + " (k TEXT PRIMARY KEY NOT NULL, v TEXT NOT NULL, updated_at INTEGER NOT NULL)");
        }

        @Override
        public void onUpgrade(SQLiteDatabase db, int oldVersion, int newVersion) {
            onCreate(db);
        }

        synchronized boolean isEmpty() {
            return loadJson().trim().length() == 0;
        }

        synchronized Map<String, Object> loadResult() {
            String json = loadJson();
            String lastValidated = loadValue(KEY_LAST_VALIDATED);
            Map<String, Object> result = new HashMap<>();
            result.put("status", json.trim().length() == 0 ? "empty" : "success");
            result.put("json", json);
            if (lastValidated.trim().length() > 0) {
                result.put("lastValidatedJson", lastValidated);
            }
            return result;
        }

        synchronized String loadJson() {
            return loadValue(KEY);
        }

        synchronized ReminderState loadReminderState() {
            SQLiteDatabase db = getReadableDatabase();
            String json = "";
            String resetJournal = "";
            try (Cursor cursor = db.query(TABLE, new String[]{"k", "v"},
                    "k IN (?,?)", new String[]{KEY, KEY_REMINDER_RESET},
                    null, null, null)) {
                while (cursor.moveToNext()) {
                    String value = cursor.getString(1);
                    if (KEY.equals(cursor.getString(0))) json = value == null ? "" : value;
                    else resetJournal = value == null ? "" : value;
                }
                return new ReminderState(json, resetJournal);
            } catch (Exception error) {
                throw new RuntimeException("Failed to read reminder reset state", error);
            }
        }

        synchronized CloudSnapshot loadCloudSnapshot() {
            SQLiteDatabase db = getReadableDatabase();
            String json = "";
            String cloudJson = "";
            String validatedJson = "";
            try (Cursor cursor = db.query(TABLE, new String[]{"k", "v"},
                    "k IN (?,?,?)", new String[]{KEY, KEY_CLOUD_EXPORT, KEY_LAST_VALIDATED},
                    null, null, null)) {
                while (cursor.moveToNext()) {
                    String key = cursor.getString(0);
                    String value = cursor.getString(1);
                    value = value == null ? "" : value;
                    if (KEY.equals(key)) json = value;
                    else if (KEY_CLOUD_EXPORT.equals(key)) cloudJson = value;
                    else if (KEY_LAST_VALIDATED.equals(key)) validatedJson = value;
                }
                return new CloudSnapshot(json, cloudJson, validatedJson);
            } catch (Exception e) {
                throw new RuntimeException("Failed to read local cloud backup", e);
            }
        }

        private String loadValue(String key) {
            SQLiteDatabase db = getReadableDatabase();
            Cursor cursor = null;
            try {
                cursor = db.query(TABLE, new String[]{"v"}, "k=?", new String[]{key}, null, null, null, "1");
                if (cursor.moveToFirst()) {
                    String value = cursor.getString(0);
                    return value == null ? "" : value;
                }
                return "";
            } catch (Exception e) {
                throw new RuntimeException("Failed to read local Valora JSON", e);
            } finally {
                if (cursor != null) cursor.close();
            }
        }

        synchronized boolean saveJson(String json) {
            return saveJson(json, null);
        }

        synchronized boolean saveJson(String json, String cloudJson) {
            return saveJson(json, cloudJson, null);
        }

        synchronized boolean saveJson(String json, String cloudJson, String provisionalResetId) {
            SQLiteDatabase db = null;
            boolean transactionStarted = false;
            try {
                db = getWritableDatabase();
                db.beginTransaction();
                transactionStarted = true;
                String nextResetJournal = null;
                if (provisionalResetId != null) {
                    String existing = loadValue(KEY_REMINDER_RESET);
                    String previousMarkerId = null;
                    if (existing.startsWith("provisional:")) {
                        try {
                            previousMarkerId = ReminderScheduler.resetIdFromPayload(loadValue(KEY));
                        } catch (JSONException ignored) {
                            // An invalid old payload cannot confirm a provisional reset.
                        }
                    }
                    nextResetJournal = ReminderScheduler.journalForNewReset(
                            existing, previousMarkerId, provisionalResetId);
                }
                putValue(db, KEY, json);
                if (nextResetJournal != null) putValue(db, KEY_REMINDER_RESET, nextResetJournal);
                if (cloudJson == null) db.delete(TABLE, "k=?", new String[]{KEY_CLOUD_EXPORT});
                else putValue(db, KEY_CLOUD_EXPORT, cloudJson);
                db.setTransactionSuccessful();
                return true;
            } catch (Exception e) {
                throw new RuntimeException("Failed to write local Valora JSON", e);
            } finally {
                if (transactionStarted && db != null) db.endTransaction();
            }
        }

        synchronized boolean commitReminderReset(String resetId) {
            SQLiteDatabase db = getWritableDatabase();
            db.beginTransaction();
            try {
                String current = loadValue(KEY_REMINDER_RESET);
                if (current.startsWith("committed:")
                        && ReminderScheduler.recoverableResetId(current, null) != null) {
                    // An earlier committed cleanup also covers this reset.
                    db.setTransactionSuccessful();
                    return true;
                }
                if (!current.isEmpty() && !current.equals("provisional:" + resetId)
                        && !current.equals("committed:" + resetId)) return false;
                putValue(db, KEY_REMINDER_RESET, "committed:" + resetId);
                db.setTransactionSuccessful();
                return true;
            } finally {
                db.endTransaction();
            }
        }

        synchronized boolean removeReminderReset(String expected) {
            SQLiteDatabase db = getWritableDatabase();
            db.beginTransaction();
            try {
                if (expected.equals(loadValue(KEY_REMINDER_RESET))) {
                    db.delete(TABLE, "k=?", new String[]{KEY_REMINDER_RESET});
                }
                db.setTransactionSuccessful();
                return true;
            } finally {
                db.endTransaction();
            }
        }

        synchronized boolean saveJsonIfCurrent(String expected, String replacement) {
            if (expected == null || replacement == null) return false;
            SQLiteDatabase db = null;
            boolean transactionStarted = false;
            try {
                db = getWritableDatabase();
                db.beginTransaction();
                transactionStarted = true;
                String current = loadValue(KEY);
                if (!java.util.Objects.equals(current, expected)) return false;
                putValue(db, KEY, replacement);
                db.delete(TABLE, "k=?", new String[]{KEY_CLOUD_EXPORT});
                db.setTransactionSuccessful();
                return true;
            } catch (Exception e) {
                throw new RuntimeException("Failed to conditionally write local Valora JSON", e);
            } finally {
                if (transactionStarted && db != null) db.endTransaction();
            }
        }

        synchronized boolean restoreValidatedSnapshot(String expected, String expectedValidated) {
            if (expected == null || expectedValidated == null || expectedValidated.trim().isEmpty()) {
                return false;
            }
            SQLiteDatabase db = null;
            boolean transactionStarted = false;
            try {
                db = getWritableDatabase();
                db.beginTransaction();
                transactionStarted = true;
                String current = loadValue(KEY);
                String validated = loadValue(KEY_LAST_VALIDATED);
                if (!java.util.Objects.equals(current, expected)
                        || !java.util.Objects.equals(validated, expectedValidated)) return false;

                // The damaged payload can contain legacy plaintext credentials.
                // Keep it in app-private, non-backed-up storage before replacing it.
                if (!current.isEmpty()) {
                    File directory = new File(appContext.getNoBackupFilesDir(), "storage_recovery");
                    if (!directory.isDirectory() && !directory.mkdirs()) {
                        throw new IOException("Could not create recovery directory");
                    }
                    File preserved = new File(directory, "payload-" + UUID.randomUUID() + ".json");
                    try (FileOutputStream stream = new FileOutputStream(preserved)) {
                        stream.write(current.getBytes(StandardCharsets.UTF_8));
                        stream.getFD().sync();
                    }
                }
                putValue(db, KEY, validated);
                db.delete(TABLE, "k=?", new String[]{KEY_CLOUD_EXPORT});
                db.setTransactionSuccessful();
                return true;
            } catch (Exception e) {
                throw new RuntimeException("Failed to recover local Valora data", e);
            } finally {
                if (transactionStarted && db != null) db.endTransaction();
            }
        }

        synchronized boolean markValidated(String json) {
            if (json == null) return false;
            SQLiteDatabase db = null;
            boolean transactionStarted = false;
            try {
                db = getWritableDatabase();
                db.beginTransaction();
                transactionStarted = true;
                if (!java.util.Objects.equals(loadValue(KEY), json)) return false;
                putValue(db, KEY_LAST_VALIDATED, json);
                db.setTransactionSuccessful();
                return true;
            } catch (Exception e) {
                throw new RuntimeException("Failed to validate local Valora JSON", e);
            } finally {
                if (transactionStarted && db != null) db.endTransaction();
            }
        }

        private void putValue(SQLiteDatabase db, String key, String json) {
            ContentValues values = new ContentValues();
            values.put("k", key);
            values.put("v", json == null ? "" : json);
            values.put("updated_at", System.currentTimeMillis());
            if (db.insertWithOnConflict(TABLE, null, values, SQLiteDatabase.CONFLICT_REPLACE) == -1) {
                throw new IllegalStateException("Could not write local Valora data");
            }
        }

        synchronized boolean clearJson() {
            SQLiteDatabase db = getWritableDatabase();
            try {
                db.delete(TABLE, "k IN (?,?,?)", new String[]{KEY, KEY_LAST_VALIDATED, KEY_CLOUD_EXPORT});
                return true;
            } catch (Exception e) {
                throw new RuntimeException("Failed to clear local Valora JSON", e);
            }
        }
    }


    private Intent buildPickImageIntent() {
        // Prefer Android's system Photo Picker on Android 13+ so the cover/sticker workflow
        // opens the native gallery-style picker instead of a generic document browser.
        // The selected image is copied into app-private storage immediately, so persistable
        // URI permission is only needed for the legacy fallback path.
        if (Build.VERSION.SDK_INT >= 33) {
            Intent intent = new Intent("android.provider.action.PICK_IMAGES");
            intent.setType("image/*");
            intent.addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION);
            return intent;
        }
        return buildLegacyImageDocumentIntent();
    }

    private Intent buildLegacyImageDocumentIntent() {
        Intent intent = new Intent(Intent.ACTION_OPEN_DOCUMENT);
        intent.addCategory(Intent.CATEGORY_OPENABLE);
        intent.setType("image/*");
        intent.putExtra(Intent.EXTRA_MIME_TYPES, new String[]{"image/jpeg", "image/png", "image/webp", "image/heic", "image/heif"});
        intent.addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION);
        intent.addFlags(Intent.FLAG_GRANT_PERSISTABLE_URI_PERMISSION);
        return intent;
    }

    private boolean isImagePickRequest(int requestCode) {
        return requestCode == REQ_PICK_IMAGE
                || requestCode == REQ_SCAN_BARCODE
                || requestCode == REQ_OCR_IMAGE
                || requestCode == REQ_CUTOUT_IMAGE
                || requestCode == REQ_CUTOUT_IMAGE_DETAILED;
    }

    private void tryTakePersistableReadPermission(Intent data, Uri uri) {
        if (data == null || uri == null) return;
        try {
            final int flags = data.getFlags() & Intent.FLAG_GRANT_READ_URI_PERMISSION;
            if (flags != 0) getContentResolver().takePersistableUriPermission(uri, Intent.FLAG_GRANT_READ_URI_PERMISSION);
        } catch (Exception ignored) {}
    }

    private void startCameraResult(MethodChannel.Result result) {
        if (pendingResult != null || pendingRequestCode != 0) {
            result.error("busy", "Another native action is running", null);
            return;
        }
        try {
            pendingResult = result;
            pendingRequestCode = REQ_CAPTURE_PHOTO;
            pendingOperation = "capturePhoto";
            pendingLegacyImageFallback = false;
            pendingLaunchIntent = buildCameraIntent();
            persistMediaOperation();
            launchPendingActivity();
        } catch (Exception e) {
            completePendingFailure("native_intent_error", e.getMessage());
        }
    }

    private void startSingleResult(MethodChannel.Result result, int requestCode, Intent intent) {
        if (pendingResult != null || pendingRequestCode != 0) {
            result.error("busy", "Another native action is running", null);
            return;
        }
        try {
            pendingResult = result;
            pendingRequestCode = requestCode;
            pendingOperation = operationName(requestCode);
            pendingLegacyImageFallback = false;
            pendingLaunchIntent = intent;
            persistMediaOperation();
            launchPendingActivity();
        } catch (Exception e) {
            completePendingFailure("native_intent_error", e.getMessage());
        }
    }

    private void launchPendingActivity() {
        if (nativeActivityLauncher == null || pendingRequestCode == 0) {
            completePendingFailure("native_intent_error", "Native activity result launcher is unavailable");
            return;
        }
        if (pendingRequestCode == REQ_CAPTURE_PHOTO) {
            if (Build.VERSION.SDK_INT >= 23
                    && checkSelfPermission(Manifest.permission.CAMERA) != PackageManager.PERMISSION_GRANTED) {
                requestPermissions(new String[]{Manifest.permission.CAMERA}, REQ_CAMERA_PERMISSION);
                return;
            }
            try {
                if (pendingLaunchIntent == null) pendingLaunchIntent = buildCameraIntent();
            } catch (Exception e) {
                completePendingFailure("native_intent_error", e.getMessage());
                return;
            }
        }
        try {
            nativeActivityLauncher.launch(pendingLaunchIntent);
        } catch (Exception e) {
            if (isImagePickRequest(pendingRequestCode) && !pendingLegacyImageFallback) {
                try {
                    pendingLegacyImageFallback = true;
                    pendingLaunchIntent = buildLegacyImageDocumentIntent();
                    nativeActivityLauncher.launch(pendingLaunchIntent);
                    return;
                } catch (Exception ignored) {}
            }
            completePendingFailure("native_intent_error", e.getMessage());
        }
    }

    private Intent buildCameraIntent() throws Exception {
        File captureDir = new File(getFilesDir(), MEDIA_CAPTURE_DIR);
        if (!captureDir.exists() && !captureDir.mkdirs()) {
            throw new IOException("Could not create camera capture directory");
        }
        if (pendingCapturePath == null || pendingCapturePath.trim().isEmpty()) {
            File capture = File.createTempFile("camera_", ".jpg", captureDir);
            pendingCapturePath = capture.getAbsolutePath();
            pendingCaptureUri = FileProvider.getUriForFile(
                    this, getPackageName() + ".fileprovider", capture).toString();
        }
        File capture = new File(pendingCapturePath);
        if (!capture.exists() && !capture.createNewFile()) {
            throw new IOException("Could not create camera output file");
        }
        if (pendingCaptureUri == null || pendingCaptureUri.trim().isEmpty()) {
            pendingCaptureUri = FileProvider.getUriForFile(
                    this, getPackageName() + ".fileprovider", capture).toString();
        }
        Intent camera = new Intent(MediaStore.ACTION_IMAGE_CAPTURE);
        if (camera.resolveActivity(getPackageManager()) == null) {
            throw new IOException("No camera application is available");
        }
        Uri output = Uri.parse(pendingCaptureUri);
        camera.putExtra(MediaStore.EXTRA_OUTPUT, output);
        camera.addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION | Intent.FLAG_GRANT_WRITE_URI_PERMISSION);
        camera.setClipData(ClipData.newRawUri("output", output));
        return camera;
    }

    private String operationName(int requestCode) {
        switch (requestCode) {
            case REQ_PICK_IMAGE: return "pickImage";
            case REQ_CAPTURE_PHOTO: return "capturePhoto";
            case REQ_SCAN_BARCODE: return "scanBarcodeFromImage";
            case REQ_OCR_IMAGE: return "recognizeReceiptFromImage";
            case REQ_CUTOUT_IMAGE: return "cutoutImageFromPicker";
            case REQ_CUTOUT_IMAGE_DETAILED: return "cutoutImageFromPickerDetailed";
            case REQ_OPEN_TEXT: return "importTextFile";
            case REQ_CREATE_TEXT: return "exportTextFile";
            case REQ_OPEN_ARCHIVE: return "importDataArchive";
            default: return "nativeActivityResult";
        }
    }

    private void handleActivityResult(ActivityResult activityResult) {
        final int requestCode = pendingRequestCode;
        final MethodChannel.Result result = pendingResult;
        if (requestCode == 0) return;
        pendingResult = null;
        pendingLaunchIntent = null;
        if (result == null) {
            emitRecoveredOperation(requestCode, activityResult.getResultCode() == Activity.RESULT_OK
                    ? "completed_without_caller" : "cancelled");
            clearPendingOperation();
            return;
        }
        try {
            if (activityResult.getResultCode() != Activity.RESULT_OK) {
                result.success(null);
                clearPendingOperation();
                return;
            }
            handleNativeActivityResult(requestCode, activityResult.getData(), result);
        } catch (Exception e) {
            clearPendingOperation();
            result.error("native_result_error", e.getMessage(), null);
        } finally {
            pendingSaveText = null;
            pendingSaveMimeType = null;
        }
    }

    private void handleNativeActivityResult(int requestCode, Intent data, MethodChannel.Result result) throws Exception {
        if (requestCode == REQ_PICK_IMAGE) {
            Uri uri = selectedImageUri(data);
            if (uri != null) tryTakePersistableReadPermission(data, uri);
            clearPendingOperation();
            if (uri == null) {
                result.error("invalid_format", "Image picker returned no URI", null);
            } else {
                submitBackground("image_persist", backgroundExecutor,
                        () -> persistImageFromUri(uri), result,
                        "persist_image_error", null);
            }
        } else if (requestCode == REQ_CAPTURE_PHOTO) {
            final String capturePath = pendingCapturePath;
            final String captureUri = pendingCaptureUri;
            clearPendingOperation(false);
            submitBackground("camera_persist", backgroundExecutor,
                    () -> saveCameraCapture(capturePath, captureUri), result,
                    "persist_image_error", null);
        } else if (requestCode == REQ_SCAN_BARCODE
                || requestCode == REQ_OCR_IMAGE
                || requestCode == REQ_CUTOUT_IMAGE
                || requestCode == REQ_CUTOUT_IMAGE_DETAILED) {
            Uri uri = selectedImageUri(data);
            if (uri == null) {
                clearPendingOperation();
                result.error("invalid_format", "Image operation returned no URI", null);
                return;
            }
            clearPendingOperation();
            persistAndProcessImage(uri, requestCode, result);
        } else if (requestCode == REQ_OPEN_TEXT) {
            Uri uri = data == null ? null : data.getData();
            clearPendingOperation();
            if (uri == null) {
                result.success(null);
            } else {
                submitBackground("text_import", backgroundExecutor,
                        () -> readTextFromUri(uri), result,
                        "text_import_failed", null);
            }
        } else if (requestCode == REQ_OPEN_ARCHIVE) {
            Uri uri = data == null ? null : data.getData();
            if (uri == null) {
                clearPendingOperation();
                result.success(null);
            } else {
                try {
                    final int flags = data.getFlags() & (Intent.FLAG_GRANT_READ_URI_PERMISSION | Intent.FLAG_GRANT_WRITE_URI_PERMISSION);
                    getContentResolver().takePersistableUriPermission(uri, flags);
                } catch (Exception ignored) {}
                clearPendingOperation();
                restoreDataArchiveFromUri(uri, result);
            }
        } else if (requestCode == REQ_CREATE_TEXT) {
            Uri uri = data == null ? null : data.getData();
            final String text = pendingSaveText == null ? "" : pendingSaveText;
            clearPendingOperation();
            if (uri == null) {
                result.success(null);
            } else {
                submitBackground("text_export", backgroundExecutor, () -> {
                    writeTextToUri(uri, text);
                    return uri.toString();
                }, result, "text_export_failed", null);
            }
        } else {
            clearPendingOperation();
            result.success(null);
        }
    }

    private void persistAndProcessImage(final Uri uri,
                                        final int requestCode,
                                        final MethodChannel.Result result) {
        submitBackground("image_persist", backgroundExecutor,
                () -> persistImageFromUri(uri), result,
                "persist_image_error", value -> {
                    if (!(value instanceof String) || ((String) value).trim().isEmpty()) {
                        result.error("persist_image_error", "Image could not be persisted", null);
                        return;
                    }
                    final Uri privateUri = Uri.parse((String) value);
                    if (requestCode == REQ_SCAN_BARCODE) {
                        scanBarcodeFromUri(privateUri, result);
                    } else if (requestCode == REQ_OCR_IMAGE) {
                        recognizeReceiptFromUri(privateUri, result);
                    } else if (requestCode == REQ_CUTOUT_IMAGE) {
                        cutoutImageFromUri(privateUri, result);
                    } else {
                        cutoutImageFromUriDetailed(privateUri, result);
                    }
                });
    }

    @Override
    protected void onActivityResult(int requestCode, int resultCode, Intent data) {
        if (activityResultRegistry.dispatchResult(requestCode, resultCode, data)) return;
        super.onActivityResult(requestCode, resultCode, data);
    }

    private Uri selectedImageUri(Intent data) {
        if (data == null) return null;
        Uri direct = data.getData();
        if (direct != null) return direct;
        ClipData clip = data.getClipData();
        return clip == null || clip.getItemCount() == 0 ? null : clip.getItemAt(0).getUri();
    }


    private String persistImageUri(String uriString) throws Exception {
        if (uriString == null || uriString.trim().isEmpty()) return null;
        if (uriString.startsWith("file://")) return uriString;
        return persistImageFromUri(Uri.parse(uriString));
    }

    private String persistImageFromUri(Uri uri) throws Exception {
        if (uri == null) return null;
        InputStream in = getContentResolver().openInputStream(uri);
        if (in == null) throw new IOException("Image input could not be opened");
        File dir = new File(getFilesDir(), "valora_media");
        if (!dir.exists() && !dir.mkdirs()) throw new IOException("Could not create media directory");
        String ext = imageExtensionFromMime(getContentResolver().getType(uri));
        File temp = new File(dir, ".pending_" + UUID.randomUUID() + ext);
        File file = new File(dir, "asset_" + UUID.randomUUID() + ext);
        long total = 0;
        try (InputStream source = in; FileOutputStream out = new FileOutputStream(temp)) {
            byte[] buf = new byte[8192];
            int n;
            while ((n = source.read(buf)) >= 0) {
                throwIfInterrupted();
                if (n == 0) continue;
                total += n;
                if (total > MAX_MEDIA_BYTES) throw new IOException("Image exceeds the allowed size");
                out.write(buf, 0, n);
            }
            out.flush();
        } catch (Exception e) {
            temp.delete();
            throw e;
        }
        if (total <= 0 || !temp.renameTo(file)) {
            temp.delete();
            throw new IOException("Image could not be persisted");
        }
        return fileUri(file);
    }

    private String saveCameraCapture() throws Exception {
        return saveCameraCapture(pendingCapturePath, pendingCaptureUri);
    }

    private String saveCameraCapture(String capturePath, String captureUri) throws Exception {
        if (captureUri == null || captureUri.trim().isEmpty()) {
            throw new IOException("Camera output URI is missing");
        }
        File capture = capturePath == null ? null : new File(capturePath);
        if (capture == null || !capture.exists() || capture.length() <= 0) {
            throw new IOException("Camera returned no full-resolution output");
        }
        try {
            return persistImageFromUri(Uri.parse(captureUri));
        } finally {
            if (capture.exists()) capture.delete();
        }
    }

    private void restoreMediaOperation(Bundle savedInstanceState) {
        if (savedInstanceState != null && savedInstanceState.getInt(STATE_PENDING_REQUEST, 0) != 0) {
            pendingRequestCode = savedInstanceState.getInt(STATE_PENDING_REQUEST, 0);
            pendingOperation = savedInstanceState.getString(STATE_PENDING_OPERATION);
            pendingCapturePath = savedInstanceState.getString(STATE_CAPTURE_PATH);
            pendingCaptureUri = savedInstanceState.getString(STATE_CAPTURE_URI);
            restoredMediaOperation = true;
            return;
        }
        SharedPreferences prefs = getSharedPreferences(MEDIA_PREFS_NAME, Context.MODE_PRIVATE);
        pendingRequestCode = prefs.getInt(MEDIA_PREF_PENDING_REQUEST, 0);
        pendingOperation = prefs.getString(MEDIA_PREF_OPERATION, null);
        pendingCapturePath = prefs.getString(MEDIA_PREF_CAPTURE_PATH, null);
        pendingCaptureUri = prefs.getString(MEDIA_PREF_CAPTURE_URI, null);
        restoredMediaOperation = pendingRequestCode != 0;
    }

    private void persistMediaOperation() {
        getSharedPreferences(MEDIA_PREFS_NAME, Context.MODE_PRIVATE)
                .edit()
                .putInt(MEDIA_PREF_PENDING_REQUEST, pendingRequestCode)
                .putString(MEDIA_PREF_OPERATION, pendingOperation)
                .putString(MEDIA_PREF_CAPTURE_PATH, pendingCapturePath)
                .putString(MEDIA_PREF_CAPTURE_URI, pendingCaptureUri)
                .apply();
    }

    private void clearPendingOperation() {
        clearPendingOperation(true);
    }

    private void clearPendingOperation(boolean deleteCapture) {
        if (deleteCapture && pendingCapturePath != null && pendingCapturePath.trim().length() > 0) {
            File capture = new File(pendingCapturePath);
            if (capture.exists()) capture.delete();
        }
        pendingRequestCode = 0;
        pendingOperation = null;
        pendingCapturePath = null;
        pendingCaptureUri = null;
        pendingLaunchIntent = null;
        pendingLegacyImageFallback = false;
        restoredMediaOperation = false;
        getSharedPreferences(MEDIA_PREFS_NAME, Context.MODE_PRIVATE).edit().clear().apply();
    }

    private void completePendingFailure(String code, String detail) {
        MethodChannel.Result result = pendingResult;
        pendingResult = null;
        clearPendingOperation();
        if (result != null) result.error(code, detail == null ? "Native operation failed" : detail, null);
    }

    private void emitRecoveredOperation(int requestCode, String status) {
        if (nativeChannel == null) return;
        Map<String, Object> payload = new HashMap<>();
        payload.put("operation", operationName(requestCode));
        payload.put("status", status);
        nativeChannel.invokeMethod("nativeOperationRecovered", payload);
    }

    private void cleanupStaleCaptureFiles() {
        File captureDir = new File(getFilesDir(), MEDIA_CAPTURE_DIR);
        File[] files = captureDir.listFiles();
        if (files == null) return;
        long cutoff = System.currentTimeMillis() - 24L * 60L * 60L * 1000L;
        for (File file : files) {
            if (file == null || file.getAbsolutePath().equals(pendingCapturePath)) continue;
            if (file.lastModified() < cutoff) file.delete();
        }
    }

    private String imageExtensionFromMime(String mime) {
        if (mime == null) return ".jpg";
        if (mime.contains("png")) return ".png";
        if (mime.contains("webp")) return ".webp";
        if (mime.contains("gif")) return ".gif";
        return ".jpg";
    }


    private SharedPreferences stickerPreferences() {
        return getSharedPreferences(STICKER_PREFS_NAME, Context.MODE_PRIVATE);
    }

    private void setStickerEngineConfig(Object arguments) {
        Map<?, ?> args = arguments instanceof Map ? (Map<?, ?>) arguments : Collections.emptyMap();
        stickerPreferences().edit()
                .putString("mode", arg(args.get("mode"), "balanced"))
                .putBoolean("keepCandidates", Boolean.TRUE.equals(args.get("keepCandidates")))
                .apply();
    }

    private StickerCutoutEngine.Config stickerConfig() {
        return StickerCutoutEngine.Config.forMode(stickerPreferences().getString("mode", "balanced"));
    }

    private String buildStickerEngineConfigJson() {
        StickerCutoutEngine.Config config = stickerConfig();
        return "{\"mode\":\"" + escape(config.mode) + "\",\"keepCandidates\":"
                + stickerPreferences().getBoolean("keepCandidates", false)
                + ",\"decodeMaxSide\":" + config.maxSide
                + ",\"maxCandidates\":" + config.maxCandidates + "}";
    }

    private String getSubjectSegmentationStatusJson() {
        SharedPreferences prefs = getSharedPreferences(SEGMENTATION_PREFS_NAME, Context.MODE_PRIVATE);
        boolean localOnly = StickerSegmentationService.requiresLocalCutout();
        String status = localOnly ? SEGMENTATION_STATUS_UNAVAILABLE
                : prefs.getString(SEGMENTATION_STATUS, SEGMENTATION_STATUS_UNAVAILABLE);
        String detail = localOnly ? "x86_emulator_gpu" : prefs.getString(SEGMENTATION_DETAIL, "not_checked");
        return "{\"status\":\"" + escape(status) + "\",\"detail\":\"" + escape(detail)
                + "\",\"updatedAt\":" + prefs.getLong("updated_at", 0L) + "}";
    }

    private void setSubjectSegmentationStatus(String status, String detail) {
        getSharedPreferences(SEGMENTATION_PREFS_NAME, Context.MODE_PRIVATE).edit()
                .putString(SEGMENTATION_STATUS, status)
                .putString(SEGMENTATION_DETAIL, detail)
                .putLong("updated_at", System.currentTimeMillis()).apply();
    }

    private void cutoutImageFromUri(Uri uri, MethodChannel.Result result) {
        startStickerCutout(uri, "sticker_" + UUID.randomUUID(), false, true, result);
    }

    private void cutoutImageFromUriDetailed(Uri uri, MethodChannel.Result result) {
        startStickerCutout(uri, "sticker_" + UUID.randomUUID(), true, true, result);
    }

    private void startStickerCutout(Uri uri, String operationId, boolean detailed,
                                    boolean legacyPicker, MethodChannel.Result result) {
        submitBackground("sticker_cutout", backgroundExecutor, () -> {
            if (!stickerCutoutRunning.compareAndSet(false, true)) throw new IOException("Cutout already running");
            try {
                return processStickerCutout(uri, operationId, detailed, legacyPicker);
            } finally {
                stickerCutoutRunning.set(false);
            }
        }, result, "cutout_error", null, operationId);
    }

    private static boolean validStickerOperationId(String id) {
        return id.matches("sticker_[A-Za-z0-9_-]{1,96}");
    }

    private File stickerWorkDirectory(String id) throws IOException {
        if (!validStickerOperationId(id)) throw new IOException("Invalid cutout operation");
        return canonicalChild(new File(getCacheDir(), "valora_cutout"), id);
    }

    private String processStickerCutout(Uri uri, String operationId, boolean detailed,
                                        boolean legacyPicker) throws Exception {
        File operationDirectory = stickerWorkDirectory(operationId);
        if (!operationDirectory.mkdirs()) throw new IOException("Unable to create a cutout workspace");
        boolean preservePreview = false;
        File imported = null;
        try {
            if (legacyPicker) {
                uri = Uri.parse(persistImageFromUri(uri));
                imported = new File(uri.getPath());
            }
            File media = new File(getFilesDir(), "valora_media").getCanonicalFile();
            if (!"file".equals(uri.getScheme()) || uri.getPath() == null) {
                throw new IOException("Cutout requires a local image");
            }
            File source = new File(uri.getPath()).getCanonicalFile();
            if (!source.isFile() || !source.getPath().startsWith(media.getPath() + File.separator)) {
                throw new IOException("Image is outside the media library");
            }
            uri = Uri.fromFile(source);
            StickerCutoutEngine.Config config = stickerConfig();
            JSONObject payload = null;
            String modelStatus = SEGMENTATION_STATUS_UNAVAILABLE;
            String detail = "x86_emulator_gpu";
            if (!StickerSegmentationService.requiresLocalCutout()) {
                setSubjectSegmentationStatus(SEGMENTATION_STATUS_DOWNLOADING, "initializing");
                File output = canonicalChild(operationDirectory, "model");
                if (!output.mkdir()) throw new IOException("Unable to stage cutout candidates");
                StickerSegmentationService.Reply reply =
                        StickerSegmentationService.request(getApplicationContext(), uri, output, config.mode);
                detail = reply.reason;
                modelStatus = reply.payload != null ? SEGMENTATION_STATUS_READY
                        : ("model_downloading".equals(detail) ? SEGMENTATION_STATUS_DOWNLOADING
                        : SEGMENTATION_STATUS_UNAVAILABLE);
                payload = reply.payload;
            }
            setSubjectSegmentationStatus(modelStatus, detail);
            throwIfInterrupted();
            if (payload == null || payload.optJSONArray("candidates").length() == 0) {
                reportProgress(0, -1, "local_outline");
                File output = canonicalChild(operationDirectory, "local");
                if (!output.mkdir()) throw new IOException("Unable to stage a local cutout");
                try {
                    payload = new StickerCutoutEngine(this, output).runLocal(uri, config);
                } catch (OutOfMemoryError error) {
                    throw new IOException("Image could not be processed in available memory", error);
                }
            }
            throwIfInterrupted();
            payload.put("modelStatus", modelStatus);
            if (legacyPicker || stickerPreferences().getBoolean("keepCandidates", false)) {
                retainStickerCandidates(payload, media, operationDirectory);
            } else {
                preservePreview = payload.optJSONArray("candidates").length() != 0;
            }
            return detailed ? payload.toString() : payload.optString("selectedUri", "");
        } finally {
            if (imported != null) imported.delete();
            if (!preservePreview) deleteRecursively(operationDirectory);
        }
    }

    private void retainStickerCandidates(JSONObject payload, File media, File workspace) throws Exception {
        JSONArray candidates = payload.getJSONArray("candidates");
        List<File> committed = new ArrayList<>();
        try {
            for (int index = 0; index < candidates.length(); index++) {
                throwIfInterrupted();
                JSONObject candidate = candidates.getJSONObject(index);
                File file = new File(Uri.parse(candidate.getString("uri")).getPath()).getCanonicalFile();
                if (!file.getPath().startsWith(workspace.getPath() + File.separator) || !file.isFile()) {
                    throw new IOException("Invalid cutout candidate");
                }
                File target = new File(media, "cutout_" + UUID.randomUUID() + ".png");
                if (!file.renameTo(target)) throw new IOException("Unable to retain cutout candidate");
                committed.add(target);
                candidate.put("uri", fileUri(target));
            }
            if (!committed.isEmpty()) payload.put("selectedUri", fileUri(committed.get(0)));
        } catch (Exception error) {
            for (File target : committed) target.delete();
            throw error;
        }
    }

    private void scanBarcodeFromUri(Uri uri, MethodChannel.Result result) {
        submitBackground("barcode_scan", backgroundExecutor,
                () -> scanBarcodeBlocking(uri), result,
                "barcode_scan_error", null);
    }

    private String scanBarcodeBlocking(Uri uri) throws Exception {
        BarcodeScanner scanner = null;
        try {
            InputImage image = InputImage.fromFilePath(this, uri);
            scanner = BarcodeScanning.getClient();
            List<Barcode> barcodes = Tasks.await(scanner.process(image), 4, TimeUnit.MINUTES);
            if (barcodes == null || barcodes.isEmpty()) {
                return "{\"found\":false,\"rawValue\":\"\",\"displayValue\":\"\",\"format\":\"\"}";
            }
            Barcode b = barcodes.get(0);
            String raw = b.getRawValue() == null ? "" : b.getRawValue();
            String display = b.getDisplayValue() == null ? raw : b.getDisplayValue();
            return "{"
                    + "\"found\":true,"
                    + "\"rawValue\":\"" + escape(raw) + "\","
                    + "\"displayValue\":\"" + escape(display) + "\","
                    + "\"format\":\"" + escape(String.valueOf(b.getFormat())) + "\""
                    + "}";
        } finally {
            if (scanner != null) scanner.close();
        }
    }

    private void recognizeReceiptFromUri(Uri uri, MethodChannel.Result result) {
        submitBackground("receipt_ocr", backgroundExecutor,
                () -> recognizeReceiptBlocking(uri), result,
                "ocr_error", null);
    }

    private String recognizeReceiptBlocking(Uri uri) throws Exception {
        TextRecognizer recognizer = null;
        try {
            InputImage image = InputImage.fromFilePath(this, uri);
            recognizer = TextRecognition.getClient(new ChineseTextRecognizerOptions.Builder().build());
            Text text = Tasks.await(recognizer.process(image), 4, TimeUnit.MINUTES);
            String fullText = text == null ? "" : text.getText();
            String price = ReceiptFields.price(fullText);
            String date = ReceiptFields.date(fullText);
            String title = guessReceiptTitle(fullText);
            return "{"
                    + "\"found\":" + (!fullText.trim().isEmpty()) + ","
                    + "\"fullText\":\"" + escape(fullText) + "\","
                    + "\"priceCandidate\":\"" + escape(price) + "\","
                    + "\"dateCandidate\":\"" + escape(date) + "\","
                    + "\"nameCandidate\":\"" + escape(title) + "\""
                    + "}";
        } finally {
            if (recognizer != null) recognizer.close();
        }
    }

    private String guessReceiptTitle(String text) {
        if (text == null) return "";
        String[] lines = text.split("\\n");
        for (String line : lines) {
            String trimmed = line.trim();
            if (trimmed.length() >= 2 && trimmed.length() <= 28 && !trimmed.matches(".*[0-9]{4,}.*")) return trimmed;
        }
        return "";
    }

    private void configureSystemUi() {
        Window window = getWindow();
        if (Build.VERSION.SDK_INT >= 21) {
            window.setStatusBarColor(Color.TRANSPARENT);
            window.setNavigationBarColor(Color.TRANSPARENT);
        }
        if (Build.VERSION.SDK_INT >= 23) {
            int flags = View.SYSTEM_UI_FLAG_LAYOUT_STABLE | View.SYSTEM_UI_FLAG_LAYOUT_HIDE_NAVIGATION | View.SYSTEM_UI_FLAG_LAYOUT_FULLSCREEN | View.SYSTEM_UI_FLAG_LIGHT_STATUS_BAR;
            if (Build.VERSION.SDK_INT >= 26) flags |= View.SYSTEM_UI_FLAG_LIGHT_NAVIGATION_BAR;
            window.getDecorView().setSystemUiVisibility(flags);
        }
    }

    private void triggerHaptic(String style) {
        try {
            Vibrator vibrator = (Vibrator) getSystemService(Context.VIBRATOR_SERVICE);
            if (vibrator == null || !vibrator.hasVibrator()) return;
            long duration = "success".equals(style) ? 36 : "warning".equals(style) ? 52 : "medium".equals(style) ? 28 : 14;
            int amplitude = "success".equals(style) ? 170 : "warning".equals(style) ? 220 : "medium".equals(style) ? 145 : 90;
            if (Build.VERSION.SDK_INT >= 26) {
                vibrator.vibrate(VibrationEffect.createOneShot(duration, amplitude));
            } else {
                vibrator.vibrate(duration);
            }
        } catch (Exception ignored) {}
    }

    private String readTextFromUri(Uri uri) throws Exception {
        InputStream in = getContentResolver().openInputStream(uri);
        if (in == null) return "";
        try (InputStream source = in) {
            ByteArrayOutputStream out = new ByteArrayOutputStream();
            byte[] buf = new byte[8192];
            int n;
            while ((n = source.read(buf)) >= 0) {
                throwIfInterrupted();
                if (n > 0) out.write(buf, 0, n);
            }
            return new String(out.toByteArray(), StandardCharsets.UTF_8);
        }
    }

    private void writeTextToUri(Uri uri, String text) throws Exception {
        throwIfInterrupted();
        OutputStream out = getContentResolver().openOutputStream(uri);
        if (out == null) return;
        try (OutputStream target = out) {
            target.write(text.getBytes(StandardCharsets.UTF_8));
            target.flush();
        }
    }

    private static final class ArchiveSharePayload {
        File file;
        String title;
        String markdown;
    }

    @SuppressWarnings("unchecked")
    private void shareDataArchive(Object arguments, MethodChannel.Result result) {
        Map<String, Object> args = arguments instanceof Map ? (Map<String, Object>) arguments : new HashMap<>();
        final String title = arg(args.get("title"), getString(R.string.archive_share_title));
        final String rawJson = arg(args.get("json"), "{}");
        final String csv = arg(args.get("csv"), "");
        final String markdown = arg(args.get("markdown"), "");
        final String fileName = sanitizeArchiveFileName(arg(args.get("fileName"), "zhipu_complete_backup.zip"));
        final String requestedOperationId = arg(args.get("operationId"), "").trim();
        Object rawPaths = args.get("mediaPaths");
        final List<String> mediaPaths = new ArrayList<>();
        if (rawPaths instanceof List) {
            for (Object item : (List<?>) rawPaths) {
                if (item != null && item.toString().trim().length() > 0) mediaPaths.add(item.toString());
            }
        }
        submitBackground("archive_export", backgroundExecutor, () -> {
            String json = redactCredentialFields(rawJson);
            File zip = ArchiveSharePaths.reserve(getCacheDir(), fileName);
            boolean completed = false;
            try {
                try (ZipOutputStream zos = new ZipOutputStream(new FileOutputStream(zip))) {
                    addTextEntry(zos, "backup/valora_backup.json", json);
                    // 相容中文品牌名「值譜」以及歷史 zhipu 備份命名：新包同時寫入兩份同內容 JSON。
                    addTextEntry(zos, "backup/zhipu_backup.json", json);
                    addTextEntry(zos, "backup/valora_assets.csv", csv);
                    addTextEntry(zos, "backup/zhipu_assets.csv", csv);
                    addTextEntry(zos, "backup/valora_report.md", markdown);
                    addTextEntry(zos, "backup/zhipu_report.md", markdown);
                    addTextEntry(zos, "README.txt", getString(R.string.archive_readme));
                    addSqliteFiles(zos, json);
                    String mediaManifest = addMediaFiles(zos, mediaPaths);
                    addTextEntry(zos, "backup/media_manifest.tsv", mediaManifest);
                }
                throwIfInterrupted();
                completed = true;
            } finally {
                if (!completed) {
                    zip.delete();
                    File operationDir = zip.getParentFile();
                    if (operationDir != null) operationDir.delete();
                }
            }
            ArchiveSharePayload payload = new ArchiveSharePayload();
            payload.file = zip;
            payload.title = title;
            payload.markdown = markdown;
            return payload;
        }, result, "archive_export_error", value -> {
            ArchiveSharePayload payload = (ArchiveSharePayload) value;
            try {
                Uri uri = FileProvider.getUriForFile(
                        this, getPackageName() + ".fileprovider", payload.file);
                Intent send = new Intent(Intent.ACTION_SEND);
                send.setType("application/zip");
                send.putExtra(Intent.EXTRA_SUBJECT, payload.title);
                send.putExtra(Intent.EXTRA_STREAM, uri);
                send.addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION);
                startActivity(Intent.createChooser(send, payload.title));
                result.success(true);
            } catch (Exception error) {
                discardAbandonedResult(payload);
                try {
                    shareText(payload.title,
                            getString(R.string.archive_share_failed, error.getMessage())
                                    + "\n\n" + payload.markdown);
                } catch (Exception ignored) {}
                result.error("archive_export_error", error.getMessage(), null);
            }
        }, requestedOperationId.isEmpty() ? null : requestedOperationId);
    }

    private String redactCredentialFields(String json) {
        try {
            JSONObject root = new JSONObject(json == null || json.trim().isEmpty() ? "{}" : json);
            redactCredentialObject(root);
            return root.toString();
        } catch (Exception e) {
            throw new IllegalArgumentException("Backup JSON could not be sanitized", e);
        }
    }

    private void redactCredentialObject(JSONObject object) throws Exception {
        Iterator<String> keys = object.keys();
        List<String> remove = new ArrayList<>();
        while (keys.hasNext()) {
            String key = keys.next();
            String lower = key == null ? "" : key.toLowerCase(java.util.Locale.US);
            Object value = object.opt(key);
            if ("username".equals(lower)
                    || "password".equals(lower)
                    || "authorization".equals(lower)) {
                remove.add(key);
                continue;
            }
            if (value instanceof JSONObject) {
                redactCredentialObject((JSONObject) value);
            } else if (value instanceof JSONArray) {
                redactCredentialArray((JSONArray) value);
            } else if (value instanceof String && "payload".equalsIgnoreCase(key)) {
                String payload = value.toString().trim();
                if (payload.startsWith("{")) {
                    try {
                        JSONObject nested = new JSONObject(payload);
                        redactCredentialObject(nested);
                        object.put(key, nested.toString());
                    } catch (Exception ignored) {
                        // Non-JSON user text is not a persisted credential object.
                    }
                }
            }
        }
        for (String key : remove) object.remove(key);
    }

    private void redactCredentialArray(JSONArray array) throws Exception {
        for (int i = 0; i < array.length(); i++) {
            Object value = array.opt(i);
            if (value instanceof JSONObject) {
                redactCredentialObject((JSONObject) value);
            } else if (value instanceof JSONArray) {
                redactCredentialArray((JSONArray) value);
            }
        }
    }

    private String sanitizeArchiveFileName(String name) {
        String clean = name == null ? "zhipu_complete_backup.zip" : name.replaceAll("[^a-zA-Z0-9._-]", "_");
        if (clean.trim().length() == 0) clean = "zhipu_complete_backup.zip";
        return clean;
    }

    private void addTextEntry(ZipOutputStream zos, String name, String text) throws Exception {
        throwIfInterrupted();
        ZipEntry entry = new ZipEntry(name);
        zos.putNextEntry(entry);
        byte[] bytes = (text == null ? "" : text).getBytes(StandardCharsets.UTF_8);
        zos.write(bytes);
        zos.closeEntry();
    }

    private void addFileEntry(ZipOutputStream zos, File file, String entryName) throws Exception {
        if (file == null || !file.isFile()) throw new IOException("Archive file is missing");
        zos.putNextEntry(new ZipEntry(entryName));
        try (FileInputStream in = new FileInputStream(file)) {
            byte[] buf = new byte[8192];
            int n;
            while ((n = in.read(buf)) >= 0) {
                throwIfInterrupted();
                if (n > 0) zos.write(buf, 0, n);
            }
        } finally {
            zos.closeEntry();
        }
    }

    private void addSqliteFiles(ZipOutputStream zos, String redactedJson) throws Exception {
        File sanitizedFile = File.createTempFile("valora_redacted_", ".db", getCacheDir());
        SQLiteDatabase sanitizedDb = null;
        try {
            sanitizedDb = SQLiteDatabase.openOrCreateDatabase(sanitizedFile.getAbsolutePath(), null);
            sanitizedDb.execSQL("CREATE TABLE IF NOT EXISTS kv_store (k TEXT PRIMARY KEY NOT NULL, v TEXT NOT NULL, updated_at INTEGER NOT NULL)");
            ContentValues values = new ContentValues();
            values.put("k", "app_payload_json");
            values.put("v", redactedJson == null ? "" : redactedJson);
            values.put("updated_at", System.currentTimeMillis());
            sanitizedDb.insertWithOnConflict("kv_store", null, values, SQLiteDatabase.CONFLICT_REPLACE);
            values.put("k", "last_validated_payload_json");
            sanitizedDb.insertWithOnConflict("kv_store", null, values, SQLiteDatabase.CONFLICT_REPLACE);
            sanitizedDb.close();
            sanitizedDb = null;
            addFileEntry(zos, sanitizedFile, "sqlite/valora_assets_local.db");
        } finally {
            if (sanitizedDb != null) sanitizedDb.close();
            if (sanitizedFile.exists()) sanitizedFile.delete();
        }
    }

    private String addMediaFiles(ZipOutputStream zos, List<String> mediaPaths) throws Exception {
        Set<String> seen = new LinkedHashSet<>();
        StringBuilder manifest = new StringBuilder();
        manifest.append("entry\toriginalPath\toriginalUri\toriginalName\n");
        int index = 1;
        for (String raw : mediaPaths) {
            throwIfInterrupted();
            String originalUri = raw == null ? "" : raw.trim();
            String path = originalUri;
            if (path.startsWith("file://")) path = Uri.parse(path).getPath();
            if (path.length() == 0 || seen.contains(path)) continue;
            seen.add(path);
            File file = new File(path);
            ArchiveSharePaths.requireMediaFile(file);
            String originalName = file.getName();
            String safeName = originalName.replaceAll("[^a-zA-Z0-9._-]", "_");
            if (safeName.length() == 0) safeName = "media_" + index;
            String entryName = "media/" + String.format(java.util.Locale.US, "%03d_", index) + safeName;
            addFileEntry(zos, file, entryName);
            manifest.append(escapeTsv(entryName)).append('\t')
                    .append(escapeTsv(path)).append('\t')
                    .append(escapeTsv(originalUri)).append('\t')
                    .append(escapeTsv(originalName)).append('\n');
            reportProgress(index, mediaPaths.size(), "archive media");
            index++;
        }
        return manifest.toString();
    }

    private String escapeTsv(String value) {
        if (value == null) return "";
        return value.replace("\\", "\\\\").replace("\t", "\\t").replace("\n", "\\n").replace("\r", "");
    }

    private String unescapeTsv(String value) {
        if (value == null) return "";
        StringBuilder out = new StringBuilder();
        boolean esc = false;
        for (int i = 0; i < value.length(); i++) {
            char c = value.charAt(i);
            if (esc) {
                if (c == 't') out.append('\t');
                else if (c == 'n') out.append('\n');
                else out.append(c);
                esc = false;
            } else if (c == '\\') {
                esc = true;
            } else {
                out.append(c);
            }
        }
        if (esc) out.append('\\');
        return out.toString();
    }


    private boolean isCompatibleBackupJsonEntry(String lower) {
        if (lower == null) return false;
        if (lower.equals("backup/valora_backup.json") || lower.endsWith("/valora_backup.json") || lower.equals("valora_backup.json")) return true;
        if (lower.equals("backup/zhipu_backup.json") || lower.endsWith("/zhipu_backup.json") || lower.equals("zhipu_backup.json")) return true;
        if (lower.equals("backup/backup.json") || lower.endsWith("/backup.json") || lower.equals("backup.json")) return true;
        // 相容歷史中文 / 拼音品牌包：只在 backup 目錄或根目錄接受 *_backup.json，避免誤讀媒體側邊檔案。
        if (lower.endsWith("_backup.json")) {
            return !lower.contains("/") || lower.startsWith("backup/") || lower.contains("/backup/");
        }
        return false;
    }

    private static final class ArchiveBudget {
        long totalBytes = 0;
        long entryBytes = 0;

        void beginEntry() {
            entryBytes = 0;
        }

        void consume(int count) throws IOException {
            entryBytes += count;
            totalBytes += count;
            if (entryBytes > ARCHIVE_MAX_ENTRY_BYTES || totalBytes > ARCHIVE_MAX_UNCOMPRESSED_BYTES) {
                throw new IOException("Archive exceeds the allowed uncompressed size");
            }
        }
    }

    private static final class CountingInputStream extends FilterInputStream {
        private final long limit;
        private long count = 0;

        CountingInputStream(InputStream input, long limit) {
            super(input);
            this.limit = limit;
        }

        @Override
        public int read() throws IOException {
            final int value = super.read();
            if (value >= 0) consume(1);
            return value;
        }

        @Override
        public int read(byte[] buffer, int offset, int length) throws IOException {
            final int value = super.read(buffer, offset, length);
            if (value > 0) consume(value);
            return value;
        }

        private void consume(int amount) throws IOException {
            count += amount;
            if (count > limit) throw new IOException("Archive exceeds the allowed compressed size");
        }
    }

    private String normalizeArchiveEntryName(String rawName) throws IOException {
        if (rawName == null) throw new IOException("Archive entry has no name");
        final String raw = rawName.replace('\\', '/');
        if (raw.trim().isEmpty() || raw.startsWith("/") || raw.matches("^[A-Za-z]:.*")) {
            throw new IOException("Archive contains an unsafe path");
        }
        final StringBuilder normalized = new StringBuilder();
        for (String part : raw.split("/")) {
            if (part.isEmpty() || ".".equals(part)) continue;
            if ("..".equals(part) || part.contains(":")) {
                throw new IOException("Archive contains an unsafe path");
            }
            if (normalized.length() > 0) normalized.append('/');
            normalized.append(part);
        }
        if (normalized.length() == 0) throw new IOException("Archive entry has no usable path");
        return normalized.toString();
    }

    private File canonicalChild(File root, String relative) throws IOException {
        final File canonicalRoot = root.getCanonicalFile();
        final File candidate = new File(root, relative).getCanonicalFile();
        final String rootPath = canonicalRoot.getPath();
        if (!candidate.equals(canonicalRoot) && !candidate.getPath().startsWith(rootPath + File.separator)) {
            throw new IOException("Path escapes the archive staging directory");
        }
        return candidate;
    }

    private File archiveStageRoot() {
        return new File(getFilesDir(), ARCHIVE_STAGE_ROOT);
    }

    private File archiveStageDirectory(String stagingId) throws IOException {
        if (stagingId == null || !stagingId.matches("[A-Za-z0-9_-]{8,80}")) {
            throw new IOException("Invalid archive staging id");
        }
        return canonicalChild(archiveStageRoot(), stagingId);
    }

    private byte[] readZipEntry(ZipInputStream zis, ArchiveBudget budget) throws IOException {
        final ByteArrayOutputStream bout = new ByteArrayOutputStream();
        copyBounded(zis, bout, budget);
        return bout.toByteArray();
    }

    private void copyBounded(InputStream input, OutputStream output, ArchiveBudget budget) throws IOException {
        final byte[] buffer = new byte[8192];
        int count;
        budget.beginEntry();
        while ((count = input.read(buffer)) >= 0) {
            throwIfInterrupted();
            if (count == 0) continue;
            budget.consume(count);
            output.write(buffer, 0, count);
        }
    }

    private String sha256File(File file) throws Exception {
        final MessageDigest digest = MessageDigest.getInstance("SHA-256");
        final FileInputStream input = new FileInputStream(file);
        try {
            final byte[] buffer = new byte[8192];
            int count;
            while ((count = input.read(buffer)) >= 0) {
                throwIfInterrupted();
                if (count > 0) digest.update(buffer, 0, count);
            }
        } finally {
            input.close();
        }
        final StringBuilder result = new StringBuilder();
        for (byte value : digest.digest()) result.append(String.format(java.util.Locale.US, "%02x", value));
        return result.toString();
    }

    private String readUtf8File(File file) throws Exception {
        final FileInputStream input = new FileInputStream(file);
        try {
            final ByteArrayOutputStream output = new ByteArrayOutputStream();
            final byte[] buffer = new byte[8192];
            int count;
            while ((count = input.read(buffer)) >= 0) {
                if (count > 0) output.write(buffer, 0, count);
            }
            return output.toString("UTF-8");
        } finally {
            input.close();
        }
    }

    private void writeUtf8File(File file, String text) throws Exception {
        final File parent = file.getParentFile();
        if (parent != null && !parent.exists() && !parent.mkdirs()) {
            throw new IOException("Could not create archive staging directory");
        }
        final FileOutputStream output = new FileOutputStream(file, false);
        try {
            output.write((text == null ? "" : text).getBytes(StandardCharsets.UTF_8));
            output.flush();
        } finally {
            output.close();
        }
    }

    private void deleteRecursively(File target) {
        if (target == null || !target.exists()) return;
        if (target.isDirectory()) {
            final File[] children = target.listFiles();
            if (children != null) for (File child : children) deleteRecursively(child);
        }
        target.delete();
    }

    private String fileUri(File file) {
        return "file://" + file.getAbsolutePath();
    }

    private void validateArchiveMediaReferences(JSONObject value, File stageDir) throws Exception {
        ArchiveMediaRewriter.validate(value, canonicalChild(stageDir, "media"));
    }

    private void restoreDataArchiveFromUri(Uri uri, MethodChannel.Result result) {
        submitBackground("archive_import", backgroundExecutor,
                () -> restoreDataArchiveFromUriBlocking(uri), result,
                "archive_import_error", null);
    }

    private String restoreDataArchiveFromUriBlocking(Uri uri) {
        ZipInputStream zis = null;
        File stageDir = null;
        try {
            final InputStream raw = getContentResolver().openInputStream(uri);
            if (raw == null) {
                return "{\"ok\":false,\"message\":\""
                        + escape(getString(R.string.archive_restore_read_failed)) + "\"}";
            }
            final File stageRoot = archiveStageRoot();
            if (!stageRoot.exists() && !stageRoot.mkdirs()) throw new IOException("Could not create archive staging root");
            final String stagingId = "archive_" + UUID.randomUUID().toString().replace("-", "");
            stageDir = canonicalChild(stageRoot, stagingId);
            final File stageMediaDir = canonicalChild(stageDir, "media");
            if (!stageMediaDir.mkdirs()) throw new IOException("Could not create archive media staging directory");

            final CountingInputStream counted = new CountingInputStream(raw, ARCHIVE_MAX_COMPRESSED_BYTES);
            zis = new ZipInputStream(counted);
            String backupJson = "";
            String mediaManifest = "";
            final Map<String, String> mediaMap = new HashMap<>();
            final Map<String, String> mediaEntryMap = new HashMap<>();
            final Set<String> ambiguousMediaKeys = new LinkedHashSet<>();
            final Set<String> ambiguousEntryKeys = new LinkedHashSet<>();
            final Map<String, String> mediaHashes = new LinkedHashMap<>();
            final Map<String, String> mediaOriginalNames = new LinkedHashMap<>();
            final ArchiveBudget budget = new ArchiveBudget();
            int mediaCount = 0;
            int sqliteCount = 0;
            int totalEntries = 0;
            ZipEntry entry;
            while ((entry = zis.getNextEntry()) != null) {
                throwIfInterrupted();
                if (++totalEntries > ARCHIVE_MAX_ENTRIES) throw new IOException("Archive has too many entries");
                final String entryName = normalizeArchiveEntryName(entry.getName());
                if (entry.isDirectory()) {
                    zis.closeEntry();
                    continue;
                }
                final String lower = entryName.toLowerCase(java.util.Locale.US);
                if (isCompatibleBackupJsonEntry(lower)) {
                    backupJson = new String(readZipEntry(zis, budget), StandardCharsets.UTF_8);
                } else if (lower.equals("backup/media_manifest.tsv") || lower.endsWith("/media_manifest.tsv")) {
                    mediaManifest = new String(readZipEntry(zis, budget), StandardCharsets.UTF_8);
                } else if (lower.startsWith("media/") || lower.contains("/media/")) {
                    final String rawName = entryName.substring(entryName.lastIndexOf('/') + 1);
                    final String originalName = rawName.replaceFirst("^\\d{3}_", "").replaceAll("[^a-zA-Z0-9._-]", "_");
                    final String safeOriginalName = originalName.trim().isEmpty() ? "media_" + mediaCount : originalName;
                    final String stagedName = String.format(java.util.Locale.US, "%04d_%s", mediaCount, safeOriginalName);
                    final File stagedFile = canonicalChild(stageMediaDir, stagedName);
                    final FileOutputStream output = new FileOutputStream(stagedFile, false);
                    try {
                        copyBounded(zis, output, budget);
                    } finally {
                        output.close();
                    }
                    final String stagedUri = fileUri(stagedFile);
                    ArchiveMediaMappings.putUnique(mediaEntryMap, ambiguousEntryKeys, entryName, stagedUri);
                    ArchiveMediaMappings.putUnique(mediaEntryMap, ambiguousEntryKeys, rawName, stagedUri);
                    ArchiveMediaMappings.putUnique(mediaMap, ambiguousMediaKeys, safeOriginalName, stagedUri);
                    ArchiveMediaMappings.putUnique(mediaMap, ambiguousMediaKeys, rawName, stagedUri);
                    ArchiveMediaMappings.putUnique(mediaMap, ambiguousMediaKeys,
                            rawName.replaceFirst("^\\d{3}_", ""), stagedUri);
                    mediaHashes.put(stagedName, sha256File(stagedFile));
                    mediaOriginalNames.put(stagedName, safeOriginalName);
                    mediaCount++;
                    reportProgress(mediaCount, -1, "archive media");
                } else if (lower.startsWith("sqlite/") || lower.contains("/sqlite/")) {
                    sqliteCount++;
                    readZipEntry(zis, budget);
                } else {
                    readZipEntry(zis, budget);
                }
                zis.closeEntry();
            }
            zis.close();
            zis = null;
            if (backupJson.trim().isEmpty()) throw new IOException(getString(R.string.archive_restore_no_json));
            applyMediaManifest(mediaManifest, mediaEntryMap, mediaMap, ambiguousMediaKeys);
            final String rewrittenJson = rewriteArchiveMediaPaths(backupJson, mediaMap);
            final JSONObject parsedJson = new JSONObject(rewrittenJson);
            validateArchiveMediaReferences(parsedJson, stageDir);
            writeUtf8File(canonicalChild(stageDir, "payload.json"), rewrittenJson);
            final JSONObject metadata = new JSONObject();
            metadata.put("stagingId", stagingId);
            metadata.put("payloadFile", "payload.json");
            final JSONArray media = new JSONArray();
            for (Map.Entry<String, String> item : mediaHashes.entrySet()) {
                final JSONObject mediaItem = new JSONObject();
                mediaItem.put("name", item.getKey());
                mediaItem.put("sha256", item.getValue());
                mediaItem.put("originalName", mediaOriginalNames.get(item.getKey()));
                media.put(mediaItem);
            }
            metadata.put("media", media);
            writeUtf8File(canonicalChild(stageDir, "metadata.json"), metadata.toString());
            final String jsonPath = fileUri(canonicalChild(stageDir, "payload.json"));
            final StringBuilder response = new StringBuilder();
            response.append("{\"ok\":true");
            response.append(",\"message\":\"").append(escape(getString(R.string.archive_restore_read_ok))).append("\"");
            response.append(",\"stagingId\":\"").append(escape(stagingId)).append("\"");
            response.append(",\"mediaCount\":").append(mediaCount);
            response.append(",\"sqliteCount\":").append(sqliteCount);
            response.append(",\"entryCount\":").append(totalEntries);
            response.append(",\"jsonSize\":").append(rewrittenJson.length());
            response.append(",\"jsonPath\":\"").append(escape(jsonPath)).append("\"");
            if (rewrittenJson.length() < 256000) response.append(",\"json\":\"").append(escape(rewrittenJson)).append("\"");
            response.append("}");
            return response.toString();
        } catch (Exception e) {
            if (stageDir != null) deleteRecursively(stageDir);
            if (Thread.currentThread().isInterrupted() || isCancellationFailure(e)) {
                throw new RuntimeException("Operation cancelled", e);
            }
            return "{\"ok\":false,\"message\":\"" + escape(archiveRestoreErrorMessage(e)) + "\"}";
        } finally {
            if (zis != null) {
                try { zis.close(); } catch (Exception ignored) {}
            }
        }
    }

    private String commitDataArchive(String stagingId) {
        final List<File> movedFiles = new ArrayList<>();
        File stageDir = null;
        File committedJson = null;
        File rollbackManifest = null;
        try {
            stageDir = archiveStageDirectory(stagingId);
            final JSONObject metadata = new JSONObject(readUtf8File(canonicalChild(stageDir, "metadata.json")));
            final String payload = readUtf8File(canonicalChild(stageDir, metadata.optString("payloadFile", "payload.json")));
            final JSONArray media = metadata.optJSONArray("media");
            final File mediaDir = new File(getFilesDir(), "valora_media");
            final Map<String, String> replacements = new HashMap<>();
            final StringBuilder rollbackPaths = new StringBuilder();
            int index = 0;
            if (media != null) {
                for (int i = 0; i < media.length(); i++) {
                    throwIfInterrupted();
                    final JSONObject item = media.getJSONObject(i);
                    final String stagedName = item.optString("name", "");
                    final String expectedHash = item.optString("sha256", "");
                    final String originalName = item.optString("originalName", "media_" + index);
                    final File staged = canonicalChild(canonicalChild(stageDir, "media"), stagedName);
                    if (!staged.isFile() || stagedName.trim().isEmpty() || !sha256File(staged).equalsIgnoreCase(expectedHash)) {
                        throw new IOException("Archive media hash verification failed");
                    }
                    final File target = ArchiveRestorePaths.reserve(mediaDir, originalName);
                    // Track the reserved file before copying so an interrupted copy is removed too.
                    movedFiles.add(target);
                    moveArchiveFile(staged, target);
                    replacements.put(fileUri(staged), fileUri(target));
                    rollbackPaths.append(target.getCanonicalPath()).append('\n');
                    index++;
                    reportProgress(index, media.length(), "archive commit media");
                }
            }
            String rewrittenJson = ArchiveMediaRewriter.rewrite(payload, replacements);
            final JSONObject parsed = new JSONObject(rewrittenJson);
            validateCommittedMediaReferences(parsed, mediaDir);
            final File restoreDir = new File(getFilesDir(), "valora_restore");
            if (!restoreDir.exists() && !restoreDir.mkdirs()) throw new IOException("Could not create restore directory");
            committedJson = canonicalChild(restoreDir, "committed_" + stagingId + ".json");
            rollbackManifest = canonicalChild(restoreDir, "rollback_" + stagingId + ".txt");
            writeUtf8File(committedJson, rewrittenJson);
            writeUtf8File(rollbackManifest, rollbackPaths.toString());
            deleteRecursively(stageDir);
            final String jsonPath = fileUri(committedJson);
            final StringBuilder response = new StringBuilder();
            response.append("{\"ok\":true,\"stagingId\":\"").append(escape(stagingId)).append("\"");
            response.append(",\"jsonPath\":\"").append(escape(jsonPath)).append("\"");
            if (rewrittenJson.length() < 256000) response.append(",\"json\":\"").append(escape(rewrittenJson)).append("\"");
            response.append("}");
            return response.toString();
        } catch (Exception e) {
            for (File file : movedFiles) if (file != null) file.delete();
            if (committedJson != null) committedJson.delete();
            if (rollbackManifest != null) rollbackManifest.delete();
            if (stageDir != null) deleteRecursively(stageDir);
            if (Thread.currentThread().isInterrupted() || isCancellationFailure(e)) {
                throw new RuntimeException("Operation cancelled", e);
            }
            return "{\"ok\":false,\"message\":\"" + escape(archiveRestoreErrorMessage(e)) + "\"}";
        }
    }

    private String archiveRestoreErrorMessage(Exception error) {
        if (error instanceof ArchiveMediaRewriter.MissingMediaException) {
            return getString(R.string.archive_restore_media_invalid);
        }
        return error.getMessage();
    }

    private void validateCommittedMediaReferences(JSONObject value, File mediaDir) throws Exception {
        ArchiveMediaRewriter.validate(value, mediaDir);
    }

    private void moveArchiveFile(File source, File target) throws Exception {
        final File parent = target.getParentFile();
        if (parent != null && !parent.exists() && !parent.mkdirs()) throw new IOException("Could not create media directory");
        if (source.renameTo(target)) return;
        final FileInputStream input = new FileInputStream(source);
        final FileOutputStream output = new FileOutputStream(target, false);
        try {
            final byte[] buffer = new byte[8192];
            int count;
            while ((count = input.read(buffer)) >= 0) {
                throwIfInterrupted();
                if (count > 0) output.write(buffer, 0, count);
            }
            output.flush();
        } finally {
            input.close();
            output.close();
        }
        if (!source.delete()) throw new IOException("Could not finalize staged media file");
    }

    private String discardDataArchive(String stagingId) {
        try {
            deleteRecursively(archiveStageDirectory(stagingId));
            return "{\"ok\":true}";
        } catch (Exception e) {
            if (Thread.currentThread().isInterrupted() || isCancellationFailure(e)) {
                throw new RuntimeException("Operation cancelled", e);
            }
            return "{\"ok\":false,\"message\":\"" + escape(e.getMessage()) + "\"}";
        }
    }

    private String rollbackDataArchive(String stagingId) {
        try {
            final File restoreDir = new File(getFilesDir(), "valora_restore");
            final File manifest = canonicalChild(restoreDir, "rollback_" + stagingId + ".txt");
            final File mediaDir = new File(getFilesDir(), "valora_media");
            if (manifest.isFile()) {
                final String root = mediaDir.getCanonicalPath();
                for (String line : readUtf8File(manifest).split("\\r?\\n")) {
                    if (line.trim().isEmpty()) continue;
                    final File target = new File(line).getCanonicalFile();
                    if (target.getPath().startsWith(root + File.separator)) target.delete();
                }
            }
            manifest.delete();
            canonicalChild(restoreDir, "committed_" + stagingId + ".json").delete();
            deleteRecursively(archiveStageDirectory(stagingId));
            return "{\"ok\":true}";
        } catch (Exception e) {
            if (Thread.currentThread().isInterrupted() || isCancellationFailure(e)) {
                throw new RuntimeException("Operation cancelled", e);
            }
            return "{\"ok\":false,\"message\":\"" + escape(e.getMessage()) + "\"}";
        }
    }

    private String finalizeDataArchive(String stagingId) {
        try {
            final File restoreDir = new File(getFilesDir(), "valora_restore");
            canonicalChild(restoreDir, "rollback_" + stagingId + ".txt").delete();
            canonicalChild(restoreDir, "committed_" + stagingId + ".json").delete();
            deleteRecursively(archiveStageDirectory(stagingId));
            return "{\"ok\":true}";
        } catch (Exception e) {
            if (Thread.currentThread().isInterrupted() || isCancellationFailure(e)) {
                throw new RuntimeException("Operation cancelled", e);
            }
            return "{\"ok\":false,\"message\":\"" + escape(e.getMessage()) + "\"}";
        }
    }

    private void applyMediaManifest(String manifest, Map<String, String> mediaEntryMap,
                                    Map<String, String> mediaMap, Set<String> ambiguousMediaKeys) {
        if (manifest == null || manifest.trim().length() == 0 || mediaEntryMap == null || mediaEntryMap.isEmpty()) return;
        String[] lines = manifest.split("\\r?\\n");
        for (int i = 1; i < lines.length; i++) {
            String line = lines[i];
            if (line == null || line.trim().length() == 0) continue;
            String[] parts = line.split("\\t", -1);
            if (parts.length < 4) continue;
            String entryName = unescapeTsv(parts[0]);
            String originalPath = unescapeTsv(parts[1]);
            String originalUri = unescapeTsv(parts[2]);
            String originalName = unescapeTsv(parts[3]);
            String restored = mediaEntryMap.get(entryName);
            if (restored == null) {
                String rawName = entryName.substring(entryName.lastIndexOf('/') + 1);
                restored = mediaEntryMap.get(rawName);
            }
            if (restored == null) continue;
            if (originalPath != null && originalPath.length() > 0) {
                ArchiveMediaMappings.putUnique(mediaMap, ambiguousMediaKeys, originalPath, restored);
                ArchiveMediaMappings.putUnique(mediaMap, ambiguousMediaKeys, "file://" + originalPath, restored);
            }
            ArchiveMediaMappings.putUnique(mediaMap, ambiguousMediaKeys, originalUri, restored);
            ArchiveMediaMappings.putUnique(mediaMap, ambiguousMediaKeys, originalName, restored);
        }
    }

    private String readPrivateTextFile(String rawPath) {
        try {
            String path = rawPath == null ? "" : rawPath.trim();
            if (path.startsWith("file://")) path = Uri.parse(path).getPath();
            if (path.length() == 0) return "";
            File file = new File(path);
            File root = getFilesDir();
            String canonicalFile = file.getCanonicalPath();
            String canonicalRoot = root.getCanonicalPath();
            if (!canonicalFile.equals(canonicalRoot) && !canonicalFile.startsWith(canonicalRoot + File.separator)) return "";
            try (FileInputStream in = new FileInputStream(file)) {
                ByteArrayOutputStream out = new ByteArrayOutputStream();
                byte[] buf = new byte[8192];
                int n;
                while ((n = in.read(buf)) >= 0) {
                    throwIfInterrupted();
                    if (n > 0) out.write(buf, 0, n);
                }
                return out.toString("UTF-8");
            }
        } catch (Exception e) {
            if (Thread.currentThread().isInterrupted() || isCancellationFailure(e)) {
                throw new RuntimeException("Operation cancelled", e);
            }
            return "";
        }
    }


    private String rewriteArchiveMediaPaths(String json, Map<String, String> mediaMap) throws Exception {
        return ArchiveMediaRewriter.rewrite(json, mediaMap);
    }


    private void shareText(String title, String text) {
        Intent send = new Intent(Intent.ACTION_SEND);
        send.setType("text/plain");
        send.putExtra(Intent.EXTRA_SUBJECT, title);
        send.putExtra(Intent.EXTRA_TEXT, text);
        startActivity(Intent.createChooser(send, title));
    }

    private String readClipboardText() {
        ClipboardManager cm = (ClipboardManager) getSystemService(Context.CLIPBOARD_SERVICE);
        if (cm == null || !cm.hasPrimaryClip()) return "";
        ClipData data = cm.getPrimaryClip();
        if (data == null || data.getItemCount() == 0) return "";
        CharSequence text = data.getItemAt(0).coerceToText(this);
        return text == null ? "" : text.toString();
    }

    private void writeClipboardText(String text) {
        ClipboardManager cm = (ClipboardManager) getSystemService(Context.CLIPBOARD_SERVICE);
        if (cm != null) cm.setPrimaryClip(ClipData.newPlainText(getString(R.string.app_name), text));
    }

    private void scheduleNotification(String title, String text, long delayMillis) {
        Intent intent = new Intent(this, ReminderReceiver.class);
        intent.putExtra("title", title);
        intent.putExtra("text", text);
        PendingIntent pi = PendingIntent.getBroadcast(this, 7201, intent, PendingIntent.FLAG_UPDATE_CURRENT | PendingIntent.FLAG_IMMUTABLE);
        AlarmManager alarm = (AlarmManager) getSystemService(Context.ALARM_SERVICE);
        if (alarm != null) alarm.set(AlarmManager.RTC_WAKEUP, System.currentTimeMillis() + Math.max(3000L, delayMillis), pi);
    }

    private void cancelNotification() {
        Intent intent = new Intent(this, ReminderReceiver.class);
        PendingIntent pi = PendingIntent.getBroadcast(this, 7201, intent, PendingIntent.FLAG_UPDATE_CURRENT | PendingIntent.FLAG_IMMUTABLE);
        AlarmManager alarm = (AlarmManager) getSystemService(Context.ALARM_SERVICE);
        if (alarm != null) alarm.cancel(pi);
    }

    private boolean createDynamicShortcuts() {
        if (Build.VERSION.SDK_INT < 25) return false;
        ShortcutManager manager = getSystemService(ShortcutManager.class);
        if (manager == null) return false;
        Intent addAsset = new Intent(this, MainActivity.class).setAction("com.valora.assets.ADD_ASSET");
        Intent addWish = new Intent(this, MainActivity.class).setAction("com.valora.assets.ADD_WISH");
        ShortcutInfo s1 = new ShortcutInfo.Builder(this, "add_asset")
                .setShortLabel(getString(R.string.shortcut_add_asset_short))
                .setLongLabel(getString(R.string.shortcut_add_asset_long))
                .setIcon(Icon.createWithResource(this, R.drawable.ic_shortcut_add))
                .setIntent(addAsset)
                .build();
        ShortcutInfo s2 = new ShortcutInfo.Builder(this, "add_wish")
                .setShortLabel(getString(R.string.shortcut_add_wish_short))
                .setLongLabel(getString(R.string.shortcut_add_wish_long))
                .setIcon(Icon.createWithResource(this, R.drawable.ic_shortcut_wish))
                .setIntent(addWish)
                .build();
        manager.setDynamicShortcuts(Arrays.asList(s1, s2));
        return true;
    }

    @SuppressWarnings("unchecked")
    private void updateHomeWidget(Object arguments) {
        Map<String, Object> args = arguments instanceof Map ? (Map<String, Object>) arguments : new HashMap<>();
        Set<String> targets = widgetTargets(args.get("targets"));
        boolean refreshTotal = shouldRefreshWidget(targets, "total");
        boolean refreshWish = shouldRefreshWidget(targets, "wish");
        boolean refreshDaily = shouldRefreshWidget(targets, "daily");
        boolean refreshHealth = shouldRefreshWidget(targets, "health");
        boolean refreshQuick = shouldRefreshWidget(targets, "quick");
        boolean refreshDue = shouldRefreshWidget(targets, "due");
        boolean refreshSnapshot = shouldRefreshWidget(targets, "snapshot");
        boolean refreshMini = shouldRefreshWidget(targets, "mini");
        SharedPreferences prefs = getSharedPreferences("valora_widget", Context.MODE_PRIVATE);
        SharedPreferences.Editor editor = prefs.edit();
        if (refreshTotal || refreshDue) {
            editor.putInt("assetCount", intArg(args.get("assetCount"), 0));
        }
        if (refreshWish || refreshSnapshot) {
            editor.putInt("wishCount", intArg(args.get("wishCount"), 0));
            editor.putInt("snapshotCount", intArg(args.get("snapshotCount"), 0));
        }
        if (refreshTotal || refreshDaily) {
            editor.putInt("servingCount", intArg(args.get("servingCount"), 0));
        }
        if (refreshHealth) {
            editor.putInt("retiredCount", intArg(args.get("retiredCount"), 0));
            editor.putInt("leakCount", intArg(args.get("leakCount"), 0));
        }
        if (refreshTotal) {
            editor.putInt("soldCount", intArg(args.get("soldCount"), 0));
        }
        if (refreshHealth || refreshDue) {
            editor.putInt("dueSoonCount", intArg(args.get("dueSoonCount"), 0));
        }
        if (refreshTotal || refreshDaily || refreshMini) {
            editor.putString("currency", arg(args.get("currency"), "¥"));
            editor.putString("averageDailyCost", widgetAmount(args.get("averageDailyCost")));
        }
        if (refreshTotal || refreshMini) {
            editor.putString("totalAssetValue", widgetAmount(args.get("totalAssetValue")));
        }
        editor.apply();
        AppWidgetManager appWidgetManager = AppWidgetManager.getInstance(this);
        if (refreshTotal) ValoraWidgetProvider.updateAll(this, appWidgetManager);
        if (refreshWish) ValoraWishWidgetProvider.updateAll(this, appWidgetManager);
        if (refreshDaily) ValoraDailyWidgetProvider.updateAll(this, appWidgetManager);
        if (refreshHealth) ValoraHealthWidgetProvider.updateAll(this, appWidgetManager);
        if (refreshQuick) ValoraQuickWidgetProvider.updateAll(this, appWidgetManager);
        if (refreshDue) ValoraDueWidgetProvider.updateAll(this, appWidgetManager);
        if (refreshSnapshot) ValoraSnapshotWidgetProvider.updateAll(this, appWidgetManager);
        if (refreshMini) ValoraMiniWidgetProvider.updateAll(this, appWidgetManager);
    }

    private Set<String> widgetTargets(Object raw) {
        if (!(raw instanceof List)) return null;
        Set<String> targets = new LinkedHashSet<>();
        for (Object value : (List<?>) raw) {
            if (value != null) targets.add(String.valueOf(value));
        }
        return targets;
    }

    private boolean shouldRefreshWidget(Set<String> targets, String target) {
        return targets == null || targets.contains("all") || targets.contains(target);
    }

    private boolean requestNotificationPermission() {
        if (Build.VERSION.SDK_INT >= 33) {
            requestPermissions(new String[]{Manifest.permission.POST_NOTIFICATIONS}, 7901);
            return true;
        }
        return false;
    }

    private void openNotificationSettings() {
        Intent intent;
        if (Build.VERSION.SDK_INT >= 26) {
            intent = new Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS);
            intent.putExtra(Settings.EXTRA_APP_PACKAGE, getPackageName());
        } else {
            intent = new Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.parse("package:" + getPackageName()));
        }
        startActivity(intent);
    }

    private void openAppSettings() {
        startActivity(new Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.parse("package:" + getPackageName())));
    }

    @SuppressWarnings("deprecation")
    private String intentToJson(Intent intent) {
        if (intent == null) return "";
        String action = intent.getAction();
        String type = intent.getType();
        String text = intent.getStringExtra(Intent.EXTRA_TEXT);
        Uri uri = intent.getData();
        if (uri == null && intent.getClipData() != null && intent.getClipData().getItemCount() > 0) {
            uri = intent.getClipData().getItemAt(0).getUri();
        }
        if (uri == null && Intent.ACTION_SEND.equals(action)) {
            Object stream = intent.getParcelableExtra(Intent.EXTRA_STREAM);
            if (stream instanceof Uri) uri = (Uri) stream;
        }
        return "{"
                + "\"action\":\"" + escape(action) + "\","
                + "\"type\":\"" + escape(type) + "\","
                + "\"text\":\"" + escape(text) + "\","
                + "\"uri\":\"" + escape(uri == null ? null : uri.toString()) + "\""
                + "}";
    }

    private String escape(String value) {
        if (value == null) return "";
        return value.replace("\\", "\\\\").replace("\"", "\\\"").replace("\n", "\\n").replace("\r", "");
    }

    private String arg(Object value, String fallback) { return value == null ? fallback : String.valueOf(value); }
    private int intArg(Object value, int fallback) { try { return value instanceof Number ? ((Number) value).intValue() : Integer.parseInt(String.valueOf(value)); } catch (Exception e) { return fallback; } }
    private long longArg(Object value, long fallback) { try { return value instanceof Number ? ((Number) value).longValue() : Long.parseLong(String.valueOf(value)); } catch (Exception e) { return fallback; } }
    private double doubleArg(Object value, double fallback) { try { return value instanceof Number ? ((Number) value).doubleValue() : Double.parseDouble(String.valueOf(value)); } catch (Exception e) { return fallback; } }
    private String widgetAmount(Object value) {
        double amount = doubleArg(value, 0);
        return Double.isNaN(amount) || Double.isInfinite(amount)
                ? "—" : String.format(java.util.Locale.US, "%.2f", amount);
    }
}
