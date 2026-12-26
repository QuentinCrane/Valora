package com.valora.assets;

import android.app.Service;
import android.content.ComponentName;
import android.content.Context;
import android.content.Intent;
import android.content.ServiceConnection;
import android.net.Uri;
import android.os.Build;
import android.os.Bundle;
import android.os.Handler;
import android.os.IBinder;
import android.os.Looper;
import android.os.Message;
import android.os.Messenger;
import android.os.RemoteException;
import android.os.SystemClock;

import com.google.mlkit.common.MlKit;
import com.google.mlkit.common.MlKitException;

import org.json.JSONException;
import org.json.JSONObject;

import java.io.File;
import java.util.concurrent.CompletableFuture;
import java.util.concurrent.ExecutionException;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import java.util.concurrent.Future;
import java.util.concurrent.TimeUnit;
import java.util.concurrent.TimeoutException;
import java.util.concurrent.atomic.AtomicBoolean;
import java.util.concurrent.atomic.AtomicReference;

/** The model's native/GPU runtime has a separate process from the Flutter UI. */
public final class StickerSegmentationService extends Service {
    private static final int PROCESS = 1;
    private static final int CANCEL = 2;
    private static final int COMPLETE = 3;
    private static final long MODEL_BUDGET_MS = 20_000;
    private static boolean initialized;

    private final ExecutorService worker = Executors.newSingleThreadExecutor();
    private final Handler main = new Handler(Looper.getMainLooper(), this::onMessage);
    private final Messenger messenger = new Messenger(main);
    private Future<?> current;
    private String currentId;

    static boolean requiresLocalCutout() {
        return ("ranchu".equals(Build.HARDWARE) || "goldfish".equals(Build.HARDWARE))
                && Build.SUPPORTED_ABIS.length > 0 && Build.SUPPORTED_ABIS[0].startsWith("x86");
    }

    private static synchronized void initializeModel(Context context) {
        if (!initialized) {
            MlKit.initialize(context.getApplicationContext());
            initialized = true;
        }
    }

    @Override
    public IBinder onBind(Intent intent) {
        return messenger.getBinder();
    }

    @Override
    public void onDestroy() {
        worker.shutdownNow();
        super.onDestroy();
    }

    private boolean onMessage(Message message) {
        if (message.what == CANCEL) {
            if (current != null && message.getData().getString("id", "").equals(currentId)) {
                current.cancel(true);
            }
            return true;
        }
        if (message.what != PROCESS || message.replyTo == null) return false;
        Messenger recipient = message.replyTo;
        if (current != null && !current.isDone()) {
            sendReply(recipient, null, "model_busy");
            return true;
        }
        Bundle request = message.getData();
        currentId = request.getString("id");
        current = worker.submit(() -> process(request, recipient));
        return true;
    }

    private void process(Bundle request, Messenger recipient) {
        if (requiresLocalCutout()) {
            sendReply(recipient, null, "x86_emulator_gpu");
            return;
        }
        try {
            initializeModel(this);
            Uri source = Uri.parse(request.getString("source", ""));
            File output = new File(request.getString("output", ""));
            StickerCutoutEngine.Config options =
                    StickerCutoutEngine.Config.forMode(request.getString("mode"));
            JSONObject payload = new StickerCutoutEngine(this, output)
                    .runModel(source, options, request.getLong("deadline"));
            if (!Thread.currentThread().isInterrupted()) sendReply(recipient, payload, "ready");
        } catch (InterruptedException ignored) {
            Thread.currentThread().interrupt();
        } catch (TimeoutException error) {
            sendReply(recipient, null, "model_timeout");
        } catch (ExecutionException error) {
            Throwable cause = error.getCause();
            boolean downloading = cause instanceof MlKitException
                    && ((MlKitException) cause).getErrorCode() == MlKitException.UNAVAILABLE;
            sendReply(recipient, null, downloading ? "model_downloading" : "model_error");
        } catch (Exception | OutOfMemoryError | LinkageError error) {
            sendReply(recipient, null, "model_error");
        }
    }

