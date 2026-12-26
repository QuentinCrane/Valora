package com.valora.assets;

import android.app.AlarmManager;
import android.app.NotificationManager;
import android.app.NotificationChannel;
import android.app.PendingIntent;
import android.content.Context;
import android.content.Intent;
import android.content.SharedPreferences;
import android.net.Uri;
import android.os.Build;

import org.json.JSONArray;
import org.json.JSONException;
import org.json.JSONObject;

import java.text.ParseException;
import java.text.ParsePosition;
import java.text.SimpleDateFormat;
import java.util.ArrayList;
import java.util.Arrays;
import java.util.Calendar;
import java.util.Comparator;
import java.util.Date;
import java.util.HashSet;
import java.util.Iterator;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.Set;
import java.util.function.BooleanSupplier;
import java.util.function.IntConsumer;
import java.util.regex.Matcher;
import java.util.regex.Pattern;

final class ReminderScheduler {
    static final String ACTION_REMINDER = "com.valora.assets.action.REMINDER";
    static final String ACTION_BATCH = "com.valora.assets.action.REMINDER_BATCH";
    static final String ACTION_RETRY = "com.valora.assets.action.REMINDER_RETRY";
    private static final String PREFS_NAME = "valora_reminders";
    private static final String KEY_SCHEDULED = "scheduled_json";
    private static final String KEY_LAST_STATUS = "last_status_json";
    private static final String KEY_LEGACY_SWEEP_DONE = "legacy_sweep_done";
    private static final String KEY_QUEUE = "queued_reminders_json";
    private static final String KEY_BATCH_MODE = "batch_scheduler_enabled";
    private static final String KEY_DELIVERED = "delivered_reminders_json";
    private static final long RETRY_DELAY_MILLIS = 5L * 60L * 1000L;
    private static final Pattern LEGACY_TIMESTAMP = Pattern.compile(
            "^([0-9]{4}-[0-9]{2}-[0-9]{2})[Tt ]([0-9]{2}:[0-9]{2}:[0-9]{2})"
                    + "(?:[.,]([0-9]{1,9}))?([Zz]|[+-][0-9]{2}(?::?[0-9]{2})?)?$");
    private static volatile boolean provisionalReset;
    private static volatile boolean abortedReset;
    private static volatile String provisionalResetId;

    private ReminderScheduler() {}

    static final class ReminderSpec {
        final String id;
        final String sourceId;
        final String type;
        final String triggerDate;
        final long triggerAtMillis;
        final String title;
        final String body;
        final int notificationId;

        ReminderSpec(String id, String sourceId, String type, long triggerAtMillis,
                     String title, String body) {
            this(id, sourceId, type, triggerAtMillis, title, body, "");
        }

        ReminderSpec(String id, String sourceId, String type, long triggerAtMillis,
                     String title, String body, String triggerDate) {
            this.id = id;
            this.sourceId = sourceId;
            this.type = type;
            this.triggerDate = triggerDate == null ? "" : triggerDate;
            this.triggerAtMillis = triggerAtMillis;
            this.title = title;
            this.body = body;
            this.notificationId = notificationIdFor(id);
        }

        JSONObject toJson() {
            JSONObject json = new JSONObject();
            try {
                json.put("id", id);
                json.put("sourceId", sourceId);
                json.put("type", type);
                json.put("triggerDate", triggerDate);
                json.put("triggerAtMillis", triggerAtMillis);
                json.put("title", title);
                json.put("body", body);
                json.put("notificationId", notificationId);
            } catch (JSONException ignored) {
                // All values above are primitive and cannot fail in practice.
            }
            return json;
        }

        static ReminderSpec fromJson(JSONObject json) {
            String id = json.optString("id", "").trim();
            if (id.isEmpty()) return null;
            long triggerAt = json.optLong("triggerAtMillis", 0L);
            if (triggerAt <= 0L) return null;
            return new ReminderSpec(
                    id,
                    json.optString("sourceId", ""),
                    json.optString("type", "asset_expiry"),
                    triggerAt,
                    json.optString("title", "Valora"),
                    json.optString("body", ""),
                    json.optString("triggerDate", ""));
        }
    }

    static final class ReminderInput {
        final String id;
        final String sourceId;
        final String type;
        final String triggerDate;
        final long triggerAtMillis;
        final String title;
        final String body;
        final boolean enabled;

        ReminderInput(String id, String sourceId, String type, long triggerAtMillis,
                      String title, String body, boolean enabled) {
            this(id, sourceId, type, "", triggerAtMillis, title, body, enabled);
        }

        ReminderInput(String id, String sourceId, String type, String triggerDate,
                      long triggerAtMillis, String title, String body, boolean enabled) {
            this.id = id;
            this.sourceId = sourceId;
            this.type = type;
            this.triggerDate = triggerDate;
            this.triggerAtMillis = triggerAtMillis;
            this.title = title;
            this.body = body;
            this.enabled = enabled;
        }
    }

