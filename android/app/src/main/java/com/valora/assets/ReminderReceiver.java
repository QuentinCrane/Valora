package com.valora.assets;

import android.app.Notification;
import android.app.NotificationChannel;
import android.app.NotificationManager;
import android.app.PendingIntent;
import android.content.BroadcastReceiver;
import android.content.Context;
import android.content.Intent;
import android.graphics.Color;
import android.net.Uri;
import android.os.Build;

import java.util.List;

public class ReminderReceiver extends BroadcastReceiver {
    public static final String CHANNEL_ID = "valora_asset_reminders";

    @Override
    public void onReceive(Context context, Intent intent) {
        if (intent == null) return;
        String action = intent.getAction();
        if (ReminderScheduler.ACTION_BATCH.equals(action)
                || ReminderScheduler.ACTION_RETRY.equals(action)
                || (ReminderScheduler.ACTION_REMINDER.equals(action)
                    && ReminderScheduler.isBatchMode(context))) {
            Context application = context.getApplicationContext();
            ReminderBroadcastWork.dispatch(this, () -> ReminderScheduler.deliverQueued(application));
            return;
        }
        String title = intent.getStringExtra("title");
        String text = intent.getStringExtra("text");
        String reminderId = intent.getStringExtra("reminderId");
        int notificationId = intent.getIntExtra(
                "notificationId", ReminderScheduler.notificationIdFor(reminderId));
        postOne(context, title, text, reminderId, notificationId);
    }

    private static NotificationManager notificationManager(Context context) {
        NotificationManager manager =
                (NotificationManager) context.getSystemService(Context.NOTIFICATION_SERVICE);
        if (manager == null) return null;
        if (Build.VERSION.SDK_INT >= 26) {
            NotificationChannel channel = new NotificationChannel(CHANNEL_ID, context.getString(R.string.notification_channel_name), NotificationManager.IMPORTANCE_DEFAULT);
            channel.setDescription(context.getString(R.string.notification_channel_desc));
            channel.enableLights(true);
            channel.setLightColor(Color.rgb(124, 198, 242));
            manager.createNotificationChannel(channel);
        }
        return manager;
    }

    private static Notification.Builder notificationBuilder(Context context, int notificationId,
                                                            String title, String text) {
        if (title == null || title.isEmpty()) title = context.getString(R.string.notification_default_title);
        if (text == null || text.isEmpty()) text = context.getString(R.string.notification_default_text);
        Intent open = new Intent(context, MainActivity.class);
        open.setFlags(Intent.FLAG_ACTIVITY_NEW_TASK | Intent.FLAG_ACTIVITY_CLEAR_TOP);
        PendingIntent contentIntent = PendingIntent.getActivity(
                context,
                notificationId,
                open,
                PendingIntent.FLAG_UPDATE_CURRENT | PendingIntent.FLAG_IMMUTABLE);

        Notification.Builder builder = Build.VERSION.SDK_INT >= 26
                ? new Notification.Builder(context, CHANNEL_ID)
                : new Notification.Builder(context);
        builder.setSmallIcon(R.drawable.ic_launcher)
                .setContentTitle(title)
                .setContentText(text)
                .setContentIntent(contentIntent)
                .setAutoCancel(true)
                .setOnlyAlertOnce(true)
                .setShowWhen(true);
        return builder;
    }

    private static boolean postOne(Context context, String title, String text,
                                   String reminderId, int notificationId) {
        NotificationManager manager = notificationManager(context);
        if (manager == null) return false;
        try {
            // Different reminder IDs can share the same 32-bit hash. The tag
            // keeps those notifications distinct without changing alarm IDs.
            manager.notify(reminderId, notificationId,
                    notificationBuilder(context, notificationId, title, text).build());
            return true;
        } catch (SecurityException ignored) {
            // Android 13+ can revoke POST_NOTIFICATIONS between scheduling and delivery.
            return false;
        }
    }

    static boolean postQueued(Context context, List<ReminderScheduler.ReminderSpec> due) {
        if (due.size() <= 20) {
            for (ReminderScheduler.ReminderSpec spec : due) {
                if (!postOne(context, spec.title, spec.body, spec.id, spec.notificationId)) return false;
            }
            return true;
        }
        NotificationManager manager = notificationManager(context);
        if (manager == null) return false;
        ReminderScheduler.ReminderSpec first = due.get(0);
        final String key;
        try {
            key = ReminderBatchStore.keyFor(first);
            if (!ReminderBatchStore.save(context, key, due)) return false;
        } catch (Exception unavailable) {
            // Keep the reminders queued so the complete details can be retried.
            return false;
        }
        String tag = ReminderBatchStore.tagFor(key);
        int notificationId = ReminderScheduler.notificationIdFor(tag);
        String title = context.getString(R.string.notification_bulk_title, due.size());
        Intent details = new Intent(context, ReminderBatchActivity.class)
                .setAction("com.valora.assets.VIEW_REMINDER_BATCH")
                .setData(Uri.parse("valora://reminder-batch/" + key))
                .putExtra(ReminderBatchActivity.EXTRA_BATCH_KEY, key)
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK | Intent.FLAG_ACTIVITY_SINGLE_TOP);
        PendingIntent content = PendingIntent.getActivity(context, notificationId, details,
                PendingIntent.FLAG_UPDATE_CURRENT | PendingIntent.FLAG_IMMUTABLE);
        Notification.InboxStyle style = new Notification.InboxStyle().setBigContentTitle(title);
        int shown = Math.min(5, due.size());
        for (int index = 0; index < shown; index++) style.addLine(due.get(index).body);
        style.setSummaryText(context.getString(R.string.notification_bulk_more, due.size() - shown));
        try {
            manager.notify(tag, notificationId,
                    notificationBuilder(context, notificationId, title, first.body)
                            .setContentIntent(content)
                            .setAutoCancel(false)
                            .setStyle(style).build());
            return true;
        } catch (SecurityException ignored) {
            return false;
        }
    }
}