    private static void sendReply(Messenger recipient, JSONObject payload, String reason) {
        Message message = Message.obtain(null, COMPLETE);
        Bundle data = new Bundle();
        data.putString("payload", payload == null ? null : payload.toString());
        data.putString("reason", reason);
        message.setData(data);
        try {
            recipient.send(message);
        } catch (RemoteException ignored) {
            // The editor has already left or the application process stopped.
        }
    }

    static final class Reply {
        final JSONObject payload;
        final String reason;

        Reply(JSONObject payload, String reason) {
            this.payload = payload;
            this.reason = reason;
        }
    }

    /** Waits on a background thread. The service never transfers bitmaps over Binder. */
    static Reply request(Context context, Uri source, File output, String mode)
            throws InterruptedException {
        long deadline = SystemClock.elapsedRealtime() + MODEL_BUDGET_MS;
        String id = output.getParentFile().getName();
        CompletableFuture<Reply> response = new CompletableFuture<>();
        AtomicReference<Messenger> remote = new AtomicReference<>();
        AtomicBoolean closed = new AtomicBoolean();
        Handler handler = new Handler(Looper.getMainLooper(), message -> {
            if (message.what != COMPLETE || closed.get()) return false;
            Bundle data = message.getData();
            try {
                String raw = data.getString("payload");
                response.complete(new Reply(raw == null ? null : new JSONObject(raw),
                        data.getString("reason", "model_error")));
            } catch (JSONException error) {
                response.complete(new Reply(null, "model_error"));
            }
            return true;
        });
        Messenger recipient = new Messenger(handler);
        ServiceConnection connection = new ServiceConnection() {
            @Override
            public void onServiceConnected(ComponentName name, IBinder binder) {
                Messenger service = new Messenger(binder);
                remote.set(service);
                if (closed.get() || response.isDone()) return;
                Message request = Message.obtain(null, PROCESS);
                request.replyTo = recipient;
                Bundle data = new Bundle();
                data.putString("id", id);
                data.putString("source", source.toString());
                data.putString("output", output.getAbsolutePath());
                data.putString("mode", mode);
                data.putLong("deadline", deadline);
                request.setData(data);
                try {
                    service.send(request);
                    if (closed.get() && !response.isDone()) cancel(service, id);
                } catch (RemoteException error) {
                    onServiceDisconnected(name);
                }
            }

            @Override
            public void onServiceDisconnected(ComponentName name) {
                response.complete(new Reply(null, "model_disconnected"));
            }

            @Override
            public void onBindingDied(ComponentName name) {
                onServiceDisconnected(name);
            }

            @Override
            public void onNullBinding(ComponentName name) {
                onServiceDisconnected(name);
            }
        };

        boolean bound = false;
        try {
            bound = context.bindService(new Intent(context, StickerSegmentationService.class),
                    connection, Context.BIND_AUTO_CREATE);
            if (!bound) return new Reply(null, "model_unavailable");
            long remaining = Math.max(1, deadline - SystemClock.elapsedRealtime());
            return response.get(remaining, TimeUnit.MILLISECONDS);
        } catch (TimeoutException error) {
            return new Reply(null, "model_timeout");
        } catch (ExecutionException | RuntimeException error) {
            return new Reply(null, "model_unavailable");
        } finally {
            closed.set(true);
            Messenger service = remote.get();
            if (!response.isDone() && service != null) cancel(service, id);
            if (bound) context.unbindService(connection);
        }
    }

    private static void cancel(Messenger service, String id) {
        try {
            Message request = Message.obtain(null, CANCEL);
            Bundle data = new Bundle();
            data.putString("id", id);
            request.setData(data);
            service.send(request);
        } catch (RemoteException ignored) {
            // The process has already stopped.
        }
    }
}