    static List<ReminderSpec> buildSpecs(String payload, long nowMillis)
            throws JSONException {
        if (payload == null || payload.trim().isEmpty()) {
            return new ArrayList<>();
        }
        JSONObject root = new JSONObject(payload);
        JSONObject settings = root.optJSONObject("settings");
        boolean reminderEnabled = settings != null
                && settings.optBoolean("reminderEnabled", false);
        return buildSpecs(reminderEnabled, reminderInputs(root), nowMillis);
    }

    private static List<ReminderInput> reminderInputs(JSONObject root) {
        JSONArray reminders = root.optJSONArray("reminders");
        List<ReminderInput> inputs = new ArrayList<>();
        if (reminders == null) return inputs;
        for (int index = 0; index < reminders.length(); index++) {
            JSONObject reminder = reminders.optJSONObject(index);
            if (reminder == null) continue;
            String id = reminder.optString("id", "").trim();
            String triggerDate = reminder.optString("triggerDate", "").trim();
            String triggerText = reminder.optString("triggerAt", "").trim();
            long triggerAt = triggerDate.isEmpty()
                    ? parseIsoMillis(triggerText)
                    : parseLocalDateMillis(triggerDate, 9);
            inputs.add(new ReminderInput(
                    id,
                    reminder.optString("sourceId", ""),
                    reminder.optString("type", "asset_expiry"),
                    triggerDate,
                    triggerAt,
                    reminder.optString("title", "Valora"),
                    reminder.optString("body", ""),
                    reminder.optBoolean("enabled", false)));
        }
        return inputs;
    }

    static List<ReminderSpec> buildSpecs(boolean reminderEnabled,
                                         List<ReminderInput> inputs,
                                         long nowMillis) {
        List<ReminderSpec> specs = new ArrayList<>();
        if (!reminderEnabled || inputs == null) return specs;
        Set<String> ids = new HashSet<>();
        for (ReminderInput input : inputs) {
            if (input == null || !input.enabled || input.id == null
                    || input.id.trim().isEmpty()
                    || input.triggerAtMillis <= nowMillis
                    || !ids.add(input.id)) continue;
            specs.add(new ReminderSpec(
                    input.id,
                    input.sourceId,
                    input.type,
                    input.triggerAtMillis,
                    input.title,
                    input.body,
                    input.triggerDate));
        }
        // If Android's alarm quota is reached, keep the earliest reminders.
        specs.sort(Comparator.comparingLong((ReminderSpec spec) -> spec.triggerAtMillis)
                .thenComparing(spec -> spec.id));
        return specs;
    }

    static List<ReminderSpec> reconcileQueue(boolean reminderEnabled,
                                             List<ReminderInput> inputs,
                                             List<ReminderSpec> previous,
                                             long nowMillis) {
        return reconcileQueue(reminderEnabled, inputs, previous,
                new LinkedHashMap<>(), nowMillis);
    }

    static List<ReminderSpec> reconcileQueue(boolean reminderEnabled,
                                             List<ReminderInput> inputs,
                                             List<ReminderSpec> previous,
                                             Map<String, String> delivered,
                                             long nowMillis) {
        if (!reminderEnabled || inputs == null) return new ArrayList<>();
        Map<String, ReminderSpec> oldById = new LinkedHashMap<>();
        if (previous != null) {
            for (ReminderSpec spec : previous) oldById.putIfAbsent(spec.id, spec);
        }
        Map<String, ReminderSpec> result = new LinkedHashMap<>();
        for (ReminderInput input : inputs) {
            if (input == null || input.id == null || input.id.trim().isEmpty()
                    || input.triggerAtMillis <= 0L || result.containsKey(input.id)) continue;
            if (eventIdentity(input.triggerDate, input.triggerAtMillis)
                    .equals(delivered.get(input.id))) continue;
            boolean future = input.enabled && input.triggerAtMillis > nowMillis;
            ReminderSpec old = oldById.get(input.id);
            boolean sameDate = old != null && !old.triggerDate.isEmpty()
                    && !input.triggerDate.isEmpty()
                    ? old.triggerDate.equals(input.triggerDate)
                    : old != null && old.triggerAtMillis == input.triggerAtMillis;
            boolean queuedDue = input.triggerAtMillis <= nowMillis && sameDate;
            if (!future && !queuedDue) continue;
            result.put(input.id, new ReminderSpec(input.id, input.sourceId, input.type,
                    input.triggerAtMillis, input.title, input.body, input.triggerDate));
        }
        List<ReminderSpec> queue = new ArrayList<>(result.values());
        queue.sort(Comparator.comparingLong((ReminderSpec spec) -> spec.triggerAtMillis)
                .thenComparing(spec -> spec.id));
        return queue;
    }

