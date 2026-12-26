package com.valora.assets;

import android.app.Activity;
import android.app.NotificationManager;
import android.content.Context;
import android.content.Intent;
import android.content.res.Configuration;
import android.os.Bundle;
import android.util.TypedValue;
import android.view.Gravity;
import android.view.View;
import android.view.ViewGroup;
import android.widget.BaseAdapter;
import android.widget.Button;
import android.widget.FrameLayout;
import android.widget.ImageButton;
import android.widget.LinearLayout;
import android.widget.ListView;
import android.widget.ProgressBar;
import android.widget.TextView;

import androidx.core.graphics.Insets;
import androidx.core.view.ViewCompat;
import androidx.core.view.WindowCompat;
import androidx.core.view.WindowInsetsCompat;
import androidx.core.view.WindowInsetsControllerCompat;

import java.util.List;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;

/** Displays the complete private snapshot behind a summary notification. */
public class ReminderBatchActivity extends Activity {
    static final String EXTRA_BATCH_KEY = "reminderBatchKey";
    private final ExecutorService loader = Executors.newSingleThreadExecutor();
    private FrameLayout content;
    private TextView title;
    private String loadedKey;
    private int requestGeneration;
    private boolean hasResumed;

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        setTheme(R.style.NormalTheme);
        super.onCreate(savedInstanceState);
        WindowCompat.setDecorFitsSystemWindows(getWindow(), false);
        boolean night = (getResources().getConfiguration().uiMode
                & Configuration.UI_MODE_NIGHT_MASK) == Configuration.UI_MODE_NIGHT_YES;
        WindowInsetsControllerCompat systemBars = WindowCompat.getInsetsController(
                getWindow(), getWindow().getDecorView());
        systemBars.setAppearanceLightStatusBars(!night);
        systemBars.setAppearanceLightNavigationBars(!night);

        LinearLayout root = new LinearLayout(this);
        root.setOrientation(LinearLayout.VERTICAL);
        ViewCompat.setOnApplyWindowInsetsListener(root, (view, insets) -> {
            Insets bars = insets.getInsets(WindowInsetsCompat.Type.systemBars()
                    | WindowInsetsCompat.Type.displayCutout());
            view.setPadding(bars.left, bars.top, bars.right, bars.bottom);
            return insets;
        });

