package com.valora.assets;

import android.app.NotificationManager;
import android.content.Context;
import android.content.SharedPreferences;
import android.os.Build;
import android.service.notification.StatusBarNotification;

import org.json.JSONArray;
import org.json.JSONException;
import org.json.JSONObject;

import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.security.NoSuchAlgorithmException;
import java.util.ArrayList;
import java.util.HashSet;
import java.util.List;
import java.util.Map;
import java.util.Set;

/** Private snapshots backing notifications that summarize many reminders. */
final class ReminderBatchStore {
    private static final String PREFS_NAME = "valora_reminder_batches";
    private static final String KEY_PREFIX = "batch_";
    private static final String TAG_PREFIX = "valora:reminder-batch:";
    private static final String KEY_PENDING_RESET = "pending_reset_cleanup";
    private static final String KEY_COMPLETED_RESET = "completed_reset_cleanup";
    private static final long RETENTION_MILLIS = 7L * 24L * 60L * 60L * 1000L;

    private ReminderBatchStore() {}

    static String keyFor(ReminderScheduler.ReminderSpec first) {
        String date = first.triggerDate.isEmpty()
                ? "millis:" + first.triggerAtMillis : "date:" + first.triggerDate;
        try {
            byte[] digest = MessageDigest.getInstance("SHA-256")
                    .digest((first.id + "\u0000" + date).getBytes(StandardCharsets.UTF_8));
            char[] hex = "0123456789abcdef".toCharArray();
            StringBuilder key = new StringBuilder(KEY_PREFIX);
            for (byte value : digest) {
                key.append(hex[(value & 0xff) >>> 4]).append(hex[value & 0x0f]);
            }
            return key.toString();
        } catch (NoSuchAlgorithmException impossible) {
            throw new IllegalStateException("SHA-256 is unavailable", impossible);
        }
    }

    static String tagFor(String key) {
        return TAG_PREFIX + key;
    }

    static String encode(List<ReminderScheduler.ReminderSpec> reminders, long createdAt)
            throws JSONException {
        JSONArray items = new JSONArray();
        for (ReminderScheduler.ReminderSpec reminder : reminders) items.put(reminder.toJson());
        JSONObject snapshot = new JSONObject();
        snapshot.put("createdAt", createdAt);
        snapshot.put("items", items);
        return snapshot.toString();
    }

    static List<ReminderScheduler.ReminderSpec> decode(String raw) throws JSONException {
        JSONObject snapshot = new JSONObject(raw);
        JSONArray items = snapshot.getJSONArray("items");
        if (items.length() == 0) throw new JSONException("Empty reminder batch");
        List<ReminderScheduler.ReminderSpec> result = new ArrayList<>();
        for (int index = 0; index < items.length(); index++) {
            JSONObject item = items.optJSONObject(index);
            ReminderScheduler.ReminderSpec spec = item == null
                    ? null : ReminderScheduler.ReminderSpec.fromJson(item);
            if (spec == null) throw new JSONException("Invalid reminder batch item");
            result.add(spec);
        }
        return result;
    }

    static boolean save(Context context, String key,
                        List<ReminderScheduler.ReminderSpec> reminders) throws JSONException {
        if (!validKey(key)) return false;
        long now = System.currentTimeMillis();
        SharedPreferences prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE);
        SharedPreferences.Editor edit = prefs.edit().putString(key, encode(reminders, now));
        Set<String> active = activeTags(context);
        if (active != null) {
            for (Map.Entry<String, ?> entry : prefs.getAll().entrySet()) {
                String oldKey = entry.getKey();
                if (oldKey.equals(key) || !validKey(oldKey) || !(entry.getValue() instanceof String)
                        || active.contains(tagFor(oldKey))) continue;
                try {
                    long createdAt = new JSONObject((String) entry.getValue()).optLong("createdAt", 0L);
                    if (createdAt > 0L && now > createdAt && now - createdAt > RETENTION_MILLIS) {
                        edit.remove(oldKey);
                    }
                } catch (JSONException ignored) {
                    // Do not discard an unreadable snapshot automatically.
                }
            }
        }
        return edit.commit();
    }

    static List<ReminderScheduler.ReminderSpec> load(Context context, String key)
            throws JSONException {
        if (!validKey(key)) throw new JSONException("Invalid reminder batch key");
        String raw = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
                .getString(key, null);
        if (raw == null) throw new JSONException("Reminder batch is unavailable");
        return decode(raw);
    }

    static boolean requestResetCleanup(Context context, String resetId) {
        SharedPreferences prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE);
        if (resetId.equals(prefs.getString(KEY_COMPLETED_RESET, null))
                || resetId.equals(prefs.getString(KEY_PENDING_RESET, null))) return true;
        return prefs.edit().putString(KEY_PENDING_RESET, resetId).commit();
    }

    static boolean hasPendingResetCleanup(Context context) {
        return context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
                .getString(KEY_PENDING_RESET, null) != null;
    }

    static boolean clearPendingReset(Context context) {
        SharedPreferences prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE);
        String resetId = prefs.getString(KEY_PENDING_RESET, null);
        if (resetId == null) return true;
        NotificationManager manager =
                (NotificationManager) context.getSystemService(Context.NOTIFICATION_SERVICE);
        if (manager == null) return false;
        final StatusBarNotification[] active;
        try {
            active = manager.getActiveNotifications();
            if (active == null) return false;
        } catch (RuntimeException unavailable) {
            return false;
        }
        try {
            for (StatusBarNotification notification : active) {
                String tag = notification.getTag();
                boolean reminderTag = tag != null
                        && (tag.startsWith(TAG_PREFIX) || tag.startsWith("asset:"));
                boolean reminderChannel = Build.VERSION.SDK_INT >= 26
                        && ReminderReceiver.CHANNEL_ID.equals(notification.getNotification().getChannelId());
                if (reminderTag || reminderChannel) manager.cancel(tag, notification.getId());
            }
        } catch (RuntimeException unavailable) {
            return false;
        }
        SharedPreferences.Editor edit = prefs.edit()
                .remove(KEY_PENDING_RESET).putString(KEY_COMPLETED_RESET, resetId);
        for (String key : prefs.getAll().keySet()) {
            // An explicit reset also removes damaged or legacy snapshot keys.
            if (isSnapshotKeyForReset(key)) edit.remove(key);
        }
        if (edit.commit()) return true;
        // commit() can fail after applying its changes in memory. Keep the
        // cleanup retryable for this process as well as after a restart.
        prefs.edit().remove(KEY_COMPLETED_RESET).putString(KEY_PENDING_RESET, resetId).apply();
        return false;
    }

    private static boolean validKey(String key) {
        return key != null && key.matches("batch_[0-9a-f]{64}");
    }

    static boolean isSnapshotKeyForReset(String key) {
        return key != null && key.startsWith(KEY_PREFIX);
    }

    private static Set<String> activeTags(Context context) {
        NotificationManager manager =
                (NotificationManager) context.getSystemService(Context.NOTIFICATION_SERVICE);
        if (manager == null) return null;
        try {
            StatusBarNotification[] notifications = manager.getActiveNotifications();
            if (notifications == null) return null;
            Set<String> tags = new HashSet<>();
            for (StatusBarNotification notification : notifications) {
                if (notification.getTag() != null) tags.add(notification.getTag());
            }
            return tags;
        } catch (RuntimeException unavailable) {
            return null;
        }
    }
}
