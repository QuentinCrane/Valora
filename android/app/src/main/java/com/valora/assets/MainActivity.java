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

import com.google.mlkit.vision.segmentation.subject.Subject;
import com.google.mlkit.vision.segmentation.subject.SubjectSegmentation;
import com.google.mlkit.vision.segmentation.subject.SubjectSegmenter;
import com.google.mlkit.vision.segmentation.subject.SubjectSegmenterOptions;

import com.google.mlkit.vision.barcode.common.Barcode;

import com.google.mlkit.vision.barcode.BarcodeScanning;

import com.google.mlkit.vision.barcode.BarcodeScanner;

import com.google.android.gms.tasks.Tasks;

import java.util.regex.Pattern;

import java.util.regex.Matcher;

import java.io.FileOutputStream;
import java.io.FileInputStream;
import java.io.FileWriter;
import java.io.FilterInputStream;
import java.io.IOException;

import java.io.File;

import android.graphics.Bitmap;
import android.graphics.Rect;
import android.graphics.Paint;
import android.graphics.Canvas;
import android.graphics.BitmapFactory;
import android.graphics.BlurMaskFilter;
import android.graphics.Matrix;
import android.media.ExifInterface;
import android.security.keystore.KeyGenParameterSpec;
import android.security.keystore.KeyProperties;
import android.util.Base64;

import java.io.ByteArrayOutputStream;
import java.io.InputStream;
import java.io.OutputStream;
import java.nio.charset.StandardCharsets;
import java.nio.FloatBuffer;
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
import java.util.concurrent.atomic.AtomicReference;
import java.util.concurrent.CountDownLatch;
import java.util.zip.ZipEntry;
import java.util.zip.ZipOutputStream;
import java.util.zip.ZipInputStream;

import javax.crypto.Cipher;
import javax.crypto.KeyGenerator;
import javax.crypto.SecretKey;
import javax.crypto.spec.GCMParameterSpec;

