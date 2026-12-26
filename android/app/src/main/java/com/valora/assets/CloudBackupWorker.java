package com.valora.assets;

import android.content.Context;
import android.util.Base64;

import androidx.annotation.NonNull;
import androidx.work.BackoffPolicy;
import androidx.work.Constraints;
import androidx.work.Data;
import androidx.work.ExistingWorkPolicy;
import androidx.work.NetworkType;
import androidx.work.OneTimeWorkRequest;
import androidx.work.WorkManager;
import androidx.work.WorkInfo;
import androidx.work.WorkQuery;
import androidx.work.Worker;
import androidx.work.WorkerParameters;

import org.json.JSONArray;
import org.json.JSONException;
import org.json.JSONObject;

import java.io.ByteArrayOutputStream;
import java.io.IOException;
import java.io.InputStream;
import java.io.OutputStream;
import java.net.HttpURLConnection;
import java.net.URI;
import java.net.URL;
import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.text.SimpleDateFormat;
import java.util.Date;
import java.util.Arrays;
import java.util.Collections;
import java.util.HashMap;
import java.util.Iterator;
import java.util.Locale;
import java.util.Map;
import java.util.TimeZone;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import java.util.concurrent.Future;
import java.util.concurrent.TimeUnit;
import java.util.concurrent.locks.ReentrantLock;

/**
 * Performs the automatic backup away from the Flutter UI isolate.
 *
 * The request is deliberately unique and conditional. A background retry may
 * wait for the network, but it never turns a stale ETag into an unconditional
 * overwrite.
 */
public final class CloudBackupWorker extends Worker {
    private static final String UNIQUE_WORK_NAME = "valora-cloud-backup";
    private static final int MAX_PAYLOAD_BYTES = 10 * 1024 * 1024;
    private static final int CONNECT_TIMEOUT_MILLIS = 16000;
    private static final int READ_TIMEOUT_MILLIS = 28000;
    private static final Object ENQUEUE_LOCK = new Object();
    private static final ReentrantLock UPLOAD_LOCK = new ReentrantLock();
    private static final ExecutorService ENQUEUE_EXECUTOR = Executors.newSingleThreadExecutor(runnable -> {
        Thread thread = new Thread(runnable, "valora-backup-enqueue");
        thread.setDaemon(true);
        return thread;
    });
    private String statusProvider;
    private String statusServerUrl;
    private String statusRemotePath;
    private String statusBinding;
    private String statusToken;

    public CloudBackupWorker(@NonNull Context context, @NonNull WorkerParameters params) {
        super(context, params);
    }

    public static Future<?> enqueueAsync(Context context) {
        Context application = context.getApplicationContext();
        return ENQUEUE_EXECUTOR.submit(() -> {
            enqueue(application);
            return null;
        });
    }

    private static void enqueue(Context context) throws Exception {
        Constraints constraints = new Constraints.Builder()
                .setRequiredNetworkType(NetworkType.CONNECTED)
                .build();
        OneTimeWorkRequest request = new OneTimeWorkRequest.Builder(CloudBackupWorker.class)
                .setConstraints(constraints)
                .setBackoffCriteria(BackoffPolicy.EXPONENTIAL, 30, TimeUnit.SECONDS)
                .build();
        WorkManager manager = WorkManager.getInstance(context.getApplicationContext());
        synchronized (ENQUEUE_LOCK) {
            boolean guarded = UPLOAD_LOCK.tryLock();
            try {
                ExistingWorkPolicy policy = ExistingWorkPolicy.APPEND_OR_REPLACE;
                try {
                    WorkQuery query = WorkQuery.Builder.fromStates(Arrays.asList(
                                    WorkInfo.State.RUNNING, WorkInfo.State.ENQUEUED,
                                    WorkInfo.State.BLOCKED))
                            .addUniqueWorkNames(Collections.singletonList(UNIQUE_WORK_NAME))
                            .build();
                    boolean running = false;
                    int waiting = 0;
                    for (WorkInfo info : manager.getWorkInfos(query).get(10, TimeUnit.SECONDS)) {
                        if (info.getState() == WorkInfo.State.RUNNING) running = true;
                        else waiting++;
                    }
                    policy = enqueuePolicy(running, waiting, guarded);
                } catch (InterruptedException interrupted) {
                    Thread.currentThread().interrupt();
                    throw interrupted;
                } catch (Exception unavailable) {
                    // Never drop a save if the existing work cannot be inspected.
                }
                manager.enqueueUniqueWork(UNIQUE_WORK_NAME, policy, request)
                        .getResult().get(10, TimeUnit.SECONDS);
            } finally {
                if (guarded) UPLOAD_LOCK.unlock();
            }
        }
    }

