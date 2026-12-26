package com.valora.assets;

import android.content.BroadcastReceiver;

import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;

/** Keeps reminder database and notification work off the Android main thread. */
final class ReminderBroadcastWork {
    private static final ExecutorService EXECUTOR = Executors.newSingleThreadExecutor(runnable -> {
        Thread thread = new Thread(runnable, "valora-reminder-broadcast");
        thread.setDaemon(true);
        return thread;
    });

    private ReminderBroadcastWork() {}

    static void dispatch(BroadcastReceiver receiver, Runnable work) {
        BroadcastReceiver.PendingResult pending = receiver.goAsync();
        try {
            EXECUTOR.execute(() -> {
                try {
                    work.run();
                } finally {
                    pending.finish();
                }
            });
        } catch (RuntimeException unavailable) {
            pending.finish();
            throw unavailable;
        }
    }
}