    private static String eventIdentity(String triggerDate, long triggerAtMillis) {
        return triggerDate != null && !triggerDate.isEmpty()
                ? "date:" + triggerDate : "millis:" + triggerAtMillis;
    }

    private static Map<String, String> retainCurrentReceipts(List<ReminderInput> inputs,
                                                              Map<String, String> delivered) {
        Map<String, String> result = new LinkedHashMap<>();
        for (ReminderInput input : inputs) {
            if (input == null || input.id == null) continue;
            String identity = eventIdentity(input.triggerDate, input.triggerAtMillis);
            if (identity.equals(delivered.get(input.id))) result.put(input.id, identity);
        }
        return result;
    }

    static Map<String, String> initialPastReceipts(List<ReminderInput> inputs,
                                                    List<ReminderSpec> queue,
                                                    long nowMillis) {
        Map<String, String> pending = new LinkedHashMap<>();
        for (ReminderSpec spec : queue) {
            pending.put(spec.id, eventIdentity(spec.triggerDate, spec.triggerAtMillis));
        }
        Map<String, String> result = new LinkedHashMap<>();
        for (ReminderInput input : inputs) {
            if (input == null || input.id == null || input.id.trim().isEmpty()
                    || input.triggerAtMillis <= 0L || input.triggerAtMillis > nowMillis) continue;
            String identity = eventIdentity(input.triggerDate, input.triggerAtMillis);
            if (!identity.equals(pending.get(input.id))) result.put(input.id, identity);
        }
        return result;
    }

    // Older versions could schedule alarms without recording them if the
    // scheduler failed partway through. Include even disabled/past records in
    // the one-time cleanup; only their IDs are needed to cancel PendingIntents.
    static List<ReminderSpec> knownReminderIds(String payload) throws JSONException {
        List<ReminderSpec> result = new ArrayList<>();
        if (payload == null || payload.trim().isEmpty()) return result;
        JSONArray reminders = new JSONObject(payload).optJSONArray("reminders");
        if (reminders == null) return result;
        Set<String> ids = new HashSet<>();
        for (int index = 0; index < reminders.length(); index++) {
            JSONObject reminder = reminders.optJSONObject(index);
            if (reminder == null) continue;
            String id = reminder.optString("id", "").trim();
            if (id.isEmpty() || !ids.add(id)) continue;
            result.add(new ReminderSpec(id, "", "", 1L, "", ""));
        }
        return result;
    }

    static boolean hasReminderRecords(String payload) throws JSONException {
        return payload != null && !payload.trim().isEmpty()
                && new JSONObject(payload).optJSONArray("reminders") != null;
    }

    static boolean shouldClearReminderBatches(JSONObject root) {
        return resetId(root) != null;
    }

    private static String resetId(JSONObject root) {
        Object marker = root.opt("_clearReminderBatches");
        String id = Boolean.TRUE.equals(marker) ? "legacy"
                : marker instanceof String ? (String) marker : "";
        if (!validResetId(id)) return null;
        JSONObject settings = root.optJSONObject("settings");
        if (settings == null || !Boolean.FALSE.equals(settings.opt("reminderEnabled"))) return null;
        for (String name : Arrays.asList("categories", "tags", "assets", "wishes",
                "recoveryRecords", "reminders", "snapshots")) {
            JSONArray items = root.optJSONArray(name);
            if (items == null || items.length() != 0) return null;
        }
        return id;
    }

    static String resetIdFromPayload(String payload) throws JSONException {
        return payload == null || payload.trim().isEmpty() ? null : resetId(new JSONObject(payload));
    }

    static String recoverableResetId(String journal, String markerId) {
        if (journal == null) return null;
        if (journal.startsWith("committed:")) {
            String id = journal.substring("committed:".length());
            return validResetId(id) ? id : null;
        }
        if (journal.startsWith("provisional:")) {
            String id = journal.substring("provisional:".length());
            return validResetId(id) && id.equals(markerId) ? id : null;
        }
        return null;
    }

    static String journalForNewReset(String currentJournal, String currentMarkerId,
                                     String newResetId) {
        String earlier = recoverableResetId(currentJournal, currentMarkerId);
        // One pending cleanup removes all pre-reset reminder history. Keep an
        // earlier committed request until that cleanup actually succeeds.
        return earlier == null ? "provisional:" + newResetId : "committed:" + earlier;
    }

    private static boolean validResetId(String id) {
        return id != null && ("legacy".equals(id)
                || (id.startsWith("reset_") && id.length() <= 100));
    }

    static synchronized void beginProvisionalReset(String id) {
        provisionalReset = true;
        abortedReset = false;
        provisionalResetId = id;
    }

    static void abandonProvisionalReset() {
        provisionalReset = false;
        abortedReset = false;
        provisionalResetId = null;
    }