    static ExistingWorkPolicy enqueuePolicy(boolean running, int waiting, boolean guarded) {
        if (running) {
            // A waiting successor reads the latest snapshot after this save.
            return waiting > 0 ? ExistingWorkPolicy.KEEP : ExistingWorkPolicy.APPEND_OR_REPLACE;
        }
        // A worker can be finishing while its WorkManager state changes. Only
        // replace idle work when the upload lock confirms no upload is active.
        if (!guarded) return ExistingWorkPolicy.APPEND_OR_REPLACE;
        return waiting > 1 ? ExistingWorkPolicy.REPLACE : ExistingWorkPolicy.KEEP;
    }

    @NonNull
    @Override
    public Result doWork() {
        try {
            UPLOAD_LOCK.lockInterruptibly();
        } catch (InterruptedException interrupted) {
            Thread.currentThread().interrupt();
            return Result.failure();
        }
        try {
            if (isStopped()) return Result.failure();
            return runBackup();
        } finally {
            UPLOAD_LOCK.unlock();
        }
    }

    private Result runBackup() {
        try {
            Result result = uploadLatestSnapshot();
            if (result instanceof Result.Success) finishStatus("");
            else if (result instanceof Result.Retry) finishStatus("retrying");
            return result;
        } catch (ConflictException e) {
            finishStatus("conflict");
            return handledFailureResult("conflict");
        } catch (WorkerFailureException e) {
            finishStatus("failed");
            return handledFailureResult("failed");
        } catch (IOException e) {
            if (isStopped()) return Result.failure();
            finishStatus("retrying");
            return Result.retry();
        } catch (Exception e) {
            finishStatus("failed");
            return handledFailureResult("failed");
        }
    }

    static Result handledFailureResult(String state) {
        // A terminal business error is recorded separately for the UI. Complete
        // this work item so already-queued later saves can try their own snapshot.
        return Result.success(new Data.Builder().putString("outcome", state).build());
    }

    private void finishStatus(String state) {
        if (statusToken == null) return;
        try {
            CloudBackupStatus.finish(getApplicationContext(), statusProvider, statusServerUrl,
                    statusRemotePath, statusBinding, statusToken, state);
        } catch (Exception ignored) {
            // A status write must not undo or repeat an already completed upload.
        }
    }

