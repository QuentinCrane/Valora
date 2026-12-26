package com.valora.assets;

import android.content.Context;
import android.content.SharedPreferences;

import org.json.JSONObject;

import java.io.IOException;
import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.util.Objects;

/** Device-local sync cursors shared by the foreground app and WorkManager. */
final class CloudSyncMetadata {
    private static final String PREFS = "valora_cloud_sync_metadata";
    private static final String[] FIELDS = {
            "lastUploadAt", "lastDownloadAt", "remoteEtag", "remoteContentHash",
            "remoteAssetCount", "remoteWishCount", "remoteLastModifiedAt"
    };

    private CloudSyncMetadata() {}

    static final class Snapshot {
        final JSONObject metadata;
        final long clearRevision;
        final JSONObject fallback;

        Snapshot(JSONObject metadata, long clearRevision) {
            this(metadata, clearRevision, null);
        }

        Snapshot(JSONObject metadata, long clearRevision, JSONObject fallback) {
            this.metadata = metadata;
            this.clearRevision = clearRevision;
            this.fallback = fallback;
        }
    }

    static String key(String provider, String serverUrl, String remotePath, String username)
            throws Exception {
        String identity = provider.trim() + "\u0000" + serverUrl.trim() + "\u0000"
                + remotePath.trim() + "\u0000" + username.trim();
        byte[] digest = MessageDigest.getInstance("SHA-256")
                .digest(identity.getBytes(StandardCharsets.UTF_8));
        StringBuilder result = new StringBuilder(digest.length * 2);
        for (byte value : digest) result.append(String.format("%02x", value & 0xff));
        return result.toString();
    }

    static synchronized JSONObject read(Context context, String provider, String serverUrl,
                           String remotePath, String username) throws Exception {
        return readSnapshot(context, provider, serverUrl, remotePath, username).metadata;
    }

    static synchronized Snapshot readSnapshot(Context context, String provider, String serverUrl,
                                               String remotePath, String username) throws Exception {
        SharedPreferences preferences = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE);
        String identity = key(provider, serverUrl, remotePath, username);
        String json = preferences.getString(identity, null);
        return new Snapshot(json == null || json.isEmpty() ? null : new JSONObject(json),
                preferences.getLong(identity + ".clear_revision", 0));
    }

    static synchronized boolean write(Context context, String provider, String serverUrl,
                         String remotePath, String username, JSONObject source) throws Exception {
        JSONObject metadata = new JSONObject();
        for (String field : FIELDS) {
            if (source.has(field)) metadata.put(field, source.opt(field));
        }
        return context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit()
                .putString(key(provider, serverUrl, remotePath, username), metadata.toString())
                .commit();
    }

    static synchronized boolean writeIfCurrent(Context context, String provider, String serverUrl,
                                               String remotePath, String username,
                                               Snapshot expected, JSONObject source) throws Exception {
        Snapshot current = readSnapshot(context, provider, serverUrl, remotePath, username);
        if (!sameCursor(expected, current)) return true; // A newer result or clear wins.
        JSONObject merged = new JSONObject(source.toString());
        if (current.metadata != null && current.metadata.has("lastDownloadAt")) {
            merged.put("lastDownloadAt", current.metadata.opt("lastDownloadAt"));
        }
        return write(context, provider, serverUrl, remotePath, username, merged);
    }

    static boolean sameCursor(Snapshot expected, Snapshot current) {
        return expected.clearRevision == current.clearRevision
                && Objects.equals(cursorValue(expected.metadata, expected.fallback, "remoteEtag"),
                                  cursorValue(current.metadata, expected.fallback, "remoteEtag"))
                && Objects.equals(cursorValue(expected.metadata, expected.fallback, "remoteContentHash"),
                                  cursorValue(current.metadata, expected.fallback, "remoteContentHash"));
    }

    private static String cursorValue(JSONObject metadata, JSONObject fallback, String field) {
        JSONObject source = metadata != null && metadata.has(field) ? metadata : fallback;
        return source == null || source.isNull(field) ? null : source.optString(field, null);
    }

    static synchronized boolean clear(Context context, String provider, String serverUrl,
                         String remotePath, String username) throws Exception {
        SharedPreferences preferences = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE);
        String identity = key(provider, serverUrl, remotePath, username);
        String revisionKey = identity + ".clear_revision";
        String previous = preferences.getString(identity, null);
        long previousRevision = preferences.getLong(revisionKey, 0);
        boolean cleared = preferences.edit().remove(identity)
                .putLong(revisionKey, previousRevision + 1).commit();
        if (!cleared) {
            // SharedPreferences changes memory even when its disk commit fails.
            SharedPreferences.Editor rollback = preferences.edit()
                    .putLong(revisionKey, previousRevision);
            if (previous == null) rollback.remove(identity);
            else rollback.putString(identity, previous);
            rollback.commit();
        }
        return cleared;
    }

    static synchronized JSONObject takeAndClear(Context context, String provider,
                                                String serverUrl, String remotePath,
                                                String username) throws Exception {
        Snapshot previous = readSnapshot(context, provider, serverUrl, remotePath, username);
        if (!clear(context, provider, serverUrl, remotePath, username)) {
            throw new IOException("Could not clear cloud sync metadata");
        }
        return new JSONObject().put("revision", previous.clearRevision + 1)
                .put("metadata", previous.metadata == null ? JSONObject.NULL : previous.metadata);
    }

    static synchronized boolean restoreIfCleared(Context context, String provider,
                                                 String serverUrl, String remotePath,
                                                 String username, long revision,
                                                 JSONObject metadata) throws Exception {
        Snapshot current = readSnapshot(context, provider, serverUrl, remotePath, username);
        if (!canRestoreCleared(revision, current) || metadata == null) return true;
        return write(context, provider, serverUrl, remotePath, username, metadata);
    }

    static boolean canRestoreCleared(long revision, Snapshot current) {
        return current.clearRevision == revision && current.metadata == null;
    }

    static void apply(JSONObject target, JSONObject metadata) throws Exception {
        if (metadata == null) return;
        for (String field : FIELDS) {
            if (metadata.has(field)) target.put(field, metadata.opt(field));
        }
    }

    static void removeFrom(JSONObject target) {
        if (target == null) return;
        for (String field : FIELDS) target.remove(field);
    }
}