import org.json.JSONObject;
import org.json.JSONArray;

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
    private MethodChannel.Result pendingResult;
    private int pendingRequestCode;
    private String pendingOperation;
    private String pendingCapturePath;
    private String pendingCaptureUri;
    private Intent pendingLaunchIntent;
    private boolean pendingLegacyImageFallback;
    private boolean restoredMediaOperation;
    private boolean segmentationInitInFlight;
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
        nativeChannel = null;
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
        final String operationId = (operation == null || operation.trim().isEmpty()
                ? "native" : operation) + "_" + UUID.randomUUID().toString().replace("-", "");
        operationCompletions.put(operationId, new AtomicBoolean(false));
        operationResults.put(operationId, result);
        operationNames.put(operationId, operation);
        final FutureTask<Void> task = new FutureTask<>(() -> {
            activeOperationId.set(operationId);
            activeOperationName.set(operation);
            emitNativeProgress(operationId, operation, "started", 0, -1, null);
            try {
                final Object value = work.run();
                postToMain(() -> {
                    if (!claimOperationCompletion(operationId)) return;
                    removeOperation(operationId);
                    emitNativeProgress(operationId, operation, "completed", 1, 1, null);
                    if (success == null) result.success(value); else success.accept(value);
                });
            } catch (Exception error) {
                final boolean cancelled = Thread.currentThread().isInterrupted()
                        || isCancellationFailure(error);
                final String code = cancelled ? "cancelled" : failureCode;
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
            ReminderScheduler.sync(this);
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
                            return storeDb.saveJson(json == null ? "" : json);
                        }, result, "storage_write_failed", null);
                    } else if ("markValidated".equals(call.method)) {
                        submitBackground("database_validate", databaseExecutor, () -> {
                            String json = call.argument("json");
                            return storeDb.markValidated(json == null ? "" : json);
                        }, result, "storage_snapshot_failed", null);
                    } else if ("loadCredentials".equals(call.method)) {
                        submitBackground("credentials_load", databaseExecutor,
                                () -> loadSecureCredentials(), result,
                                "credentials_read_failed", null);
                    } else if ("saveCredentials".equals(call.method)) {
                        submitBackground("credentials_save", databaseExecutor, () -> {
                            String username = call.argument("username");
                            String password = call.argument("password");
                            return saveSecureCredentials(
                                    username == null ? "" : username,
                                    password == null ? "" : password);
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
                case "setStickerEngineConfig":
                    setStickerEngineConfig(call.arguments);
                    result.success(true);
                    break;
                case "getStickerEngineConfig":
                    result.success(buildStickerEngineConfigJson(readStickerEngineConfig()));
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
                    result.success(ReminderScheduler.sync(this));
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
                case "enqueueCloudBackup":
                    CloudBackupWorker.enqueue(this);
                    result.success(true);
                    break;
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
        return result;
    }

    private boolean saveSecureCredentials(String username, String password) throws Exception {
        if (username == null) username = "";
        if (password == null) password = "";
        if (username.trim().isEmpty() && password.isEmpty()) {
            return clearSecureCredentials();
        }
        JSONObject object = new JSONObject();
        object.put("username", username.trim());
        object.put("password", password);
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

        LocalStoreDb(Context context) {
            super(context.getApplicationContext(), DB_NAME, null, DB_VERSION);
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
            return saveValue(KEY, json);
        }

        synchronized boolean saveJsonIfCurrent(String expected, String replacement) {
            SQLiteDatabase db = null;
            boolean transactionStarted = false;
            try {
                db = getWritableDatabase();
                db.beginTransaction();
                transactionStarted = true;
                String current = loadValue(KEY);
                if (!java.util.Objects.equals(current, expected)) return false;
                ContentValues values = new ContentValues();
                values.put("k", KEY);
                values.put("v", replacement == null ? "" : replacement);
                values.put("updated_at", System.currentTimeMillis());
                db.insertWithOnConflict(TABLE, null, values, SQLiteDatabase.CONFLICT_REPLACE);
                db.setTransactionSuccessful();
                return true;
            } catch (Exception e) {
                throw new RuntimeException("Failed to conditionally write local Valora JSON", e);
            } finally {
                if (transactionStarted && db != null) db.endTransaction();
            }
        }

        synchronized boolean markValidated(String json) {
            return saveValue(KEY_LAST_VALIDATED, json);
        }

        private boolean saveValue(String key, String json) {
            SQLiteDatabase db = null;
            boolean transactionStarted = false;
            try {
                db = getWritableDatabase();
                db.beginTransaction();
                transactionStarted = true;
                ContentValues values = new ContentValues();
                values.put("k", key);
                values.put("v", json == null ? "" : json);
                values.put("updated_at", System.currentTimeMillis());
                db.insertWithOnConflict(TABLE, null, values, SQLiteDatabase.CONFLICT_REPLACE);
                db.setTransactionSuccessful();
                return true;
            } catch (Exception e) {
                throw new RuntimeException("Failed to write local Valora JSON", e);
            } finally {
                if (transactionStarted && db != null) db.endTransaction();
            }
        }

        synchronized boolean clearJson() {
            SQLiteDatabase db = getWritableDatabase();
            try {
                db.delete(TABLE, "k IN (?,?)", new String[]{KEY, KEY_LAST_VALIDATED});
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


    private static final class StickerEngineConfig {
        String mode;
        boolean keepCandidates;
        int decodeMaxSide;
        float[] thresholds;
        int maxCandidates;
    }

    private StickerEngineConfig readStickerEngineConfig() {
        SharedPreferences prefs = getSharedPreferences(STICKER_PREFS_NAME, Context.MODE_PRIVATE);
        String mode = prefs.getString("mode", "balanced");
        boolean keepCandidates = prefs.getBoolean("keepCandidates", false);
        StickerEngineConfig config = new StickerEngineConfig();
        config.mode = mode == null ? "balanced" : mode;
        config.keepCandidates = keepCandidates;
        if ("compact".equals(config.mode)) {
            config.decodeMaxSide = 960;
            config.thresholds = new float[]{0.48f, 0.60f};
            config.maxCandidates = 2;
        } else if ("quality".equals(config.mode)) {
            config.decodeMaxSide = 1600;
            config.thresholds = new float[]{0.32f, 0.46f, 0.60f, 0.72f};
            config.maxCandidates = 4;
        } else if ("hqExperimental".equals(config.mode)) {
            config.decodeMaxSide = 1920;
            config.thresholds = new float[]{0.24f, 0.34f, 0.44f, 0.54f, 0.64f, 0.74f};
            config.maxCandidates = 6;
        } else {
            config.mode = "balanced";
            config.decodeMaxSide = 1280;
            config.thresholds = new float[]{0.38f, 0.46f, 0.58f};
            config.maxCandidates = 3;
        }
        return config;
    }

    @SuppressWarnings("unchecked")
    private void setStickerEngineConfig(Object arguments) {
        Map<String, Object> args = arguments instanceof Map ? (Map<String, Object>) arguments : new HashMap<>();
        String mode = arg(args.get("mode"), "balanced");
        boolean keepCandidates = Boolean.TRUE.equals(args.get("keepCandidates"));
        getSharedPreferences(STICKER_PREFS_NAME, Context.MODE_PRIVATE)
                .edit()
                .putString("mode", mode)
                .putBoolean("keepCandidates", keepCandidates)
                .apply();
    }

    private String buildStickerEngineConfigJson(StickerEngineConfig config) {
        return "{\"mode\":\"" + escape(config.mode) + "\",\"keepCandidates\":" + config.keepCandidates + ",\"decodeMaxSide\":" + config.decodeMaxSide + ",\"maxCandidates\":" + config.maxCandidates + "}";
    }

    private String getSubjectSegmentationStatusJson() {
        ensureSubjectSegmentationInitialization();
        SharedPreferences prefs = getSharedPreferences(SEGMENTATION_PREFS_NAME, Context.MODE_PRIVATE);
        String status = getSubjectSegmentationModelStatus();
        String detail = prefs.getString(SEGMENTATION_DETAIL, "not_checked");
        long updatedAt = prefs.getLong("updated_at", 0L);
        return "{\"status\":\"" + escape(status) + "\",\"detail\":\""
                + escape(detail) + "\",\"updatedAt\":" + updatedAt + "}";
    }

    private String getSubjectSegmentationModelStatus() {
        return getSharedPreferences(SEGMENTATION_PREFS_NAME, Context.MODE_PRIVATE)
                .getString(SEGMENTATION_STATUS, SEGMENTATION_STATUS_UNAVAILABLE);
    }

    private boolean usesX86EmulatorGpu() {
        // MediaPipe's GL worker can segfault on this emulator backend in both
        // x86 and translated ARM apps. The failure never reaches Java.
        return ("ranchu".equals(Build.HARDWARE) || "goldfish".equals(Build.HARDWARE))
                && Build.SUPPORTED_ABIS.length > 0 && Build.SUPPORTED_ABIS[0].startsWith("x86");
    }

    private void ensureSubjectSegmentationInitialization() {
        if (usesX86EmulatorGpu()) {
            setSubjectSegmentationStatus(SEGMENTATION_STATUS_UNAVAILABLE, "x86_emulator_gpu");
            return;
        }
        SharedPreferences prefs = getSharedPreferences(SEGMENTATION_PREFS_NAME, Context.MODE_PRIVATE);
        if (segmentationInitInFlight) return;
        if (SEGMENTATION_STATUS_READY.equals(prefs.getString(SEGMENTATION_STATUS, ""))) return;
        segmentationInitInFlight = true;
        setSubjectSegmentationStatus(SEGMENTATION_STATUS_DOWNLOADING, "initializing");
        try {
            SubjectSegmenterOptions options = new SubjectSegmenterOptions.Builder()
                    .enableForegroundBitmap()
                    .enableForegroundConfidenceMask()
                    .build();
            SubjectSegmenter segmenter = SubjectSegmentation.getClient(options);
            segmenter.getInitTask()
                    .addOnSuccessListener(ignored -> {
                        segmentationInitInFlight = false;
                        setSubjectSegmentationStatus(SEGMENTATION_STATUS_READY, "ready");
                        segmenter.close();
                    })
                    .addOnFailureListener(error -> {
                        segmentationInitInFlight = false;
                        setSubjectSegmentationStatus(SEGMENTATION_STATUS_UNAVAILABLE, error.getClass().getSimpleName());
                        segmenter.close();
                    });
        } catch (Throwable error) {
            segmentationInitInFlight = false;
            setSubjectSegmentationStatus(SEGMENTATION_STATUS_UNAVAILABLE, error.getClass().getSimpleName());
        }
    }

    private void setSubjectSegmentationStatus(String status, String detail) {
        getSharedPreferences(SEGMENTATION_PREFS_NAME, Context.MODE_PRIVATE)
                .edit()
                .putString(SEGMENTATION_STATUS, status)
                .putString(SEGMENTATION_DETAIL, detail == null ? "" : detail)
                .putLong("updated_at", System.currentTimeMillis())
                .apply();
    }

    private static final class StickerCandidate {
        String uri;
        String label;
        String engine;
        double score;
        int width;
        int height;
    }

    private void cutoutImageFromUri(Uri uri, MethodChannel.Result result) {
        cutoutImageInternal(uri, false, result);
    }

    private void cutoutImageFromUriDetailed(Uri uri, MethodChannel.Result result) {
        cutoutImageInternal(uri, true, result);
    }

    private void cutoutImageInternal(Uri uri, boolean detailed, MethodChannel.Result result) {
        submitBackground("sticker_cutout", backgroundExecutor,
                () -> processStickerCutout(uri, detailed), result,
                "cutout_error", null);
    }

    private String processStickerCutout(Uri uri, boolean detailed) throws Exception {
        StickerEngineConfig config = readStickerEngineConfig();
        Bitmap source = decodeScaledBitmap(uri, config.decodeMaxSide);
        if (source == null) {
            String persisted = persistImageFromUri(uri);
            if (detailed) {
                return "{\"selectedUri\":\"" + escape(persisted)
                        + "\",\"modelStatus\":\""
                        + escape(getSubjectSegmentationModelStatus())
                        + "\",\"candidates\":[]}";
            }
            return persisted;
        }
        try {
            List<StickerCandidate> candidates = generateStickerCandidatesBlocking(source, config, detailed);
            if (candidates == null || candidates.isEmpty()) {
                Bitmap fallback = createEdgeAwareStickerCutout(source);
                String path = saveStickerPng(fallback, "cutout_");
                if (detailed) {
                    StickerCandidate only = new StickerCandidate();
                    only.uri = path;
                    only.label = getString(R.string.sticker_label_fallback);
                    only.engine = "Heuristic";
                    only.score = 0.42;
                    only.width = fallback.getWidth();
                    only.height = fallback.getHeight();
                    List<StickerCandidate> list = new ArrayList<>();
                    list.add(only);
                    if (fallback != source) fallback.recycle();
                    return buildStickerJson(path, list);
                }
                if (fallback != source) fallback.recycle();
                return path;
            }
            String best = candidates.get(0).uri;
            return detailed ? buildStickerJson(best, candidates) : best;
        } finally {
            source.recycle();
        }
    }

    private List<StickerCandidate> generateStickerCandidatesBlocking(
            Bitmap source, StickerEngineConfig config, boolean detailed) throws Exception {
        final List<StickerCandidate> candidates = new ArrayList<>();
        if (usesX86EmulatorGpu()) {
            setSubjectSegmentationStatus(SEGMENTATION_STATUS_UNAVAILABLE, "x86_emulator_gpu");
            StickerCandidate local = generateHeuristicCandidate(source,
                    getString(R.string.sticker_label_fallback), "Heuristic");
            if (local != null) candidates.add(local);
            return candidates;
        }
        try {
            // 預留本機 TFLite 模型入口；若未來模型檔案存在，可在這裡接入。
            candidates.addAll(generateOptionalLocalModelCandidates(source, config));
        } catch (Exception ignored) {}

        List<Subject> subjects = Collections.emptyList();
        SubjectSegmenter segmenter = null;
        try {
            SubjectSegmenterOptions.Builder options = new SubjectSegmenterOptions.Builder()
                    .enableForegroundBitmap()
                    .enableForegroundConfidenceMask();
            if (detailed && config.maxCandidates > 2) {
                options.enableMultipleSubjects(new SubjectSegmenterOptions.SubjectResultOptions.Builder()
                        .enableSubjectBitmap().build());
            }
            segmenter = SubjectSegmentation.getClient(options.build());
            final SubjectSegmenter currentSegmenter = segmenter;
            final InputImage image = InputImage.fromBitmap(source, 0);
            final AtomicReference<List<Subject>> detectedSubjects = new AtomicReference<>(Collections.emptyList());
            final AtomicReference<Bitmap> foreground = new AtomicReference<>();
            final AtomicReference<FloatBuffer> confidenceMask = new AtomicReference<>();
            final AtomicReference<Exception> segmentationError = new AtomicReference<>();
            final CountDownLatch completion = new CountDownLatch(1);
            setSubjectSegmentationStatus(SEGMENTATION_STATUS_DOWNLOADING, "initializing");
            currentSegmenter.getInitTask()
                    .addOnSuccessListener(ignored -> {
                        setSubjectSegmentationStatus(SEGMENTATION_STATUS_READY, "ready");
                        currentSegmenter.process(image)
                                .addOnSuccessListener(segmentation -> {
                                    detectedSubjects.set(segmentation.getSubjects());
                                    foreground.set(segmentation.getForegroundBitmap());
                                    confidenceMask.set(segmentation.getForegroundConfidenceMask());
                                    completion.countDown();
                                })
                                .addOnFailureListener(error -> {
                                    segmentationError.set(error);
                                    completion.countDown();
                                });
                    })
                    .addOnFailureListener(e -> {
                        segmentationError.set(e);
                        completion.countDown();
                    });
            if (!completion.await(4, TimeUnit.MINUTES)) {
                throw new IOException("Subject segmentation timed out");
            }
            if (segmentationError.get() != null) {
                setSubjectSegmentationStatus(SEGMENTATION_STATUS_UNAVAILABLE,
                        segmentationError.get().getClass().getSimpleName());
            } else {
                subjects = detectedSubjects.get();
                candidates.addAll(generateMlKitCandidates(
                        source, foreground.get(), confidenceMask.get(), config));
            }
        } catch (Throwable mlInitError) {
            if (mlInitError instanceof InterruptedException) {
                Thread.currentThread().interrupt();
                throw (InterruptedException) mlInitError;
            }
            setSubjectSegmentationStatus(SEGMENTATION_STATUS_UNAVAILABLE, mlInitError.getClass().getSimpleName());
        } finally {
            if (segmenter != null) segmenter.close();
        }
        if (candidates.isEmpty()) {
            candidates.add(generateHeuristicCandidate(source,
                    getString(R.string.sticker_label_fallback), "Heuristic"));
        } else {
            candidates.add(generateHeuristicCandidate(source,
                    getString(R.string.sticker_label_extra_fallback), "Heuristic"));
        }
        List<Subject> individual = new ArrayList<>();
        if (subjects != null && subjects.size() > 1) {
            for (Subject subject : subjects) {
                if (subject.getBitmap() != null) individual.add(subject);
            }
            individual.sort((a, b) -> Long.compare((long) b.getWidth() * b.getHeight(),
                    (long) a.getWidth() * a.getHeight()));
        }
        int count = Math.min(individual.size(), config.maxCandidates - 1);
        List<StickerCandidate> result = deduplicateStickerCandidates(candidates,
                detailed ? config.maxCandidates - count : 1);
        for (int i = 0; i < count; i++) {
            Bitmap bitmap = individual.get(i).getBitmap();
            StickerCandidate candidate = new StickerCandidate();
            candidate.uri = saveStickerPng(bitmap, "cutout_");
            candidate.label = getString(R.string.sticker_label_subject, i + 1);
            candidate.engine = "ML Kit";
            candidate.score = Double.NaN;
            candidate.width = bitmap.getWidth();
            candidate.height = bitmap.getHeight();
            result.add(Math.min(i + 1, result.size()), candidate);
        }
        return result;
    }

    private List<StickerCandidate> generateOptionalLocalModelCandidates(Bitmap source, StickerEngineConfig config) {
        return new ArrayList<>();
    }

    private List<StickerCandidate> generateMlKitCandidates(Bitmap source, Bitmap foregroundBitmap, FloatBuffer confidenceMask, StickerEngineConfig config) throws Exception {
        int w = source.getWidth();
        int h = source.getHeight();
        int[] srcPixels = new int[w * h];
        source.getPixels(srcPixels, 0, w, 0, 0, w, h);
        final List<StickerCandidate> out = new ArrayList<>();
        final float[] thresholds = config.thresholds;
        final String[] labels = new String[]{
                getString(R.string.sticker_label_conservative),
                getString(R.string.sticker_label_balanced),
                getString(R.string.sticker_label_strong),
                getString(R.string.sticker_label_fine)
        };
        if (confidenceMask != null && confidenceMask.limit() >= w * h) {
            float[] maskValues = new float[w * h];
            confidenceMask.rewind();
            confidenceMask.get(maskValues);
            for (int i = 0; i < thresholds.length; i++) {
                boolean[] mask = new boolean[w * h];
                for (int p = 0; p < mask.length; p++) mask[p] = maskValues[p] >= thresholds[i];
                StickerCandidate candidate = buildMaskStickerCandidate(source, srcPixels, mask, labels[Math.round(i * (labels.length - 1f) / (thresholds.length - 1))], "MLKit " + thresholds[i]);
                if (candidate != null) out.add(candidate);
            }
            if (!out.isEmpty()) return out;
        }
        if (foregroundBitmap != null) {
            Bitmap scaledFg = foregroundBitmap;
            if (foregroundBitmap.getWidth() != w || foregroundBitmap.getHeight() != h) {
                scaledFg = Bitmap.createScaledBitmap(foregroundBitmap, w, h, true);
            }
            int[] fgPixels = new int[w * h];
            scaledFg.getPixels(fgPixels, 0, w, 0, 0, w, h);
            boolean[] mask = new boolean[w * h];
            for (int i = 0; i < mask.length; i++) mask[i] = Color.alpha(fgPixels[i]) > 32;
            StickerCandidate candidate = buildMaskStickerCandidate(source, srcPixels, mask, getString(R.string.sticker_label_balanced), "MLKit alpha");
            if (candidate != null) out.add(candidate);
            if (scaledFg != foregroundBitmap) scaledFg.recycle();
        }
        return out;
    }

    private StickerCandidate generateHeuristicCandidate(Bitmap source, String label, String engine) throws Exception {
        int w = source.getWidth();
        int h = source.getHeight();
        int[] pixels = new int[w * h];
        source.getPixels(pixels, 0, w, 0, 0, w, h);
        BorderStats stats = collectBorderStats(pixels, w, h);
        float[] gradient = sobelGradient(pixels, w, h);
        double threshold = clamp(46.0 + stats.stdDev * 0.85, 50.0, 112.0);
        boolean[] background = floodBackgroundMask(pixels, w, h, stats, gradient, threshold);
        boolean[] foreground = new boolean[w * h];
        for (int i = 0; i < foreground.length; i++) foreground[i] = !background[i] && Color.alpha(pixels[i]) > 8;
        return buildMaskStickerCandidate(source, pixels, foreground, label, engine);
    }

    private StickerCandidate buildMaskStickerCandidate(Bitmap source, int[] srcPixels, boolean[] mask, String label, String engine) throws Exception {
        int w = source.getWidth();
        int h = source.getHeight();
        boolean[] foreground = refineForegroundMask(mask, w, h);
        foreground = keepMeaningfulComponents(foreground, w, h);
        foreground = closeMask(foreground, w, h, 2);
        foreground = featherBoundary(foreground, w, h);
        double ratio = maskRatio(foreground);
        if (ratio < 0.018 || ratio > 0.96) return null;
        Bitmap sticker = renderStickerBitmap(srcPixels, foreground, w, h);
        Bitmap trimmed = trimTransparent(sticker, 4);
        String uri = saveStickerPng(trimmed, "cutout_");
        StickerCandidate candidate = new StickerCandidate();
        candidate.uri = uri;
        candidate.label = label;
        candidate.engine = engine;
        candidate.score = computeMaskScore(foreground, w, h, ratio);
        candidate.width = trimmed.getWidth();
        candidate.height = trimmed.getHeight();
        trimmed.recycle();
        return candidate;
    }

    private double computeMaskScore(boolean[] mask, int w, int h, double ratio) {
        double targetArea = 0.36;
        double areaScore = 1.0 - Math.min(1.0, Math.abs(ratio - targetArea) / targetArea);
        int edgeCount = 0;
        int fgCount = 0;
        int touching = 0;
        int centerCount = 0;
        int cx0 = w / 4, cx1 = (w * 3) / 4, cy0 = h / 4, cy1 = (h * 3) / 4;
        for (int y = 0; y < h; y++) {
            for (int x = 0; x < w; x++) {
                int idx = y * w + x;
                if (!mask[idx]) continue;
                fgCount++;
                if (x == 0 || y == 0 || x == w - 1 || y == h - 1) touching++;
                if (x >= cx0 && x <= cx1 && y >= cy0 && y <= cy1) centerCount++;
                if (hasBackgroundNeighbor(mask, w, h, x, y)) edgeCount++;
            }
        }
        double touchPenalty = fgCount == 0 ? 1.0 : Math.min(1.0, touching / (double)Math.max(1, fgCount) * 20.0);
        double centerScore = fgCount == 0 ? 0 : Math.min(1.0, centerCount / (double)Math.max(1, fgCount) * 2.4);
        double edgeScore = fgCount == 0 ? 0 : 1.0 - Math.min(1.0, edgeCount / (double)Math.max(1, fgCount) * 0.9);
        return clamp(areaScore * 0.42 + centerScore * 0.28 + edgeScore * 0.18 + (1.0 - touchPenalty) * 0.12, 0.0, 0.99);
    }

    private List<StickerCandidate> deduplicateStickerCandidates(List<StickerCandidate> candidates, int maxCandidates) {
        List<StickerCandidate> out = new ArrayList<>();
        candidates.removeAll(Collections.singleton(null));
        candidates.sort((a, b) -> Double.compare(b.score, a.score));
        for (StickerCandidate item : candidates) {
            if (item == null || item.uri == null || item.uri.trim().isEmpty()) continue;
            boolean duplicate = false;
            for (StickerCandidate kept : out) {
                if (Math.abs(kept.score - item.score) < 0.02 && Math.abs(kept.width - item.width) < 24 && Math.abs(kept.height - item.height) < 24) {
                    duplicate = true;
                    break;
                }
            }
            if (!duplicate && out.size() < maxCandidates) {
                out.add(item);
            } else {
                // These temporary candidates were never exposed to the picker.
                new File(Uri.parse(item.uri).getPath()).delete();
            }
        }
        return out;
    }

    private String buildStickerJson(String selectedUri, List<StickerCandidate> candidates) {
        SharedPreferences prefs = getSharedPreferences(SEGMENTATION_PREFS_NAME, Context.MODE_PRIVATE);
        String modelStatus = prefs.getString(SEGMENTATION_STATUS, SEGMENTATION_STATUS_UNAVAILABLE);
        StringBuilder sb = new StringBuilder();
        sb.append("{\"selectedUri\":\"").append(escape(selectedUri))
                .append("\",\"modelStatus\":\"").append(escape(modelStatus))
                .append("\",\"candidates\":[");
        for (int i = 0; i < candidates.size(); i++) {
            StickerCandidate c = candidates.get(i);
            if (i > 0) sb.append(',');
            sb.append("{\"uri\":\"").append(escape(c.uri)).append("\",")
                    .append("\"label\":\"").append(escape(c.label)).append("\",")
                    .append("\"engine\":\"").append(escape(c.engine)).append("\",")
                    .append("\"score\":").append(Double.isNaN(c.score) ? "null" : String.format(java.util.Locale.US, "%.4f", c.score)).append(',')
                    .append("\"width\":").append(c.width).append(',')
                    .append("\"height\":").append(c.height)
                    .append('}');
        }
        sb.append("]}");
        return sb.toString();
    }

    private String saveStickerPng(Bitmap cutout, String prefix) throws Exception {
        File dir = new File(getFilesDir(), "valora_media");
        if (!dir.exists()) dir.mkdirs();
        File file = File.createTempFile(prefix, ".png", dir);
        try (FileOutputStream out = new FileOutputStream(file)) {
            if (!cutout.compress(Bitmap.CompressFormat.PNG, 100, out)) {
                throw new IOException("Unable to encode sticker");
            }
        } catch (IOException error) {
            file.delete();
            throw error;
        }
        return "file://" + file.getAbsolutePath();
    }

    private Bitmap decodeScaledBitmap(Uri uri, int maxSide) throws Exception {
        InputStream boundsStream = getContentResolver().openInputStream(uri);
        if (boundsStream == null) return null;
        BitmapFactory.Options bounds = new BitmapFactory.Options();
        bounds.inJustDecodeBounds = true;
        BitmapFactory.decodeStream(boundsStream, null, bounds);
        boundsStream.close();
        int largest = Math.max(bounds.outWidth, bounds.outHeight);
        int sample = 1;
        while (largest / sample > maxSide) sample *= 2;
        BitmapFactory.Options opts = new BitmapFactory.Options();
        opts.inPreferredConfig = Bitmap.Config.ARGB_8888;
        opts.inSampleSize = Math.max(1, sample);
        InputStream in = getContentResolver().openInputStream(uri);
        Bitmap decoded = BitmapFactory.decodeStream(in, null, opts);
        if (in != null) in.close();
        return applyExifOrientation(uri, decoded);
    }

    private Bitmap applyExifOrientation(Uri uri, Bitmap decoded) {
        if (decoded == null || uri == null) return decoded;
        try (InputStream exifStream = getContentResolver().openInputStream(uri)) {
            if (exifStream == null) return decoded;
            int orientation = new ExifInterface(exifStream).getAttributeInt(
                    ExifInterface.TAG_ORIENTATION, ExifInterface.ORIENTATION_NORMAL);
            Matrix matrix = new Matrix();
            switch (orientation) {
                case ExifInterface.ORIENTATION_ROTATE_90:
                    matrix.postRotate(90);
                    break;
                case ExifInterface.ORIENTATION_ROTATE_180:
                    matrix.postRotate(180);
                    break;
                case ExifInterface.ORIENTATION_ROTATE_270:
                    matrix.postRotate(270);
                    break;
                case ExifInterface.ORIENTATION_FLIP_HORIZONTAL:
                    matrix.postScale(-1, 1);
                    break;
                case ExifInterface.ORIENTATION_FLIP_VERTICAL:
                    matrix.postScale(1, -1);
                    break;
                default:
                    return decoded;
            }
            Bitmap oriented = Bitmap.createBitmap(
                    decoded, 0, 0, decoded.getWidth(), decoded.getHeight(), matrix, true);
            if (oriented != decoded) decoded.recycle();
            return oriented;
        } catch (Exception ignored) {
            return decoded;
        }
    }

    private Bitmap createStickerFromMlKitResult(Bitmap source, Bitmap foregroundBitmap, FloatBuffer confidenceMask) {
        int w = source.getWidth();
        int h = source.getHeight();
        int[] srcPixels = new int[w * h];
        source.getPixels(srcPixels, 0, w, 0, 0, w, h);
        boolean[] foreground = new boolean[w * h];

        if (confidenceMask != null && confidenceMask.limit() >= w * h) {
            confidenceMask.rewind();
            for (int i = 0; i < foreground.length; i++) {
                float v = confidenceMask.get();
                foreground[i] = v >= 0.46f;
            }
        } else if (foregroundBitmap != null) {
            Bitmap scaledFg = foregroundBitmap;
            if (foregroundBitmap.getWidth() != w || foregroundBitmap.getHeight() != h) {
                scaledFg = Bitmap.createScaledBitmap(foregroundBitmap, w, h, true);
            }
            int[] fgPixels = new int[w * h];
            scaledFg.getPixels(fgPixels, 0, w, 0, 0, w, h);
            for (int i = 0; i < foreground.length; i++) foreground[i] = Color.alpha(fgPixels[i]) > 32;
            if (scaledFg != foregroundBitmap) scaledFg.recycle();
        } else {
            return createEdgeAwareStickerCutout(source);
        }

        foreground = refineForegroundMask(foreground, w, h);
        foreground = keepMeaningfulComponents(foreground, w, h);
        foreground = closeMask(foreground, w, h, 2);
        foreground = featherBoundary(foreground, w, h);
        double ratio = maskRatio(foreground);
        if (ratio < 0.018 || ratio > 0.96) return createEdgeAwareStickerCutout(source);
        Bitmap sticker = renderStickerBitmap(srcPixels, foreground, w, h);
        return trimTransparent(sticker, 4);
    }

    private Bitmap createEdgeAwareStickerCutout(Bitmap src) {
        int w = src.getWidth();
        int h = src.getHeight();
        int[] pixels = new int[w * h];
        src.getPixels(pixels, 0, w, 0, 0, w, h);

        BorderStats stats = collectBorderStats(pixels, w, h);
        float[] gradient = sobelGradient(pixels, w, h);
        double threshold = clamp(46.0 + stats.stdDev * 0.85, 50.0, 112.0);

        boolean[] background = floodBackgroundMask(pixels, w, h, stats, gradient, threshold);
        double fgRatio = foregroundRatio(background);
        if (fgRatio > 0.84) {
            background = floodBackgroundMask(pixels, w, h, stats, gradient, threshold * 1.28);
        } else if (fgRatio < 0.035) {
            background = floodBackgroundMask(pixels, w, h, stats, gradient, threshold * 0.82);
        }

        boolean[] foreground = new boolean[w * h];
        for (int i = 0; i < foreground.length; i++) {
            foreground[i] = !background[i] && Color.alpha(pixels[i]) > 8;
        }
        foreground = refineForegroundMask(foreground, w, h);
        foreground = keepMeaningfulComponents(foreground, w, h);
        foreground = closeMask(foreground, w, h, 1);
        double refinedRatio = maskRatio(foreground);
        if (refinedRatio < 0.018 || refinedRatio > 0.96) {
            foreground = fallbackForegroundMask(pixels, w, h, stats, threshold);
        }

        Bitmap sticker = renderStickerBitmap(pixels, foreground, w, h);
        return trimTransparent(sticker, 3);
    }

    private static final class BorderStats {
        int r;
        int g;
        int b;
        int luma;
        double stdDev;
    }

    private BorderStats collectBorderStats(int[] pixels, int w, int h) {
        int step = Math.max(1, Math.min(w, h) / 160);
        long r = 0, g = 0, b = 0, lum = 0, count = 0;
        for (int x = 0; x < w; x += step) {
            int c1 = pixels[x];
            int c2 = pixels[(h - 1) * w + x];
            r += Color.red(c1) + Color.red(c2);
            g += Color.green(c1) + Color.green(c2);
            b += Color.blue(c1) + Color.blue(c2);
            lum += luma(c1) + luma(c2);
            count += 2;
        }
        for (int y = 0; y < h; y += step) {
            int c1 = pixels[y * w];
            int c2 = pixels[y * w + (w - 1)];
            r += Color.red(c1) + Color.red(c2);
            g += Color.green(c1) + Color.green(c2);
            b += Color.blue(c1) + Color.blue(c2);
            lum += luma(c1) + luma(c2);
            count += 2;
        }
        BorderStats stats = new BorderStats();
        if (count <= 0) {
            stats.r = 255; stats.g = 255; stats.b = 255; stats.luma = 255; stats.stdDev = 18.0;
            return stats;
        }
        stats.r = (int)(r / count);
        stats.g = (int)(g / count);
        stats.b = (int)(b / count);
        stats.luma = (int)(lum / count);

        double variance = 0.0;
        long varianceCount = 0;
        for (int x = 0; x < w; x += step) {
            variance += sq(colorDistance(pixels[x], stats));
            variance += sq(colorDistance(pixels[(h - 1) * w + x], stats));
            varianceCount += 2;
        }
        for (int y = 0; y < h; y += step) {
            variance += sq(colorDistance(pixels[y * w], stats));
            variance += sq(colorDistance(pixels[y * w + (w - 1)], stats));
            varianceCount += 2;
        }
        stats.stdDev = Math.sqrt(variance / Math.max(1, varianceCount));
        return stats;
    }

    private float[] sobelGradient(int[] pixels, int w, int h) {
        int[] gray = new int[w * h];
        for (int i = 0; i < pixels.length; i++) gray[i] = luma(pixels[i]);
        float[] grad = new float[w * h];
        for (int y = 1; y < h - 1; y++) {
            int row = y * w;
            for (int x = 1; x < w - 1; x++) {
                int idx = row + x;
                int gx = -gray[idx - w - 1] + gray[idx - w + 1]
                        - 2 * gray[idx - 1] + 2 * gray[idx + 1]
                        - gray[idx + w - 1] + gray[idx + w + 1];
                int gy = -gray[idx - w - 1] - 2 * gray[idx - w] - gray[idx - w + 1]
                        + gray[idx + w - 1] + 2 * gray[idx + w] + gray[idx + w + 1];
                grad[idx] = (float)Math.min(255.0, Math.sqrt(gx * gx + gy * gy) / 4.0);
            }
        }
        return grad;
    }

    private boolean[] floodBackgroundMask(int[] pixels, int w, int h, BorderStats stats, float[] gradient, double threshold) {
        int n = w * h;
        boolean[] bg = new boolean[n];
        int[] queue = new int[n];
        int head = 0;
        int tail = 0;
        for (int x = 0; x < w; x++) {
            tail = enqueueIfBackground(0 * w + x, pixels, bg, queue, tail, stats, gradient, threshold * 1.18);
            tail = enqueueIfBackground((h - 1) * w + x, pixels, bg, queue, tail, stats, gradient, threshold * 1.18);
        }
        for (int y = 0; y < h; y++) {
            tail = enqueueIfBackground(y * w, pixels, bg, queue, tail, stats, gradient, threshold * 1.18);
            tail = enqueueIfBackground(y * w + (w - 1), pixels, bg, queue, tail, stats, gradient, threshold * 1.18);
        }
        while (head < tail) {
            int idx = queue[head++];
            int x = idx % w;
            int y = idx / w;
            if (x > 0) tail = enqueueIfBackground(idx - 1, pixels, bg, queue, tail, stats, gradient, threshold);
            if (x < w - 1) tail = enqueueIfBackground(idx + 1, pixels, bg, queue, tail, stats, gradient, threshold);
            if (y > 0) tail = enqueueIfBackground(idx - w, pixels, bg, queue, tail, stats, gradient, threshold);
            if (y < h - 1) tail = enqueueIfBackground(idx + w, pixels, bg, queue, tail, stats, gradient, threshold);
        }
        return bg;
    }

    private int enqueueIfBackground(int idx, int[] pixels, boolean[] bg, int[] queue, int tail, BorderStats stats, float[] gradient, double threshold) {
        if (idx < 0 || idx >= pixels.length || bg[idx]) return tail;
        if (isEdgeAwareBackground(pixels[idx], stats, gradient[idx], threshold)) {
            bg[idx] = true;
            if (tail < queue.length) queue[tail++] = idx;
        }
        return tail;
    }

    private boolean isEdgeAwareBackground(int color, BorderStats stats, float gradient, double threshold) {
        if (Color.alpha(color) < 12) return true;
        double colorDist = colorDistance(color, stats);
        int lum = luma(color);
        double lumaDist = Math.abs(lum - stats.luma) * 0.62;
        double edgePenalty = Math.max(0.0, gradient - 18.0) * 0.55;
        double score = colorDist * 0.76 + lumaDist + edgePenalty;
        return score < threshold;
    }


    private boolean[] fallbackForegroundMask(int[] pixels, int w, int h, BorderStats stats, double threshold) {
        boolean[] fg = new boolean[w * h];
        double keepThreshold = Math.max(62.0, threshold * 1.10);
        for (int i = 0; i < pixels.length; i++) {
            int c = pixels[i];
            double dist = colorDistance(c, stats) + Math.abs(luma(c) - stats.luma) * 0.35;
            fg[i] = Color.alpha(c) > 8 && dist > keepThreshold;
        }
        fg = refineForegroundMask(fg, w, h);
        fg = keepMeaningfulComponents(fg, w, h);
        return closeMask(fg, w, h, 1);
    }

    private double maskRatio(boolean[] mask) {
        int count = 0;
        for (boolean v : mask) if (v) count++;
        return count / (double)Math.max(1, mask.length);
    }

    private boolean[] refineForegroundMask(boolean[] fg, int w, int h) {
        boolean[] current = Arrays.copyOf(fg, fg.length);
        for (int pass = 0; pass < 2; pass++) {
            boolean[] next = Arrays.copyOf(current, current.length);
            for (int y = 1; y < h - 1; y++) {
                for (int x = 1; x < w - 1; x++) {
                    int idx = y * w + x;
                    int count = foregroundNeighborCount(current, w, x, y);
                    if (current[idx] && count <= 1) next[idx] = false;
                    if (!current[idx] && count >= 7) next[idx] = true;
                }
            }
            current = next;
        }
        return current;
    }


    private boolean[] keepMeaningfulComponents(boolean[] fg, int w, int h) {
        int n = w * h;
        int[] labels = new int[n];
        int[] queue = new int[n];
        int label = 0;
        int bestLabel = 0;
        double bestScore = -1;
        int centerX = w / 2;
        int centerY = h / 2;
        int minArea = Math.max(18, n / 1800);
        int[] areas = new int[Math.max(64, n / 64)];

        for (int i = 0; i < n; i++) {
            if (!fg[i] || labels[i] != 0) continue;
            label++;
            if (label >= areas.length) areas = Arrays.copyOf(areas, areas.length * 2);
            int head = 0, tail = 0;
            queue[tail++] = i;
            labels[i] = label;
            int area = 0;
            long sx = 0, sy = 0;
            while (head < tail) {
                int idx = queue[head++];
                area++;
                int x = idx % w;
                int y = idx / w;
                sx += x;
                sy += y;
                if (x > 0) tail = enqueueComponent(idx - 1, label, fg, labels, queue, tail);
                if (x < w - 1) tail = enqueueComponent(idx + 1, label, fg, labels, queue, tail);
                if (y > 0) tail = enqueueComponent(idx - w, label, fg, labels, queue, tail);
                if (y < h - 1) tail = enqueueComponent(idx + w, label, fg, labels, queue, tail);
            }
            areas[label] = area;
            double cx = sx / (double)Math.max(1, area);
            double cy = sy / (double)Math.max(1, area);
            double centerDistance = Math.hypot((cx - centerX) / Math.max(1.0, w), (cy - centerY) / Math.max(1.0, h));
            double score = area * (1.0 - Math.min(0.82, centerDistance));
            if (area >= minArea && score > bestScore) {
                bestScore = score;
                bestLabel = label;
            }
        }

        if (bestLabel == 0) return fg;
        boolean[] out = new boolean[n];
        int bestArea = areas[bestLabel];
        for (int i = 0; i < n; i++) {
            int lab = labels[i];
            if (lab == bestLabel || (lab > 0 && areas[lab] >= bestArea * 0.16 && areas[lab] >= minArea * 3)) {
                out[i] = true;
            }
        }
        return out;
    }

    private int enqueueComponent(int idx, int label, boolean[] fg, int[] labels, int[] queue, int tail) {
        if (idx < 0 || idx >= fg.length || !fg[idx] || labels[idx] != 0) return tail;
        labels[idx] = label;
        if (tail < queue.length) queue[tail++] = idx;
        return tail;
    }

    private boolean[] closeMask(boolean[] fg, int w, int h, int radius) {
        boolean[] dilated = Arrays.copyOf(fg, fg.length);
        for (int y = 0; y < h; y++) {
            for (int x = 0; x < w; x++) {
                int idx = y * w + x;
                if (fg[idx]) continue;
                boolean near = false;
                for (int yy = Math.max(0, y - radius); yy <= Math.min(h - 1, y + radius) && !near; yy++) {
                    for (int xx = Math.max(0, x - radius); xx <= Math.min(w - 1, x + radius); xx++) {
                        if (fg[yy * w + xx]) { near = true; break; }
                    }
                }
                if (near) dilated[idx] = true;
            }
        }
        boolean[] eroded = Arrays.copyOf(dilated, dilated.length);
        for (int y = 0; y < h; y++) {
            for (int x = 0; x < w; x++) {
                int idx = y * w + x;
                if (!dilated[idx]) continue;
                boolean all = true;
                for (int yy = Math.max(0, y - radius); yy <= Math.min(h - 1, y + radius) && all; yy++) {
                    for (int xx = Math.max(0, x - radius); xx <= Math.min(w - 1, x + radius); xx++) {
                        if (!dilated[yy * w + xx]) { all = false; break; }
                    }
                }
                eroded[idx] = all;
            }
        }
        return eroded;
    }

    private boolean[] featherBoundary(boolean[] fg, int w, int h) {
        // 這裡仍返回布林 mask，真正的半透明邊緣在 renderStickerBitmap 中根據鄰域動態減淡。
        // 單獨保留這個函式是為了後續如果要接入 TFLite alpha matting，可以只替換這裡。
        return fg;
    }

    private int foregroundNeighborCount(boolean[] fg, int w, int x, int y) {
        int count = 0;
        int base = y * w + x;
        if (fg[base - w - 1]) count++;
        if (fg[base - w]) count++;
        if (fg[base - w + 1]) count++;
        if (fg[base - 1]) count++;
        if (fg[base + 1]) count++;
        if (fg[base + w - 1]) count++;
        if (fg[base + w]) count++;
        if (fg[base + w + 1]) count++;
        return count;
    }

    private Bitmap renderStickerBitmap(int[] pixels, boolean[] fg, int w, int h) {
        int stroke = Math.max(10, Math.min(24, Math.min(w, h) / 54));
        int padding = stroke * 3;
        int ow = w + padding * 2;
        int oh = h + padding * 2;

        Bitmap foreground = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888);
        Bitmap maskWhite = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888);
        Bitmap maskBlue = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888);
        int[] fgPixels = new int[w * h];
        int[] whitePixels = new int[w * h];
        int[] bluePixels = new int[w * h];
        for (int y = 0; y < h; y++) {
            for (int x = 0; x < w; x++) {
                int idx = y * w + x;
                if (!fg[idx]) continue;
                int a = hasBackgroundNeighbor(fg, w, h, x, y) ? 236 : 255;
                int c = pixels[idx];
                fgPixels[idx] = Color.argb(Math.min(a, Color.alpha(c)), Color.red(c), Color.green(c), Color.blue(c));
                whitePixels[idx] = Color.argb(255, 255, 255, 255);
                bluePixels[idx] = Color.argb(86, 124, 198, 242);
            }
        }
        foreground.setPixels(fgPixels, 0, w, 0, 0, w, h);
        maskWhite.setPixels(whitePixels, 0, w, 0, 0, w, h);
        maskBlue.setPixels(bluePixels, 0, w, 0, 0, w, h);

        Bitmap out = Bitmap.createBitmap(ow, oh, Bitmap.Config.ARGB_8888);
        Canvas canvas = new Canvas(out);

        Paint shadowPaint = new Paint(Paint.ANTI_ALIAS_FLAG | Paint.FILTER_BITMAP_FLAG);
        shadowPaint.setMaskFilter(new BlurMaskFilter(stroke * 1.35f, BlurMaskFilter.Blur.NORMAL));
        canvas.drawBitmap(maskBlue, padding, padding + stroke / 3f, shadowPaint);

        Paint outlinePaint = new Paint(Paint.ANTI_ALIAS_FLAG | Paint.FILTER_BITMAP_FLAG);
        for (int dy = -stroke; dy <= stroke; dy += Math.max(1, stroke / 5)) {
            for (int dx = -stroke; dx <= stroke; dx += Math.max(1, stroke / 5)) {
                if (dx * dx + dy * dy <= stroke * stroke) {
                    canvas.drawBitmap(maskWhite, padding + dx, padding + dy, outlinePaint);
                }
            }
        }

        Paint foregroundPaint = new Paint(Paint.ANTI_ALIAS_FLAG | Paint.FILTER_BITMAP_FLAG);
        canvas.drawBitmap(foreground, padding, padding, foregroundPaint);
        foreground.recycle();
        maskWhite.recycle();
        maskBlue.recycle();
        return out;
    }

    private boolean hasBackgroundNeighbor(boolean[] fg, int w, int h, int x, int y) {
        for (int yy = Math.max(0, y - 1); yy <= Math.min(h - 1, y + 1); yy++) {
            for (int xx = Math.max(0, x - 1); xx <= Math.min(w - 1, x + 1); xx++) {
                if (!fg[yy * w + xx]) return true;
            }
        }
        return false;
    }

    private double foregroundRatio(boolean[] background) {
        int fg = 0;
        for (boolean isBg : background) if (!isBg) fg++;
        return fg / (double)Math.max(1, background.length);
    }

    private double colorDistance(int color, BorderStats stats) {
        int dr = Color.red(color) - stats.r;
        int dg = Color.green(color) - stats.g;
        int db = Color.blue(color) - stats.b;
        return Math.sqrt(dr * dr * 0.85 + dg * dg * 1.05 + db * db * 1.10);
    }

    private static int luma(int color) {
        return (int)(Color.red(color) * 0.299 + Color.green(color) * 0.587 + Color.blue(color) * 0.114);
    }

    private static double sq(double value) {
        return value * value;
    }

    private static double clamp(double value, double min, double max) {
        return Math.max(min, Math.min(max, value));
    }

    private Bitmap trimTransparent(Bitmap src, int padding) {
        int w = src.getWidth();
        int h = src.getHeight();
        int left = w, top = h, right = 0, bottom = 0;
        int[] pixels = new int[w * h];
        src.getPixels(pixels, 0, w, 0, 0, w, h);
        for (int y = 0; y < h; y++) {
            for (int x = 0; x < w; x++) {
                if (Color.alpha(pixels[y * w + x]) > 8) {
                    if (x < left) left = x;
                    if (x > right) right = x;
                    if (y < top) top = y;
                    if (y > bottom) bottom = y;
                }
            }
        }
        if (right <= left || bottom <= top) return src;
        left = Math.max(0, left - padding);
        top = Math.max(0, top - padding);
        right = Math.min(w - 1, right + padding);
        bottom = Math.min(h - 1, bottom + padding);
        Bitmap cropped = Bitmap.createBitmap(src, left, top, right - left + 1, bottom - top + 1);
        if (cropped != src) src.recycle();
        return cropped;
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
        Object rawPaths = args.get("mediaPaths");
        final List<String> mediaPaths = new ArrayList<>();
        if (rawPaths instanceof List) {
            for (Object item : (List<?>) rawPaths) {
                if (item != null && item.toString().trim().length() > 0) mediaPaths.add(item.toString());
            }
        }
        submitBackground("archive_export", backgroundExecutor, () -> {
            String json = redactCredentialFields(rawJson);
            if (storeDb != null && json.trim().length() > 0) {
                // Keep the export snapshot ordered after any pending Flutter write.
                databaseExecutor.submit(() -> {
                    storeDb.saveJson(json);
                    storeDb.markValidated(json);
                    return true;
                }).get(4, TimeUnit.MINUTES);
            }
            File shareDir = new File(getCacheDir(), "share");
            if (!shareDir.exists() && !shareDir.mkdirs()) {
                throw new IOException("Could not create archive share directory");
            }
            File zip = new File(shareDir, fileName.endsWith(".zip") ? fileName : fileName + ".zip");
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
                try {
                    shareText(payload.title,
                            getString(R.string.archive_share_failed, error.getMessage())
                                    + "\n\n" + payload.markdown);
                    result.success(true);
                } catch (Exception shareError) {
                    result.error("archive_export_error", shareError.getMessage(), null);
                }
            }
        });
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
        if (file == null || !file.exists() || !file.isFile()) return;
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
            if (!file.exists() || !file.isFile()) continue;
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

    private boolean isLocalMediaReference(String value) {
        return value != null && (value.startsWith("file://") || value.startsWith("/"));
    }

    private void validateArchiveMediaReferences(Object value, File stageDir) throws Exception {
        if (value instanceof JSONObject) {
            final JSONObject object = (JSONObject) value;
            final Iterator<String> keys = object.keys();
            while (keys.hasNext()) {
                final String key = keys.next();
                final Object child = object.opt(key);
                if (("iconValue".equalsIgnoreCase(key) || "emoji".equalsIgnoreCase(key)) && child instanceof String && isLocalMediaReference((String) child)) {
                    final String rawPath = ((String) child).startsWith("file://")
                            ? Uri.parse((String) child).getPath()
                            : (String) child;
                    final File media = new File(rawPath).getCanonicalFile();
                    final File stageMedia = canonicalChild(stageDir, "media");
                    final String stagePath = stageMedia.getPath();
                    if (!media.getPath().startsWith(stagePath + File.separator) || !media.isFile()) {
                        throw new IOException("Archive references missing media");
                    }
                }
                validateArchiveMediaReferences(child, stageDir);
            }
        } else if (value instanceof JSONArray) {
            final JSONArray array = (JSONArray) value;
            for (int i = 0; i < array.length(); i++) validateArchiveMediaReferences(array.opt(i), stageDir);
        }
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
                    mediaEntryMap.put(entryName, stagedUri);
                    mediaEntryMap.put(rawName, stagedUri);
                    mediaMap.put(safeOriginalName, stagedUri);
                    mediaMap.put(rawName, stagedUri);
                    mediaMap.put(rawName.replaceFirst("^\\d{3}_", ""), stagedUri);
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
            applyMediaManifest(mediaManifest, mediaEntryMap, mediaMap);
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
            return "{\"ok\":false,\"message\":\"" + escape(e.getMessage()) + "\"}";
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
            if (!mediaDir.exists() && !mediaDir.mkdirs()) throw new IOException("Could not create media directory");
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
                    final String cleanName = originalName.replaceAll("[^a-zA-Z0-9._-]", "_");
                    final String prefix = "restored_" + System.currentTimeMillis() + "_" + index + "_";
                    final File target = canonicalChild(mediaDir, prefix + (cleanName.trim().isEmpty() ? "media_" + index : cleanName));
                    moveArchiveFile(staged, target);
                    movedFiles.add(target);
                    replacements.put(fileUri(staged), fileUri(target));
                    rollbackPaths.append(target.getCanonicalPath()).append('\n');
                    index++;
                    reportProgress(index, media.length(), "archive commit media");
                }
            }
            String rewrittenJson = payload;
            final List<Map.Entry<String, String>> entries = new ArrayList<>(replacements.entrySet());
            Collections.sort(entries, (a, b) -> Integer.compare(b.getKey().length(), a.getKey().length()));
            for (Map.Entry<String, String> item : entries) rewrittenJson = rewrittenJson.replace(item.getKey(), item.getValue());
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
            return "{\"ok\":false,\"message\":\"" + escape(e.getMessage()) + "\"}";
        }
    }

    private void validateCommittedMediaReferences(Object value, File mediaDir) throws Exception {
        if (value instanceof JSONObject) {
            final JSONObject object = (JSONObject) value;
            final Iterator<String> keys = object.keys();
            while (keys.hasNext()) {
                final String key = keys.next();
                final Object child = object.opt(key);
                if (("iconValue".equalsIgnoreCase(key) || "emoji".equalsIgnoreCase(key)) && child instanceof String && isLocalMediaReference((String) child)) {
                    final String rawPath = ((String) child).startsWith("file://")
                            ? Uri.parse((String) child).getPath()
                            : (String) child;
                    final File media = new File(rawPath).getCanonicalFile();
                    final String root = mediaDir.getCanonicalPath();
                    if (!media.getPath().startsWith(root + File.separator) || !media.isFile()) {
                        throw new IOException("Committed archive references missing media");
                    }
                }
                validateCommittedMediaReferences(child, mediaDir);
            }
        } else if (value instanceof JSONArray) {
            final JSONArray array = (JSONArray) value;
            for (int i = 0; i < array.length(); i++) validateCommittedMediaReferences(array.opt(i), mediaDir);
        }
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

    private void applyMediaManifest(String manifest, Map<String, String> mediaEntryMap, Map<String, String> mediaMap) {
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
                mediaMap.put(originalPath, restored);
                mediaMap.put("file://" + originalPath, restored);
            }
            if (originalUri != null && originalUri.length() > 0) mediaMap.put(originalUri, restored);
            if (originalName != null && originalName.length() > 0) mediaMap.put(originalName, restored);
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


    private String rewriteArchiveMediaPaths(String json, Map<String, String> mediaMap) {
        if (json == null || json.length() == 0 || mediaMap == null || mediaMap.isEmpty()) return json == null ? "" : json;
        String result = json;
        // 1. 先做精確替換：v50 的 media_manifest.tsv 會提供舊裝置完整 file:// 路徑和絕對路徑。
        List<Map.Entry<String, String>> entries = new ArrayList<>(mediaMap.entrySet());
        Collections.sort(entries, (a, b) -> Integer.compare(b.getKey() == null ? 0 : b.getKey().length(), a.getKey() == null ? 0 : a.getKey().length()));
        for (Map.Entry<String, String> item : entries) {
            String key = item.getKey();
            String restored = item.getValue();
            if (key == null || key.trim().length() == 0 || restored == null || restored.trim().length() == 0) continue;
            try {
                result = result.replace(key, restored);
            } catch (Exception ignored) {}
        }
        // 2. 再做舊版 ZIP 相容：v49 沒有 manifest，只能透過檔名盡量匹配舊絕對路徑。
        for (Map.Entry<String, String> item : entries) {
            String fileName = item.getKey();
            String restored = item.getValue();
            if (fileName == null || fileName.trim().length() == 0 || restored == null) continue;
            if (fileName.contains("/") || fileName.contains("\\")) continue;
            String pattern = "(file://)?/[^\\\"\\\\]*" + Pattern.quote(fileName);
            try {
                result = result.replaceAll(pattern, Matcher.quoteReplacement(restored));
            } catch (Exception ignored) {}
        }
        return result;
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
            editor.putString("averageDailyCost", String.format(java.util.Locale.US, "%.2f", doubleArg(args.get("averageDailyCost"), 0)));
        }
        if (refreshTotal || refreshMini) {
            editor.putString("totalAssetValue", String.format(java.util.Locale.US, "%.2f", doubleArg(args.get("totalAssetValue"), 0)));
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
}