    private Result uploadLatestSnapshot() throws Exception {
        MainActivity.LocalStoreDb database = new MainActivity.LocalStoreDb(getApplicationContext());
        MainActivity.LocalStoreDb.CloudSnapshot snapshot;
        try {
            snapshot = database.loadCloudSnapshot();
        } finally {
            database.close();
        }
        String json = snapshot.json;
        if (json == null || json.trim().isEmpty()) return Result.success();
        // A concurrent save may be between its write and read-back validation.
        // Wait for the verified revision instead of uploading an unverified one.
        if (!json.equals(snapshot.validatedJson)) return Result.retry();

        JSONObject root = new JSONObject(json);
        JSONObject settings = root.optJSONObject("settings");
        JSONObject cloud = settings == null ? null : settings.optJSONObject("cloudSync");
        if (cloud == null) return Result.success();
        String provider = cloud.optString("provider", "off");
        String serverUrl = cloud.optString("serverUrl", "").trim();
        String remotePath = cloud.optString("remotePath", "").trim();
        if (!cloud.optBoolean("autoUploadOnSave", false)
                || "off".equals(provider) || "manualFile".equals(provider)
                || serverUrl.isEmpty() || remotePath.isEmpty()) {
            return Result.success();
        }

        statusProvider = provider;
        statusServerUrl = serverUrl;
        statusRemotePath = remotePath;
        statusBinding = clean(cloud.optString("credentialBinding", null));
        try {
            statusToken = CloudBackupStatus.begin(getApplicationContext(), provider, serverUrl,
                    remotePath, statusBinding);
        } catch (Exception ignored) {
            // Backup remains usable even if the optional status cache fails.
        }

        if (hasUnsafeSnapshots(root, 0)) {
            throw new WorkerFailureException("A damaged snapshot cannot be safely backed up");
        }
        if (hasCredentialKeys(cloud) || hasCredentialKeys(root.optJSONObject("cloudSync"))) {
            throw new WorkerFailureException("Legacy cloud credentials must be migrated before backup");
        }

        URL url = buildUrl(serverUrl, remotePath);
        Map<String, Object> credentials = MainActivity.loadSecureCredentials(getApplicationContext());
        String username = credentials.get("username") == null
                ? "" : credentials.get("username").toString();
        String password = credentials.get("password") == null
                ? "" : credentials.get("password").toString();
        String binding = credentials.get("binding") == null
                ? null : credentials.get("binding").toString();
        if (!credentialsMatch(cloud.optBoolean("credentialsStored", false),
                clean(cloud.optString("credentialBinding", null)),
                !username.trim().isEmpty() || !password.isEmpty(), clean(binding))) {
            // A configuration change may have updated the secure vault but not
            // the database yet (or vice versa). Never use that mixed pair.
            throw new WorkerFailureException("Cloud credentials do not match the saved configuration");
        }
        CloudSyncMetadata.Snapshot savedMetadata = CloudSyncMetadata.readSnapshot(
                getApplicationContext(), provider, serverUrl, remotePath, username);
        // Older installations may still have their only cursor in the saved
        // app JSON. Use that cursor when the shared metadata has no field yet.
        savedMetadata = new CloudSyncMetadata.Snapshot(savedMetadata.metadata,
                savedMetadata.clearRevision, new JSONObject(cloud.toString()));
        CloudSyncMetadata.apply(cloud, savedMetadata.metadata);
        String cloudJson = cloudPayload(root, snapshot.cloudJson);
        JSONObject backup = new JSONObject(cloudJson);
        JSONObject backupSettings = backup.optJSONObject("settings");
        if (hasUnsafeSnapshots(backup, 0) || hasCredentialKeys(backup.optJSONObject("cloudSync"))
                || (backupSettings != null && hasCredentialKeys(backupSettings.optJSONObject("cloudSync")))) {
            throw new WorkerFailureException("Cloud backup contains unmigrated credentials");
        }
        byte[] payload = cloudJson.getBytes(StandardCharsets.UTF_8);
        if (payload.length > MAX_PAYLOAD_BYTES) {
            throw new WorkerFailureException("Cloud payload exceeds the 10 MB limit");
        }
        String contentHash = sha256(payload);
        String knownHash = clean(cloud.optString("remoteContentHash", null));
        String knownEtag = clean(cloud.optString("remoteEtag", null));

        Response head = request("HEAD", url, username, password, null, null);
        boolean exists = head.statusCode >= 200 && head.statusCode < 400;
        if (canSkipUpload(contentHash, knownHash, knownEtag, head.statusCode, head.etag)) {
            return Result.success();
        }
        Map<String, String> headers = new HashMap<>();
        if (exists) {
            if (knownEtag == null) throw new ConflictException();
            if (head.etag != null && !sameEtag(knownEtag, head.etag)) {
                throw new ConflictException();
            }
            headers.put("If-Match", knownEtag);
        } else if (head.statusCode == HttpURLConnection.HTTP_NOT_FOUND) {
            headers.put("If-None-Match", "*");
        } else if (knownEtag != null) {
            headers.put("If-Match", knownEtag);
        } else {
            headers.put("If-None-Match", "*");
        }

        Response initialPut = request("PUT", url, username, password, headers, payload);
        Response put = initialPut;
        if (initialPut.statusCode == 409 && !exists) {
            put = WebDavCollections.retryMissingParents(initialPut, initialPut.statusCode, false,
                    WebDavCollections.parentUrls(serverUrl, remotePath), parent -> {
                        if (isStopped()) throw new IOException("Cloud backup stopped");
                        WebDavCollections.create(parent, username, password);
                    }, () -> request("PUT", url, username, password, headers, payload));
        }
        if (put.statusCode == 409 || put.statusCode == 412) throw new ConflictException();
        if (put.statusCode == 401 || put.statusCode == 403) {
            throw new WorkerFailureException("WebDAV authentication failed");
        }
        if (put.statusCode >= 500) throw new IOException("WebDAV server error");
        if (put.statusCode < 200 || put.statusCode >= 300) {
            throw new WorkerFailureException("WebDAV upload failed");
        }

        String etag = clean(put.etag);
        if (etag == null) {
            try {
                Response verification = request("GET", url, username, password, null, null);
                if (verification.statusCode >= 200 && verification.statusCode < 300) {
                    if (!sha256(verification.body).equals(contentHash)) {
                        throw new ConflictException();
                    }
                    etag = clean(verification.etag);
                }
            } catch (IOException ignored) {
                // Without a verified version, a later upload must conflict
                // instead of reusing the ETag from before this PUT.
            }
        }
        cloud.put("remoteEtag", etag == null ? JSONObject.NULL : etag);
        cloud.put("remoteContentHash", contentHash);
        cloud.put("remoteAssetCount", arrayLength(root.optJSONArray("assets")));
        cloud.put("remoteWishCount", arrayLength(root.optJSONArray("wishes")));
        cloud.put("remoteLastModifiedAt", JSONObject.NULL);
        SimpleDateFormat formatter = new SimpleDateFormat("yyyy-MM-dd'T'HH:mm:ss.SSS'Z'", Locale.US);
        formatter.setTimeZone(TimeZone.getTimeZone("UTC"));
        cloud.put("lastUploadAt", formatter.format(new Date()));
        // The app may have saved newer data while the request was in flight.
        // Store only the sync cursor separately; never replace that newer data.
        if (!CloudSyncMetadata.writeIfCurrent(getApplicationContext(), provider, serverUrl,
                remotePath, username, savedMetadata, cloud)) {
            throw new WorkerFailureException("Could not save cloud sync metadata");
        }
        return Result.success();
    }