        LinearLayout toolbar = new LinearLayout(this);
        toolbar.setGravity(Gravity.CENTER_VERTICAL);
        toolbar.setPadding(dp(8), dp(4), dp(8), dp(4));
        ImageButton back = new ImageButton(this, null, android.R.attr.borderlessButtonStyle);
        back.setImageResource(R.drawable.ic_reminder_back);
        back.setContentDescription(getString(R.string.notification_bulk_back));
        back.setOnClickListener(view -> finish());
        toolbar.addView(back, new LinearLayout.LayoutParams(dp(48), dp(48)));
        title = new TextView(this);
        title.setText(R.string.notification_default_title);
        title.setTextSize(TypedValue.COMPLEX_UNIT_SP, 20);
        ViewCompat.setAccessibilityHeading(title, true);
        toolbar.addView(title, new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1));
        Button openApp = new Button(this, null, android.R.attr.borderlessButtonStyle);
        openApp.setText(R.string.notification_bulk_open_app);
        openApp.setMinHeight(dp(48));
        openApp.setOnClickListener(view -> {
            Intent open = new Intent(this, MainActivity.class)
                    .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK | Intent.FLAG_ACTIVITY_CLEAR_TOP);
            startActivity(open);
        });
        toolbar.addView(openApp);
        root.addView(toolbar);
        content = new FrameLayout(this);
        root.addView(content, new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, 0, 1));
        setContentView(root);
        ViewCompat.requestApplyInsets(root);
        loadBatch(getIntent());
    }

    @Override
    protected void onNewIntent(Intent intent) {
        super.onNewIntent(intent);
        setIntent(intent);
        loadBatch(intent);
    }

    @Override
    protected void onResume() {
        super.onResume();
        // The main app may have reset its data while this screen was behind it.
        if (hasResumed) loadBatch(getIntent());
        hasResumed = true;
    }

    private void loadBatch(Intent intent) {
        final int generation = ++requestGeneration;
        final String key = intent == null ? null : intent.getStringExtra(EXTRA_BATCH_KEY);
        int first = -1;
        int top = 0;
        if (key != null && key.equals(loadedKey) && content.getChildCount() > 0
                && content.getChildAt(0) instanceof ListView) {
            ListView list = (ListView) content.getChildAt(0);
            first = list.getFirstVisiblePosition();
            View row = list.getChildAt(0);
            top = row == null ? 0 : row.getTop();
        }
        final int previousFirst = first;
        final int previousTop = top;
        loadedKey = null;
        title.setText(R.string.notification_default_title);
        content.removeAllViews();
        ProgressBar progress = new ProgressBar(this);
        progress.setContentDescription(getString(R.string.notification_bulk_loading));
        content.addView(progress, new FrameLayout.LayoutParams(
                ViewGroup.LayoutParams.WRAP_CONTENT, ViewGroup.LayoutParams.WRAP_CONTENT, Gravity.CENTER));
        loader.execute(() -> {
            List<ReminderScheduler.ReminderSpec> reminders = null;
            try {
                reminders = ReminderBatchStore.load(getApplicationContext(), key);
            } catch (Exception ignored) {
                // The original data remains untouched; show a recoverable empty state.
            }
            final List<ReminderScheduler.ReminderSpec> loaded = reminders;
            runOnUiThread(() -> {
                if (isFinishing() || isDestroyed() || generation != requestGeneration) return;
                content.removeAllViews();
                if (loaded == null) {
                    TextView unavailable = new TextView(this);
                    unavailable.setText(R.string.notification_bulk_unavailable);
                    unavailable.setGravity(Gravity.CENTER);
                    unavailable.setPadding(dp(24), dp(24), dp(24), dp(24));
                    content.addView(unavailable, new FrameLayout.LayoutParams(
                            ViewGroup.LayoutParams.MATCH_PARENT,
                            ViewGroup.LayoutParams.WRAP_CONTENT, Gravity.CENTER));
                    return;
                }
                loadedKey = key;
                title.setText(getString(R.string.notification_bulk_title, loaded.size()));
                ListView list = new ListView(this);
                list.setId(android.R.id.list);
                list.setAdapter(new ReminderAdapter(loaded));
                list.setFastScrollEnabled(loaded.size() > 50);
                if (previousFirst >= 0) list.setSelectionFromTop(previousFirst, previousTop);
                content.addView(list, new FrameLayout.LayoutParams(
                        ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.MATCH_PARENT));
            });
        });
    }

    @Override
    protected void onDestroy() {
        requestGeneration++;
        loader.shutdownNow();
        if (isFinishing() && loadedKey != null) {
            NotificationManager manager =
                    (NotificationManager) getSystemService(Context.NOTIFICATION_SERVICE);
            String tag = ReminderBatchStore.tagFor(loadedKey);
            if (manager != null) manager.cancel(tag, ReminderScheduler.notificationIdFor(tag));
        }
        super.onDestroy();
    }

    private int dp(int value) {
        return Math.round(value * getResources().getDisplayMetrics().density);
    }

    private final class ReminderAdapter extends BaseAdapter {
        private final List<ReminderScheduler.ReminderSpec> reminders;

        ReminderAdapter(List<ReminderScheduler.ReminderSpec> reminders) {
            this.reminders = reminders;
        }

        @Override public int getCount() { return reminders.size(); }
        @Override public Object getItem(int position) { return reminders.get(position); }
        @Override public long getItemId(int position) { return position; }

        @Override
        public View getView(int position, View recycled, ViewGroup parent) {
            TextView text = recycled instanceof TextView ? (TextView) recycled : new TextView(parent.getContext());
            text.setTextSize(TypedValue.COMPLEX_UNIT_SP, 16);
            text.setPadding(dp(20), dp(14), dp(20), dp(14));
            text.setMinHeight(dp(56));
            text.setGravity(Gravity.CENTER_VERTICAL);
            String body = reminders.get(position).body;
            text.setText(body == null || body.isEmpty()
                    ? getString(R.string.notification_default_text) : body);
            return text;
        }
    }
}