    static synchronized void savedAfterResetAbort(Context context) {
        if (abortedReset) {
            try {
                removeResetJournal(context, "provisional:" + provisionalResetId);
            } catch (RuntimeException ignored) {
                // A provisional journal cannot clear data after the payload changed.
            }
            abandonProvisionalReset();
        }
    }

    static synchronized Map<String, Object> finishProvisionalReset(
            Context context, boolean committed, String id) {
        long now = System.currentTimeMillis();
        try {
            if (committed) {
                String resetId = id == null || id.isEmpty() ? "legacy" : id;
                if (!cleanupWithRetry(
                        () -> commitResetJournal(context, resetId),
                        () -> scheduleResetRetry(context, now))) {
                    abandonProvisionalReset();
                    return persistStatus(context,
                            status(false, "schedule_failed", 0, permissionState(context), now));
                }
                abandonProvisionalReset();
                return sync(context);
            }
            if (provisionalReset) {
                MainActivity.LocalStoreDb db = new MainActivity.LocalStoreDb(context);
                String payload;
                try {
                    payload = db.loadJson();
                } finally {
                    db.close();
                }
                if (payload != null && !payload.trim().isEmpty()
                        && resetId(new JSONObject(payload)) != null) {
                    // A rollback write failed. Do not treat its provisional
                    // empty snapshot as a committed reset in this process.
                    abortedReset = true;
                    return persistStatus(context,
                            status(false, "pending", 0, permissionState(context), now));
                }
            }
            String abandonedId = provisionalResetId;
            abandonProvisionalReset();
            if (abandonedId != null) {
                removeResetJournal(context, "provisional:" + abandonedId);
            }
            return sync(context);
        } catch (Exception error) {
            abortedReset = provisionalReset;
            return persistStatus(context,
                    status(false, "schedule_failed", 0, permissionState(context), now));
        }
    }

    static List<ReminderSpec> mergeKnownSpecs(List<ReminderSpec> previous,
                                               List<ReminderSpec> desired,
                                               List<ReminderSpec> legacy) {
        Map<String, ReminderSpec> byId = new LinkedHashMap<>();
        for (List<ReminderSpec> group : Arrays.asList(previous, desired, legacy)) {
            for (ReminderSpec spec : group) byId.putIfAbsent(spec.id, spec);
        }
        return new ArrayList<>(byId.values());
    }

    static int notificationIdFor(String reminderId) {
        int value = reminderId == null ? 1 : reminderId.hashCode() & 0x7fffffff;
        return value == 0 ? 1 : value;
    }

    private static List<ReminderSpec> readQueue(Context context) throws JSONException {
        String raw = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
                .getString(KEY_QUEUE, "[]");
        JSONArray array = new JSONArray(raw == null ? "[]" : raw);
        List<ReminderSpec> result = new ArrayList<>();
        for (int index = 0; index < array.length(); index++) {
            JSONObject item = array.optJSONObject(index);
            ReminderSpec spec = item == null ? null : ReminderSpec.fromJson(item);
            if (spec == null) throw new JSONException("Invalid queued reminder");
            result.add(spec);
        }
        return result;
    }

    private static Map<String, String> readDelivered(Context context) throws JSONException {
        String raw = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
                .getString(KEY_DELIVERED, "{}");
        JSONObject json = new JSONObject(raw == null ? "{}" : raw);
        Map<String, String> result = new LinkedHashMap<>();
        Iterator<String> keys = json.keys();
        while (keys.hasNext()) {
            String key = keys.next();
            result.put(key, json.getString(key));
        }
        return result;
    }

    private static JSONArray specsJson(List<ReminderSpec> specs) {
        JSONArray array = new JSONArray();
        for (ReminderSpec spec : specs) array.put(spec.toJson());
        return array;
    }

    private static boolean saveState(Context context, List<ReminderSpec> legacy,
                                     List<ReminderSpec> queue, Map<String, String> delivered,
                                     boolean batchMode, boolean sweepDone) {
        return context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
                .edit()
                .putString(KEY_SCHEDULED, specsJson(legacy).toString())
                .putString(KEY_QUEUE, specsJson(queue).toString())
                .putString(KEY_DELIVERED, new JSONObject(delivered).toString())
                .putBoolean(KEY_BATCH_MODE, batchMode)
                .putBoolean(KEY_LEGACY_SWEEP_DONE, sweepDone)
                .commit();
    }

    private static PendingIntent batchIntent(Context context, boolean retry, int flags) {
        String action = retry ? ACTION_RETRY : ACTION_BATCH;
        Intent intent = new Intent(context, ReminderReceiver.class)
                .setAction(action)
                .setData(Uri.parse(retry ? "valora://reminder/retry" : "valora://reminder/batch"));
        return PendingIntent.getBroadcast(context, retry ? 7322 : 7321, intent,
                flags | PendingIntent.FLAG_IMMUTABLE);
    }