    private static int arrayLength(JSONArray array) {
        return array == null ? 0 : array.length();
    }

    static String cloudPayload(JSONObject root, String storedCloudJson) throws JSONException {
        if (storedCloudJson != null && !storedCloudJson.trim().isEmpty()) {
            return storedCloudJson;
        }
        // A database written by an older app may not have a precomputed cloud
        // export yet. Keep its backup safe until the next Flutter save writes one.
        JSONObject backup = new JSONObject(root.toString());
        backup.remove("reminders");
        JSONObject settings = backup.optJSONObject("settings");
        if (settings != null) CloudSyncMetadata.removeFrom(settings.optJSONObject("cloudSync"));
        return backup.toString();
    }

    static boolean hasUnsafeSnapshots(JSONObject root, int depth) throws JSONException {
        JSONArray snapshots = root.optJSONArray("snapshots");
        if (snapshots == null || snapshots.length() == 0) return false;
        if (depth >= 16) return true;
        for (int index = 0; index < snapshots.length(); index++) {
            JSONObject record = snapshots.optJSONObject(index);
            if (record == null || !(record.opt("payload") instanceof String)) return true;
            JSONObject nested;
            try {
                nested = new JSONObject(record.getString("payload"));
            } catch (JSONException e) {
                return true;
            }
            JSONObject nestedSettings = nested.optJSONObject("settings");
            if (hasCredentialKeys(nested.optJSONObject("cloudSync"))
                    || (nestedSettings != null
                    && hasCredentialKeys(nestedSettings.optJSONObject("cloudSync")))
                    || hasUnsafeSnapshots(nested, depth + 1)) {
                return true;
            }
        }
        return false;
    }

    static boolean hasCredentialKeys(JSONObject cloud) {
        if (cloud == null) return false;
        Iterator<String> keys = cloud.keys();
        while (keys.hasNext()) {
            if (isCredentialKey(keys.next())) return true;
        }
        return false;
    }

    static boolean isCredentialKey(String key) {
        return "username".equalsIgnoreCase(key) || "password".equalsIgnoreCase(key)
                || "authorization".equalsIgnoreCase(key);
    }

    static boolean credentialsMatch(boolean required, String savedBinding,
                                    boolean hasCredentials, String secureBinding) {
        return required == hasCredentials
                && (savedBinding == null ? secureBinding == null : savedBinding.equals(secureBinding));
    }

    static URL buildUrl(String rawServerUrl, String remotePath) throws Exception {
        URI base = URI.create(rawServerUrl.endsWith("/") ? rawServerUrl : rawServerUrl + "/");
        validateUri(base);
        URI relative = URI.create(remotePath);
        String safePath = remotePath.replaceFirst("^/+", "");
        String decodedPath = relative.getPath();
        if (safePath.isEmpty() || relative.isAbsolute() || relative.getRawAuthority() != null
                || relative.getRawQuery() != null || relative.getRawFragment() != null
                || safePath.contains("\\") || decodedPath == null
                || decodedPath.contains("..") || decodedPath.contains("\\")) {
            throw new WorkerFailureException("Remote path is invalid");
        }
        URI resolved = base.resolve(safePath);
        validateUri(resolved);
        if (!base.getScheme().equalsIgnoreCase(resolved.getScheme())
                || !base.getHost().equalsIgnoreCase(resolved.getHost())
                || base.getPort() != resolved.getPort()) {
            throw new WorkerFailureException("Remote path is invalid");
        }
        return resolved.toURL();
    }

