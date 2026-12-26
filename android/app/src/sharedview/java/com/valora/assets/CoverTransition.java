package com.valora.assets;

import android.animation.ValueAnimator;
import android.app.Activity;
import android.app.ActivityOptions;
import android.content.Intent;
import android.graphics.Bitmap;
import android.graphics.Rect;
import android.os.Bundle;
import android.view.View;
import android.widget.ImageView;
import com.itgsa.animation.sharedview.ViewAnimationConfig;
import com.itgsa.animation.sharedview.ViewAnimationExtras;
import com.itgsa.animation.sharedview.ViewAnimationManager;
import io.flutter.embedding.engine.FlutterEngine;
import io.flutter.plugin.common.MethodCall;
import io.flutter.plugin.common.MethodChannel;
import java.nio.ByteBuffer;
import java.util.Map;

/** A single, transient, in-process cover. No second Flutter engine or file access. */
public final class CoverTransition extends Activity {
    private static Bitmap current;
    private static int session;
    private static final int BACKGROUND = 0xff101821;

    static void register(Activity activity, FlutterEngine engine) {
        new MethodChannel(engine.getDartExecutor().getBinaryMessenger(), "valora/sharedview")
                .setMethodCallHandler((call, result) -> {
                    try {
                        boolean ready = current == null && !activity.isFinishing()
                                && !activity.isDestroyed() && activity.hasWindowFocus()
                                && ValueAnimator.areAnimatorsEnabled()
                                && ViewAnimationManager.isViewAnimationSupported() > 0;
                        if ("supported".equals(call.method)) result.success(ready);
                        else if ("open".equals(call.method)) result.success(ready && open(activity, call));
                        else result.notImplemented();
                    } catch (RuntimeException | LinkageError unavailable) {
                        result.success(false);
                    }
                });
    }

    private static boolean open(Activity activity, MethodCall call) {
        byte[] rgba = call.argument("rgba");
        int side = call.argument("side");
        if (side < 1 || side > 1024 || rgba == null || rgba.length != side * side * 4) return false;
        View root = activity.findViewById(android.R.id.content);
        int x = call.argument("x"), y = call.argument("y"), size = call.argument("size");
        Rect bounds = new Rect(x, y, x + size, y + size);
        if (!new Rect(0, 0, root.getWidth(), root.getHeight()).contains(bounds)) return false;
        Map<String,String> extras = ViewAnimationManager.getViewAnimationExtras();
        String value = extras == null ? null : extras.get(ViewAnimationExtras.EXTRA_BOUNDS);
        int[] location = new int[2];
        String[] parts = value == null ? new String[0] : value.split("\\|");
        if (parts.length > 1 && "WINDOW".equalsIgnoreCase(parts[1].trim())) {
            root.getLocationInWindow(location);
        } else {
            root.getLocationOnScreen(location);
        }
        bounds.offset(location[0], location[1]);
        Bitmap bitmap = Bitmap.createBitmap(side, side, Bitmap.Config.ARGB_8888);
        bitmap.copyPixelsFromBuffer(ByteBuffer.wrap(rgba));
        float radius = size * .24f;
        Bundle config = new ViewAnimationConfig().setRadius(radius).setColor(BACKGROUND).toBundle();
        ActivityOptions options = ViewAnimationManager.makeViewAnimationOptions(
                bitmap, bounds, radius, config, null);
        if (options == null) return false;
        Intent intent = new Intent(activity, CoverTransition.class)
                .putExtra("session", ++session).putExtra("bounds", bounds)
                .putExtra("width", root.getWidth()).putExtra("height", root.getHeight())
                .putExtra("rotation", root.getDisplay().getRotation());
        current = bitmap;
        try {
            activity.startActivity(intent, options.toBundle());
            return true;
        } catch (RuntimeException | LinkageError failure) {
            current = null;
            return false;
        }
    }

    private boolean active() {
        return current != null && getIntent().getIntExtra("session", -1) == session;
    }

    @Override protected void onCreate(Bundle state) {
        super.onCreate(state);
        if (!active()) { super.finish(); return; }
        ImageView cover = new ImageView(this);
        cover.setBackgroundColor(BACKGROUND);
        cover.setImageBitmap(current);
        cover.setScaleType(ImageView.ScaleType.FIT_CENTER);
        cover.setContentDescription(getString(android.R.string.cancel));
        cover.setOnClickListener(view -> finish());
        setContentView(cover);
    }

    @Override public void finish() {
        Intent intent = getIntent();
        View root = findViewById(android.R.id.content);
        if (!isFinishing() && active() && root != null && root.isAttachedToWindow()
                && root.getWidth() == intent.getIntExtra("width", -1)
                && root.getHeight() == intent.getIntExtra("height", -1)
                && root.getDisplay().getRotation() == intent.getIntExtra("rotation", -1)) {
            try {
                Rect bounds = intent.getParcelableExtra("bounds");
                ViewAnimationManager.overrideViewAnimationTransition(this,
                        new ViewAnimationConfig().setBounds(bounds).toBundle());
            } catch (RuntimeException | LinkageError ignored) {
                // Continue with Android's default return transition.
            }
        }
        super.finish();
    }

    @Override protected void onDestroy() {
        if (!isChangingConfigurations() && active()) current = null;
        super.onDestroy();
    }
}