    private static long nextTrigger(List<ReminderSpec> queue, long now) {
        return Math.max(now + 1000L, queue.get(0).triggerAtMillis);
    }

    private static void setBatchAlarm(Context context, AlarmManager alarm,
                                      boolean retry, long when) {
        // Date-level reminders do not need Android's exact-alarm permission.
        alarm.set(AlarmManager.RTC_WAKEUP, when,
                batchIntent(context, retry, PendingIntent.FLAG_UPDATE_CURRENT));
    }

    private static void scheduleResetRetry(Context context, long now) {
        AlarmManager alarm = (AlarmManager) context.getSystemService(Context.ALARM_SERVICE);
        if (alarm == null) throw new IllegalStateException("Alarm service unavailable");
        setBatchAlarm(context, alarm, true, now + RETRY_DELAY_MILLIS);
    }

    static boolean cleanupWithRetry(BooleanSupplier operation, Runnable retry) {
        try {
            if (operation.getAsBoolean()) return true;
        } catch (RuntimeException ignored) {
            // An unavailable preferences or notification service is retryable.
        }
        try {
            retry.run();
        } catch (RuntimeException ignored) {
            // Preserve the pending cleanup even if Android cannot arm an alarm.
        }
        return false;
    }

    private static boolean reconcileResetCleanup(Context context, String resetId, long now) {
        return cleanupWithRetry(() ->
                        (resetId == null || ReminderBatchStore.requestResetCleanup(context, resetId))
                                && (!ReminderBatchStore.hasPendingResetCleanup(context)
                                    || ReminderBatchStore.clearPendingReset(context)),
                () -> scheduleResetRetry(context, now));
    }

    private static boolean commitResetJournal(Context context, String resetId) {
        MainActivity.LocalStoreDb db = new MainActivity.LocalStoreDb(context);
        try {
            return db.commitReminderReset(resetId);
        } finally {
            db.close();
        }
    }

    private static boolean removeResetJournal(Context context, String expected) {
        MainActivity.LocalStoreDb db = new MainActivity.LocalStoreDb(context);
        try {
            return db.removeReminderReset(expected);
        } finally {
            db.close();
        }
    }

    private static boolean reconcileResetJournal(Context context, String journal,
                                                  String markerId, long now) {
        String resetId = recoverableResetId(journal, markerId);
        if (resetId == null) return true;
        Runnable retry = () -> scheduleResetRetry(context, now);
        if (journal.startsWith("provisional:")
                && !cleanupWithRetry(() -> commitResetJournal(context, resetId), retry)) return false;
        if (!reconcileResetCleanup(context, resetId, now)) return false;
        return cleanupWithRetry(() -> removeResetJournal(context, "committed:" + resetId), retry);
    }

    private static void cancelBatchAlarms(Context context, AlarmManager alarm) {
        for (boolean retry : new boolean[]{false, true}) {
            PendingIntent pending = batchIntent(context, retry, PendingIntent.FLAG_NO_CREATE);
            if (pending != null) alarm.cancel(pending);
        }
    }

    private static boolean armQueue(Context context, AlarmManager alarm,
                                    List<ReminderSpec> queue, long now,
                                    List<ReminderSpec> legacy) {
        if (queue.isEmpty()) return true;
        long when = nextTrigger(queue, now);
        return armWithFallback(legacy.size(),
                () -> setBatchAlarm(context, alarm, false, when),
                () -> setBatchAlarm(context, alarm, true, when + RETRY_DELAY_MILLIS),
                index -> cancel(context, alarm, legacy.get(index)));
    }

    static boolean armWithFallback(int legacyCount, Runnable main, Runnable retry,
                                   IntConsumer cancelLegacy) {
        int cancelIndex = 0;
        for (Runnable operation : Arrays.asList(main, retry)) {
            while (true) {
                try {
                    operation.run();
                    break;
                } catch (IllegalStateException quota) {
                    if (cancelIndex >= legacyCount) return false;
                    cancelLegacy.accept(cancelIndex++);
                } catch (RuntimeException error) {
                    return false;
                }
            }
        }
        return true;
    }