    private static void validateUri(URI uri) throws WorkerFailureException {
        if (!"https".equalsIgnoreCase(uri.getScheme())
                || uri.getHost() == null
                || uri.getHost().trim().isEmpty()
                || uri.getUserInfo() != null
                || uri.getQuery() != null
                || uri.getFragment() != null) {
            throw new WorkerFailureException("WebDAV requires HTTPS without embedded credentials");
        }
    }

    private static Response request(String method, URL url, String username, String password,
                                    Map<String, String> headers, byte[] body) throws IOException {
        HttpURLConnection connection = (HttpURLConnection) url.openConnection();
        try {
            connection.setRequestMethod(method);
            connection.setConnectTimeout(CONNECT_TIMEOUT_MILLIS);
            connection.setReadTimeout(READ_TIMEOUT_MILLIS);
            connection.setInstanceFollowRedirects(false);
            connection.setRequestProperty("User-Agent", "Valora-Assets/1.0 WorkManager");
            if (!username.trim().isEmpty() || !password.isEmpty()) {
                String token = Base64.encodeToString(
                        (username.trim() + ":" + password).getBytes(StandardCharsets.UTF_8),
                        Base64.NO_WRAP);
                connection.setRequestProperty("Authorization", "Basic " + token);
            }
            if (headers != null) {
                for (Map.Entry<String, String> entry : headers.entrySet()) {
                    connection.setRequestProperty(entry.getKey(), entry.getValue());
                }
            }
            if (body != null) {
                connection.setDoOutput(true);
                connection.setFixedLengthStreamingMode(body.length);
                connection.setRequestProperty("Content-Type", "application/json; charset=utf-8");
                try (OutputStream output = connection.getOutputStream()) {
                    output.write(body);
                }
            }
            int status = connection.getResponseCode();
            InputStream stream = status >= 400 ? connection.getErrorStream() : connection.getInputStream();
            byte[] responseBody = stream == null ? new byte[0] : readLimited(stream);
            String etag = clean(connection.getHeaderField("ETag"));
            return new Response(status, etag, responseBody);
        } finally {
            connection.disconnect();
        }
    }

    private static byte[] readLimited(InputStream stream) throws IOException {
        byte[] buffer = new byte[8192];
        int total = 0;
        int read;
        try (InputStream input = stream; ByteArrayOutputStream output = new ByteArrayOutputStream()) {
            while ((read = input.read(buffer)) != -1) {
                total += read;
                if (total > MAX_PAYLOAD_BYTES) throw new IOException("Cloud response exceeds the 10 MB limit");
                output.write(buffer, 0, read);
            }
            return output.toByteArray();
        }
    }

    private static String sha256(byte[] bytes) throws Exception {
        byte[] digest = MessageDigest.getInstance("SHA-256").digest(bytes);
        StringBuilder builder = new StringBuilder(digest.length * 2);
        for (byte value : digest) builder.append(String.format("%02x", value & 0xff));
        return builder.toString();
    }

    private static String clean(String value) {
        if (value == null || value.trim().isEmpty() || "null".equals(value)) return null;
        return value.trim();
    }

    private static boolean sameEtag(String left, String right) {
        return left != null && right != null && left.trim().equals(right.trim());
    }

    static boolean canSkipUpload(String contentHash, String knownHash, String knownEtag,
                                 int statusCode, String remoteEtag) {
        return statusCode >= 200 && statusCode < 300
                && contentHash != null && contentHash.equals(knownHash)
                && sameEtag(knownEtag, remoteEtag);
    }

    private static final class Response {
        final int statusCode;
        final String etag;
        final byte[] body;

        Response(int statusCode, String etag, byte[] body) {
            this.statusCode = statusCode;
            this.etag = etag;
            this.body = body;
        }
    }

    private static final class ConflictException extends Exception {}

    private static final class WorkerFailureException extends Exception {
        WorkerFailureException(String message) {
            super(message);
        }
    }
}
