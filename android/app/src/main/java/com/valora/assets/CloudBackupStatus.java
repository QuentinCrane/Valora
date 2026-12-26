package com.valora.assets;

import android.content.Context;
import android.content.SharedPreferences;

import org.json.JSONException;
import org.json.JSONObject;

import java.util.UUID;
import java.util.HashMap;
import java.util.Map;

/** Device-local background backup errors, scoped to a cloud configuration. */
final class CloudBackupStatus {
    private static final String PREFS = "valora_cloud_backup_status";

    private CloudBackupStatus() {}

    static SharedPreferences preferences(Context context) {
        return context.getApplicationContext().getSharedPreferences(PREFS, Context.MODE_PRIVATE);
    }

    private static String key(String provider, String serverUrl, String remotePath,
                              String binding) throws Exception {
        return CloudSyncMetadata.key(provider, serverUrl, remotePath, binding == null ? "" : binding);
    }

    static synchronized String begin(Context context, String provider, String serverUrl,
                                     String remotePath, String binding) throws Exception {
        SharedPreferences preferences = preferences(context);
        String key = key(provider, serverUrl, remotePath, binding);
        String token = UUID.randomUUID().toString();
        String record = beginRecord(preferences.getString(key, null), token);
        return preferences.edit().putString(key, record).commit() ? token : null;
    }

    static synchronized void finish(Context context, String provider, String serverUrl,
                                    String remotePath, String binding, String token,
                                    String state) throws Exception {
        if (token == null) return;
        SharedPreferences preferences = preferences(context);
        String key = key(provider, serverUrl, remotePath, binding);
        String updated = finishRecord(preferences.getString(key, null), token, state);
        if (updated == null) return;
        if (updated.isEmpty()) preferences.edit().remove(key).commit();
        else preferences.edit().putString(key, updated).commit();
    }

    static synchronized Map<String, Object> read(Context context, String provider, String serverUrl,
                                                 String remotePath, String binding) throws Exception {
        String raw = preferences(context).getString(key(provider, serverUrl, remotePath, binding), null);
        Map<String, Object> result = new HashMap<>();
        if (raw == null || raw.isEmpty()) return result;
        JSONObject record = new JSONObject(raw);
        String state = record.optString("state", "");
        if ("conflict".equals(state) || "retrying".equals(state) || "failed".equals(state)) {
            result.put("state", state);
        }
        String token = record.optString("token", "");
        if (!token.isEmpty()) result.put("token", token);
        return result;
    }

    static synchronized boolean clearIfCurrent(Context context, String provider, String serverUrl,
                                               String remotePath, String binding,
                                               String expectedToken) throws Exception {
        if (expectedToken == null || expectedToken.isEmpty()) return true;
        SharedPreferences preferences = preferences(context);
        String key = key(provider, serverUrl, remotePath, binding);
        String current = preferences.getString(key, null);
        if (current == null || current.isEmpty()
                || !expectedToken.equals(new JSONObject(current).optString("token", ""))) return true;
        return preferences.edit().remove(key).commit();
    }

    static String beginRecord(String previous, String token) throws JSONException {
        JSONObject record = previous == null || previous.isEmpty() ? new JSONObject() : new JSONObject(previous);
        record.put("token", token);
        return record.toString();
    }

    static String finishRecord(String current, String token, String state) throws JSONException {
        if (current == null || current.isEmpty()) return null;
        JSONObject record = new JSONObject(current);
        if (!token.equals(record.optString("token", ""))) return null;
        if (state == null || state.isEmpty()) return "";
        record.put("state", state);
        return record.toString();
    }
}