    static synchronized Map<String, Object> sync(Context context) {
        long now = System.currentTimeMillis();
        try {
            if (provisionalReset) {
                return persistStatus(context, status(false, "pending", 0, permissionState(context), now));
            }
            if (!reconcileResetCleanup(context, null, now)) {
                return persistStatus(context, status(false, "schedule_failed", 0, permissionState(context), now));
            }
            MainActivity.LocalStoreDb db = new MainActivity.LocalStoreDb(context);
            MainActivity.LocalStoreDb.ReminderState reminderState;
            try {
                reminderState = db.loadReminderState();
            } finally {
                db.close();
            }
            String payload = reminderState.json;
            JSONObject root = null;
            boolean invalidPayload = false;
            if (payload != null && !payload.trim().isEmpty()) {
                try {
                    root = new JSONObject(payload);
                } catch (JSONException invalid) {
                    invalidPayload = true;
                }
            }
            String resetId = root == null ? null : resetId(root);
            if (!reconcileResetJournal(context, reminderState.resetJournal, resetId, now)) {
                return persistStatus(context, status(false, "schedule_failed", 0, permissionState(context), now));
            }
            if (invalidPayload) {
                return persistStatus(context, status(false, "invalid_format", 0, permissionState(context), now));
            }
            List<ReminderSpec> legacy = readSpecs(context);
            // A database can be empty or pre-migration during startup. Until
            // Flutter writes the derived records, it is not an instruction to
            // cancel alarms already recorded for the user's data.
            if (root == null || root.optJSONArray("reminders") == null) {
                return persistStatus(context, status(false, "pending", 0, permissionState(context), now));
            }
            AlarmManager alarm = (AlarmManager) context.getSystemService(Context.ALARM_SERVICE);
            if (alarm == null) {
                return persistStatus(context, status(false, "unavailable", 0, permissionState(context), now));
            }
            SharedPreferences prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE);
            boolean batchMode = prefs.getBoolean(KEY_BATCH_MODE, false);
            boolean sweepDone = prefs.getBoolean(KEY_LEGACY_SWEEP_DONE, false);
            boolean sweepLegacy = !sweepDone;
            List<ReminderSpec> previous = readQueue(context);
            if (resetId != null && !reconcileResetCleanup(context, resetId, now)) {
                return persistStatus(context, status(false, "schedule_failed", 0, permissionState(context), now));
            }
            List<ReminderInput> inputs = reminderInputs(root);
            Map<String, String> delivered = readDelivered(context);
            if (!prefs.contains(KEY_DELIVERED)) {
                delivered.putAll(initialPastReceipts(inputs, previous, now));
            }
            delivered = retainCurrentReceipts(inputs, delivered);
            List<ReminderSpec> desired = reconcileQueue(isReminderEnabled(payload),
                    inputs, previous, delivered, now);
            List<ReminderSpec> known = mergeKnownSpecs(legacy,
                    batchMode ? new ArrayList<>() : desired,
                    sweepLegacy ? knownReminderIds(payload) : new ArrayList<>());
            // Record both the old alarm identities and the complete queue
            // before changing Android's alarms.
            // Route any already-enqueued legacy broadcasts through the queue
            // as soon as the new plan is durable.
            if (!saveState(context, known, desired, delivered, true, sweepDone)) {
                return persistStatus(context, status(false, "schedule_failed", 0, permissionState(context), now));
            }
            String permission = permissionState(context);
            if (desired.isEmpty() || "denied".equals(permission)) {
                cancelBatchAlarms(context, alarm);
            } else if (!armQueue(context, alarm, desired, now, known)) {
                return persistStatus(context, status(false, "schedule_failed", 0, permission, now));
            }
            for (ReminderSpec spec : known) cancel(context, alarm, spec);
            if (!saveState(context, new ArrayList<>(), desired, delivered, true, true)) {
                return persistStatus(context, status(false, "schedule_failed", 0, permission, now));
            }
            if ("denied".equals(permission)) {
                return persistStatus(context, status(false, "permission_denied", 0, permission, now));
            }
            String result = desired.isEmpty()
                    ? (isReminderEnabled(payload) ? "no_reminders" : "disabled")
                    : "scheduled";
            return persistStatus(context,
                    status(true, result, desired.size(), permission, now));
        } catch (Exception error) {
            return persistStatus(context,
                    status(false, "invalid_format", 0, permissionState(context), now));
        }
    }

    static boolean isBatchMode(Context context) {
        return context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
                .getBoolean(KEY_BATCH_MODE, false);
    }

    static synchronized void deliverQueued(Context context) {
        long now = System.currentTimeMillis();
        try {
            if (provisionalReset) return;
            AlarmManager alarm = (AlarmManager) context.getSystemService(Context.ALARM_SERVICE);
            if (alarm == null) return;
            // Keep a retry armed while a broadcast is being processed. A
            // process death after posting cannot strand the remaining queue.
            setBatchAlarm(context, alarm, true, now + RETRY_DELAY_MILLIS);
            if (ReminderBatchStore.hasPendingResetCleanup(context)
                    && !ReminderBatchStore.clearPendingReset(context)) {
                persistStatus(context, status(false, "schedule_failed", 0, permissionState(context), now));
                return;
            }
            MainActivity.LocalStoreDb db = new MainActivity.LocalStoreDb(context);
            MainActivity.LocalStoreDb.ReminderState reminderState;
            try {
                reminderState = db.loadReminderState();
            } finally {
                db.close();
            }
            String payload = reminderState.json;
            JSONObject root = null;
            boolean invalidPayload = false;
            if (payload != null && !payload.trim().isEmpty()) {
                try {
                    root = new JSONObject(payload);
                } catch (JSONException invalid) {
                    invalidPayload = true;
                }
            }
            String resetId = root == null ? null : resetId(root);
            if (!reconcileResetJournal(context, reminderState.resetJournal, resetId, now)) {
                persistStatus(context, status(false, "schedule_failed", 0, permissionState(context), now));
                return;
            }
            if (invalidPayload) {
                persistStatus(context, status(false, "invalid_format", 0, permissionState(context), now));
                return;
            }
            if (root == null || root.optJSONArray("reminders") == null) return;

            SharedPreferences prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE);
            boolean sweepDone = prefs.getBoolean(KEY_LEGACY_SWEEP_DONE, false);
            List<ReminderSpec> legacy = readSpecs(context);
            List<ReminderSpec> previous = readQueue(context);
            List<ReminderInput> inputs = reminderInputs(root);
            Map<String, String> delivered = readDelivered(context);
            if (!prefs.contains(KEY_DELIVERED)) {
                delivered.putAll(initialPastReceipts(inputs, previous, now));
            }
            delivered = retainCurrentReceipts(inputs, delivered);
            List<ReminderSpec> queue = reconcileQueue(isReminderEnabled(payload),
                    inputs, previous, delivered, now);
            String permission = permissionState(context);
            if (queue.isEmpty() || "denied".equals(permission)) {
                sync(context);
                return;
            }

            List<ReminderSpec> due = new ArrayList<>();
            List<ReminderSpec> remaining = new ArrayList<>();
            for (ReminderSpec spec : queue) {
                (spec.triggerAtMillis <= now ? due : remaining).add(spec);
            }
            if (!due.isEmpty() && !ReminderReceiver.postQueued(context, due)) {
                if ("denied".equals(permissionState(context))) {
                    sync(context);
                } else {
                    persistStatus(context, status(false, "schedule_failed", 0, permission, now));
                }
                return;
            }
            for (ReminderSpec spec : due) {
                delivered.put(spec.id, eventIdentity(spec.triggerDate, spec.triggerAtMillis));
            }

            // Arm the next event before acknowledging the delivered batch.
            // The near-term retry above remains available if this write fails.
            if (!remaining.isEmpty()) {
                setBatchAlarm(context, alarm, false, nextTrigger(remaining, now));
            }
            if (!saveState(context, legacy, remaining, delivered, true, sweepDone)) {
                persistStatus(context, status(false, "schedule_failed", 0, permission, now));
                return;
            }
            if (!legacy.isEmpty()) {
                for (ReminderSpec spec : legacy) cancel(context, alarm, spec);
                if (!saveState(context, new ArrayList<>(), remaining, delivered, true, sweepDone)) {
                    persistStatus(context, status(false, "schedule_failed", 0, permission, now));
                    return;
                }
            }
            if (remaining.isEmpty()) {
                cancelBatchAlarms(context, alarm);
            } else {
                setBatchAlarm(context, alarm, true,
                        nextTrigger(remaining, now) + RETRY_DELAY_MILLIS);
            }
            String result = remaining.isEmpty() ? "no_reminders" : "scheduled";
            persistStatus(context, status(true, result, remaining.size(), permission, now));
        } catch (Exception error) {
            persistStatus(context, status(false, "schedule_failed", 0, permissionState(context), now));
        }
    }

    static Map<String, Object> status(Context context) {
        Map<String, Object> result = new LinkedHashMap<>();
        String raw = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
                .getString(KEY_LAST_STATUS, "");
        if (raw != null && !raw.trim().isEmpty()) {
            try {
                JSONObject json = new JSONObject(raw);
                result.put("ok", json.optBoolean("ok", false));
                result.put("result", json.optString("result", "pending"));
                result.put("scheduledCount", json.optInt("scheduledCount", 0));
                result.put("permissionState", json.optString("permissionState", permissionState(context)));
                result.put("lastSyncAtMillis", json.optLong("lastSyncAtMillis", 0L));
                return result;
            } catch (JSONException ignored) {
                // Fall through to a safe pending status.
            }
        }
        return status(false, "pending", 0, permissionState(context), 0L);
    }

    private static boolean isReminderEnabled(String payload) {
        if (payload == null || payload.trim().isEmpty()) return false;
        try {
            JSONObject settings = new JSONObject(payload).optJSONObject("settings");
            return settings != null && settings.optBoolean("reminderEnabled", false);
        } catch (JSONException ignored) {
            return false;
        }
    }

    private static Map<String, Object> status(boolean ok, String result,
                                              int scheduledCount,
                                              String permissionState,
                                              long nowMillis) {
        Map<String, Object> value = new LinkedHashMap<>();
        value.put("ok", ok);
        value.put("result", result);
        value.put("scheduledCount", scheduledCount);
        value.put("permissionState", permissionState);
        value.put("lastSyncAtMillis", nowMillis);
        return value;
    }

    private static Map<String, Object> persistStatus(Context context,
                                                      Map<String, Object> value) {
        JSONObject json = new JSONObject(value);
        context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
                .edit()
                .putString(KEY_LAST_STATUS, json.toString())
                .apply();
        return value;
    }

    private static String permissionState(Context context) {
        if (Build.VERSION.SDK_INT < 24) return "not_required";
        NotificationManager manager =
                (NotificationManager) context.getSystemService(Context.NOTIFICATION_SERVICE);
        if (manager == null || !manager.areNotificationsEnabled()) return "denied";
        if (Build.VERSION.SDK_INT >= 26) {
            NotificationChannel channel = manager.getNotificationChannel(ReminderReceiver.CHANNEL_ID);
            if (channel != null && channel.getImportance() == NotificationManager.IMPORTANCE_NONE) {
                return "denied";
            }
        }
        return Build.VERSION.SDK_INT >= 33 ? "granted" : "not_required";
    }

    private static List<ReminderSpec> readSpecs(Context context) {
        List<ReminderSpec> specs = new ArrayList<>();
        String raw = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
                .getString(KEY_SCHEDULED, "[]");
        try {
            JSONArray array = new JSONArray(raw == null ? "[]" : raw);
            for (int index = 0; index < array.length(); index++) {
                JSONObject json = array.optJSONObject(index);
                ReminderSpec spec = json == null ? null : ReminderSpec.fromJson(json);
                if (spec != null) specs.add(spec);
            }
        } catch (JSONException ignored) {
            // A malformed local cache can be safely replaced on the next sync.
        }
        return specs;
    }

    private static void cancel(Context context, AlarmManager alarm,
                               ReminderSpec spec) {
        PendingIntent pendingIntent = pendingIntent(context, spec, PendingIntent.FLAG_NO_CREATE);
        if (pendingIntent != null) alarm.cancel(pendingIntent);
    }

    private static PendingIntent pendingIntent(Context context, ReminderSpec spec, int flags) {
        Intent intent = new Intent(context, ReminderReceiver.class)
                .setAction(ACTION_REMINDER)
                .setData(Uri.parse("valora://reminder/" + Uri.encode(spec.id)))
                .putExtra("reminderId", spec.id)
                .putExtra("notificationId", spec.notificationId)
                .putExtra("title", spec.title)
                .putExtra("text", spec.body);
        return PendingIntent.getBroadcast(
                context,
                spec.notificationId,
                intent,
                flags | PendingIntent.FLAG_IMMUTABLE);
    }

    private static long parseIsoMillis(String raw) {
        if (raw == null || raw.isEmpty()) return 0L;
        Matcher match = LEGACY_TIMESTAMP.matcher(raw);
        if (!match.matches()) return 0L;
        String fraction = match.group(3);
        String millis = ((fraction == null ? "" : fraction) + "000").substring(0, 3);
        String zone = match.group(4);
        String zonePattern = "";
        if (zone != null) {
            if ("z".equals(zone)) zone = "Z";
            zonePattern = zone.indexOf(':') >= 0 ? "XXX" : (zone.length() == 5 ? "XX" : "X");
        }
        SimpleDateFormat format = new SimpleDateFormat(
                "yyyy-MM-dd'T'HH:mm:ss.SSS" + zonePattern, Locale.US);
        format.setLenient(false);
        String normalized = match.group(1) + "T" + match.group(2) + "." + millis
                + (zone == null ? "" : zone);
        ParsePosition position = new ParsePosition(0);
        Date parsed = format.parse(normalized, position);
        return parsed != null && position.getIndex() == normalized.length() ? parsed.getTime() : 0L;
    }

    private static long parseLocalDateMillis(String raw, int hourOfDay) {
        if (raw == null || raw.isEmpty()) return 0L;
        try {
            SimpleDateFormat format = new SimpleDateFormat("yyyy-MM-dd", Locale.US);
            format.setLenient(false);
            Date parsed = format.parse(raw);
            if (parsed == null) return 0L;
            Calendar calendar = Calendar.getInstance();
            calendar.setTime(parsed);
            calendar.set(Calendar.HOUR_OF_DAY, hourOfDay);
            calendar.set(Calendar.MINUTE, 0);
            calendar.set(Calendar.SECOND, 0);
            calendar.set(Calendar.MILLISECOND, 0);
            return calendar.getTimeInMillis();
        } catch (ParseException ignored) {
            return 0L;
        }
    }
}
