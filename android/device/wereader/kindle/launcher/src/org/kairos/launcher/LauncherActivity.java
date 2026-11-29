package org.kairos.launcher;

import android.app.Activity;
import android.content.ActivityNotFoundException;
import android.content.BroadcastReceiver;
import android.content.ComponentName;
import android.content.Context;
import android.content.Intent;
import android.content.IntentFilter;
import android.content.SharedPreferences;
import android.content.pm.ActivityInfo;
import android.content.pm.ApplicationInfo;
import android.content.pm.PackageManager;
import android.content.pm.ResolveInfo;
import android.graphics.Color;
import android.graphics.PixelFormat;
import android.graphics.Typeface;
import android.graphics.drawable.ColorDrawable;
import android.graphics.drawable.StateListDrawable;
import android.os.Bundle;
import android.os.SystemClock;
import android.text.TextUtils;
import android.util.Log;
import android.view.Gravity;
import android.view.View;
import android.view.ViewGroup;
import android.view.ViewTreeObserver;
import android.view.WindowManager;
import android.widget.BaseAdapter;
import android.widget.Button;
import android.widget.FrameLayout;
import android.widget.ImageView;
import android.widget.LinearLayout;
import android.widget.ListView;
import android.widget.TextView;
import java.text.Collator;
import java.util.ArrayList;
import java.util.Collections;
import java.util.Comparator;
import java.util.HashSet;
import java.util.HashMap;
import java.util.List;

/** Software-rendered home; the host owns the shared Android session lifetime. */
public final class LauncherActivity extends Activity {
    private final CatalogState catalog = new CatalogState();
    private List<Entry> snapshot;
    private ListView apps;
    private TextView status;
    private TextView empty;
    private AppAdapter adapter;
    private SharedPreferences launches;
    private int launchEpoch;
    private boolean launching, resumed, destroyed, receiverRegistered, rowsDetached;
    private String error;

    private static final class Entry {
        final ComponentName component;
        final String label, version;
        Entry(ComponentName component, String label, String version) {
            this.component = component;
            this.label = label;
            this.version = version;
        }
    }

    private final BroadcastReceiver changes = new BroadcastReceiver() {
        @Override public void onReceive(Context context, Intent intent) {
            // Replacement has a following ADDED/REPLACED event with the final
            // package state; do not temporarily remove its row mid-update.
            if (Intent.ACTION_PACKAGE_REMOVED.equals(intent.getAction()) &&
                    intent.getBooleanExtra(Intent.EXTRA_REPLACING, false)) return;
            catalog.invalidate();
            error = null;
            refreshCatalog();
        }
    };

    private int dp(int value) {
        return Math.round(value * getResources().getDisplayMetrics().density);
    }

    private TextView text(String value, int size) {
        TextView view = new TextView(this);
        view.setText(value);
        view.setTextSize(size);
        view.setTextColor(Color.BLACK);
        return view;
    }

    @Override public void onCreate(Bundle saved) {
        super.onCreate(saved);
        launches = getSharedPreferences("recent-launches", MODE_PRIVATE);
        getWindow().setFlags(WindowManager.LayoutParams.FLAG_FULLSCREEN,
                WindowManager.LayoutParams.FLAG_FULLSCREEN);
        getWindow().setFormat(PixelFormat.RGB_565);
        getWindow().setBackgroundDrawable(new ColorDrawable(Color.WHITE));
        LinearLayout root = new LinearLayout(this);
        root.setOrientation(LinearLayout.VERTICAL);
        root.setPadding(dp(24), dp(32), dp(24), dp(24));
        root.setBackgroundColor(Color.WHITE);
        LinearLayout header = new LinearLayout(this);
        header.setGravity(Gravity.CENTER_VERTICAL);
        ImageView logo = new ImageView(this);
        logo.setImageResource(R.drawable.kairos_logo);
        logo.setImportantForAccessibility(View.IMPORTANT_FOR_ACCESSIBILITY_NO);
        header.addView(logo, new LinearLayout.LayoutParams(dp(72), dp(72)));
        TextView title = text("Kairos", 34);
        title.setTypeface(Typeface.SERIF);
        LinearLayout.LayoutParams titleParams = new LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.WRAP_CONTENT, LinearLayout.LayoutParams.WRAP_CONTENT);
        titleParams.leftMargin = dp(16);
        header.addView(title, titleParams);
        root.addView(header, new LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT, dp(96)));
        status = text("Loading applications...", 16);
        status.setMaxLines(2);
        status.setEllipsize(TextUtils.TruncateAt.END);
        status.setPadding(0, dp(16), 0, dp(24));
        root.addView(status);

        FrameLayout listArea = new FrameLayout(this);
        apps = new ListView(this);
        apps.setId(R.id.kairos_apps);
        apps.setOverScrollMode(View.OVER_SCROLL_NEVER);
        apps.setScrollingCacheEnabled(false);
        apps.setDivider(new ColorDrawable(Color.BLACK));
        apps.setDividerHeight(dp(1));
        adapter = new AppAdapter();
        apps.setAdapter(adapter);
        listArea.addView(apps, new FrameLayout.LayoutParams(
                FrameLayout.LayoutParams.MATCH_PARENT, FrameLayout.LayoutParams.MATCH_PARENT));
        empty = text("", 18);
        empty.setPadding(dp(16), dp(24), dp(16), 0);
        listArea.addView(empty, new FrameLayout.LayoutParams(
                FrameLayout.LayoutParams.MATCH_PARENT, FrameLayout.LayoutParams.WRAP_CONTENT));
        apps.setEmptyView(empty);
        root.addView(listArea, new LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT, 0, 1));
        Button manage = new Button(this);
        manage.setText("Manage apps");
        manage.setAllCaps(false);
        manage.setOnClickListener(new View.OnClickListener() {
            @Override public void onClick(View view) {
                startActivity(new Intent(LauncherActivity.this, ManagerActivity.class));
            }
        });
        root.addView(manage, new LinearLayout.LayoutParams(-1, dp(56)));
        TextView hint = text("Swipe down from the top edge to switch apps or exit.", 14);
        hint.setPadding(0, dp(24), 0, 0);
        root.addView(hint);
        setContentView(root);

        IntentFilter packages = new IntentFilter();
        packages.addAction(Intent.ACTION_PACKAGE_ADDED);
        packages.addAction(Intent.ACTION_PACKAGE_REMOVED);
        packages.addAction(Intent.ACTION_PACKAGE_REPLACED);
        packages.addAction(Intent.ACTION_PACKAGE_CHANGED);
        packages.addDataScheme("package");
        registerReceiver(changes, packages);
        receiverRegistered = true;
        IntentFilter configuration = new IntentFilter();
        configuration.addAction(Intent.ACTION_LOCALE_CHANGED);
        configuration.addAction(Intent.ACTION_EXTERNAL_APPLICATIONS_AVAILABLE);
        configuration.addAction(Intent.ACTION_EXTERNAL_APPLICATIONS_UNAVAILABLE);
        configuration.addAction(Intent.ACTION_PACKAGES_SUSPENDED);
        configuration.addAction(Intent.ACTION_PACKAGES_UNSUSPENDED);
        registerReceiver(changes, configuration);
    }

    @Override protected void onResume() {
        super.onResume();
        resumed = true;
        launching = false;
        error = null;
        if (rowsDetached) {
            apps.setAdapter(adapter);
            rowsDetached = false;
        }
        setAppButtonsEnabled(true);
        if (catalog.valid() && snapshot != null) {
            bindCatalog(-1);
            Log.i("Kairos", "KAIROS_CATALOG_REUSED count=" + snapshot.size() +
                    " queries=" + catalog.queryCount() + " rows_created_total=" + adapter.rowsCreated);
        } else {
            showStatus();
            refreshCatalog();
        }
    }

    @Override protected void onPause() {
        resumed = false;
        launchEpoch++;
        super.onPause();
    }

    @Override protected void onDestroy() {
        destroyed = true;
        catalog.close();
        if (receiverRegistered) unregisterReceiver(changes);
        super.onDestroy();
    }

    @Override public void onTrimMemory(int level) {
        super.onTrimMemory(level);
        if (!resumed && level >= TRIM_MEMORY_BACKGROUND) {
            catalog.invalidate();
            snapshot = null;
            apps.setAdapter(null);
            adapter.entries = Collections.emptyList();
            rowsDetached = true;
            Log.i("Kairos", "KAIROS_CATALOG_TRIM level=" + level);
        }
    }

    @Override public void onLowMemory() {
        super.onLowMemory();
        onTrimMemory(TRIM_MEMORY_COMPLETE);
    }

    private void refreshCatalog() {
        if (destroyed || !resumed || launching) return;
        if (catalog.valid() && snapshot != null) { bindCatalog(-1); return; }
        final long token = catalog.begin();
        if (token == 0) return;
        error = null;
        showStatus();
        new Thread(new Runnable() {
            @Override public void run() {
                long started = SystemClock.elapsedRealtime();
                List<Entry> result = null;
                RuntimeException failure = null;
                try { result = readApps(); }
                catch (RuntimeException caught) { failure = caught; }
                final long queryMs = SystemClock.elapsedRealtime() - started;
                final List<Entry> entries = result;
                final RuntimeException queryFailure = failure;
                runOnUiThread(new Runnable() {
                    @Override public void run() {
                        if (destroyed) return;
                        boolean current = catalog.current(token);
                        boolean accepted = catalog.finish(token, queryFailure == null);
                        Log.i("Kairos", "KAIROS_CATALOG_QUERY token=" + token + " query_ms=" + queryMs +
                                " accepted=" + (accepted ? 1 : 0));
                        if (!current) { refreshCatalog(); return; }
                        if (!accepted) {
                            error = "Unable to load applications. Tap to retry.";
                            showStatus();
                            return;
                        }
                        if (!sameEntries(snapshot, entries)) snapshot = entries;
                        error = null;
                        if (resumed && !launching) bindCatalog(queryMs);
                    }
                });
            }
        }, "kairos-app-list").start();
    }

    private void showStatus() {
        if (launching) return;
        status.setOnClickListener(null);
        setTextIfChanged(empty, snapshot == null ? "" : "Your installed apps will appear here.");
        if (error != null) {
            setTextIfChanged(status, error);
            status.setOnClickListener(new View.OnClickListener() {
                @Override public void onClick(View view) {
                    catalog.invalidate();
                    refreshCatalog();
                }
            });
        } else setTextIfChanged(status, snapshot == null ? "Loading applications..." :
                snapshot.isEmpty() ? "No apps yet." : snapshot.size() +
                (snapshot.size() == 1 ? " application" : " applications"));
    }

    private static void setTextIfChanged(TextView view, String value) {
        if (!TextUtils.equals(view.getText(), value)) view.setText(value);
    }

    private static boolean sameEntries(List<Entry> a, List<Entry> b) {
        if (a == b) return true;
        if (a == null || b == null || a.size() != b.size()) return false;
        for (int index = 0; index < a.size(); index++) {
            if (!a.get(index).component.equals(b.get(index).component) ||
                    !a.get(index).label.equals(b.get(index).label) ||
                    !a.get(index).version.equals(b.get(index).version)) return false;
        }
        return true;
    }

    private void bindCatalog(long queryMs) {
        long started = SystemClock.elapsedRealtime();
        boolean changed = adapter.entries != snapshot;
        if (changed) {
            int position = apps.getFirstVisiblePosition();
            Entry anchor = position < adapter.entries.size() ? adapter.entries.get(position) : null;
            int top = apps.getChildCount() == 0 ? 0 : apps.getChildAt(0).getTop();
            adapter.entries = snapshot;
            adapter.notifyDataSetChanged();
            if (anchor != null) {
                int selected = Math.min(position, Math.max(0, snapshot.size() - 1));
                for (int index = 0; index < snapshot.size(); index++) {
                    if (anchor.component.equals(snapshot.get(index).component)) { selected = index; break; }
                }
                apps.setSelectionFromTop(selected, top);
            }
        }
        for (int index = 0; index < apps.getChildCount(); index++) {
            View row = apps.getChildAt(index);
            if (row instanceof AppRow && row.getTag() instanceof Entry) {
                ((AppRow) row).bind((Entry) row.getTag());
            }
        }
        showStatus();
        Log.i("Kairos", "KAIROS_CATALOG_BOUND count=" + snapshot.size() + " query_ms=" + queryMs +
                " bind_ms=" + (SystemClock.elapsedRealtime() - started) +
                " notify=" + (changed ? 1 : 0) + " rows_created_total=" + adapter.rowsCreated);
    }

    private List<Entry> readApps() {
        PackageManager pm = getPackageManager();
        Intent query = new Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_LAUNCHER);
        List<ResolveInfo> resolved = pm.queryIntentActivities(query, 0);
        ArrayList<Entry> entries = new ArrayList<Entry>();
        HashSet<ComponentName> seen = new HashSet<ComponentName>();
        HashMap<String, String> versions = new HashMap<String, String>();
        for (ResolveInfo result : resolved) {
            ActivityInfo info = result.activityInfo;
            if (info == null || info.applicationInfo == null || !info.exported ||
                    !info.enabled || !info.applicationInfo.enabled ||
                    getPackageName().equals(info.packageName)) continue;
            int flags = info.applicationInfo.flags;
            if ((flags & ApplicationInfo.FLAG_SUSPENDED) != 0 ||
                    ((flags & ApplicationInfo.FLAG_SYSTEM) != 0 &&
                    (flags & ApplicationInfo.FLAG_UPDATED_SYSTEM_APP) == 0)) continue;
            if (info.permission != null &&
                    checkSelfPermission(info.permission) != PackageManager.PERMISSION_GRANTED) continue;
            ComponentName component = new ComponentName(info.packageName, info.name);
            if (!seen.add(component)) continue;
            String version = versions.get(info.packageName);
            if (version == null) {
                try { version = AppDetails.version(pm.getPackageInfo(info.packageName, 0).versionName); }
                catch (PackageManager.NameNotFoundException removed) { version = ""; }
                versions.put(info.packageName, version);
            }
            entries.add(new Entry(component,
                    CatalogLabels.normalize(result.loadLabel(pm), info.packageName), version));
        }
        final Collator collator = Collator.getInstance();
        Collections.sort(entries, new Comparator<Entry>() {
            @Override public int compare(Entry a, Entry b) {
                int order = collator.compare(a.label, b.label);
                return order != 0 ? order : a.component.flattenToString().compareTo(
                        b.component.flattenToString());
            }
        });
        return Collections.unmodifiableList(entries);
    }

    private final class AppRow extends LinearLayout {
        final TextView title = text("", 22);
        final TextView detail = text("", 14);
        AppRow() {
            super(LauncherActivity.this);
            setOrientation(LinearLayout.VERTICAL);
            setGravity(Gravity.CENTER_VERTICAL);
            setPadding(dp(16), dp(18), dp(16), dp(18));
            setMinimumHeight(dp(96));
            setClickable(true);
            setFocusable(true);
            setImportantForAccessibility(View.IMPORTANT_FOR_ACCESSIBILITY_YES);
            title.setMaxLines(2);
            title.setEllipsize(TextUtils.TruncateAt.END);
            detail.setTextColor(Color.rgb(80, 80, 80));
            detail.setMaxLines(2);
            detail.setEllipsize(TextUtils.TruncateAt.END);
            title.setImportantForAccessibility(View.IMPORTANT_FOR_ACCESSIBILITY_NO);
            detail.setImportantForAccessibility(View.IMPORTANT_FOR_ACCESSIBILITY_NO);
            addView(title);
            LinearLayout.LayoutParams metadata = new LinearLayout.LayoutParams(
                    LinearLayout.LayoutParams.MATCH_PARENT, LinearLayout.LayoutParams.WRAP_CONTENT);
            metadata.topMargin = dp(6);
            addView(detail, metadata);
            StateListDrawable background = new StateListDrawable();
            background.addState(new int[] {android.R.attr.state_pressed}, new ColorDrawable(Color.LTGRAY));
            background.addState(new int[0], new ColorDrawable(Color.WHITE));
            setBackground(background);
            setOnClickListener(new View.OnClickListener() {
                @Override public void onClick(View view) { launch((Entry) view.getTag()); }
            });
        }
        @Override public CharSequence getAccessibilityClassName() { return Button.class.getName(); }
        void bind(Entry entry) {
            long last;
            try { last = launches.getLong(entry.component.flattenToString(), 0); }
            catch (ClassCastException invalid) { last = 0; }
            String metadata = AppDetails.line(entry.version, last, System.currentTimeMillis());
            setTextIfChanged(title, entry.label);
            setTextIfChanged(detail, metadata);
            setTag(entry);
            String description = entry.label + ". " + metadata;
            if (!TextUtils.equals(getContentDescription(), description)) setContentDescription(description);
            setEnabled(!launching);
        }
    }

    private final class AppAdapter extends BaseAdapter {
        List<Entry> entries = Collections.emptyList();
        int rowsCreated;
        @Override public int getCount() { return entries.size(); }
        @Override public Entry getItem(int position) { return entries.get(position); }
        @Override public long getItemId(int position) { return position; }
        @Override public View getView(int position, View recycled, ViewGroup parent) {
            AppRow row;
            if (recycled instanceof AppRow) row = (AppRow) recycled;
            else {
                row = new AppRow();
                rowsCreated++;
                Log.i("Kairos", "KAIROS_ROW_CREATED total=" + rowsCreated);
            }
            row.bind(getItem(position));
            return row;
        }
    }

    private void launch(Entry entry) {
        if (launching) return;
        launching = true;
        final int request = ++launchEpoch;
        final Entry selected = entry;
        status.setText("Opening " + entry.label + "...");
        status.setOnClickListener(null);
        setAppButtonsEnabled(false);
        apps.getViewTreeObserver().addOnDrawListener(new ViewTreeObserver.OnDrawListener() {
            boolean posted;
            @Override public void onDraw() {
                if (posted) return;
                posted = true;
                final ViewTreeObserver.OnDrawListener listener = this;
                apps.post(new Runnable() {
                    @Override public void run() {
                        ViewTreeObserver observer = apps.getViewTreeObserver();
                        if (observer.isAlive()) observer.removeOnDrawListener(listener);
                        if (request != launchEpoch || !launching || isFinishing()) return;
                        Log.i("Kairos", "KAIROS_APP_HANDOFF after_loading_draw");
                        startEntry(selected);
                    }
                });
            }
        });
        apps.invalidate();
    }

    private void setAppButtonsEnabled(boolean enabled) {
        apps.setEnabled(enabled);
        for (int index = 0; index < apps.getChildCount(); index++) apps.getChildAt(index).setEnabled(enabled);
    }

    private void startEntry(Entry entry) {
        try {
            startActivity(new Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_LAUNCHER)
                    .setComponent(entry.component).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK |
                            Intent.FLAG_ACTIVITY_RESET_TASK_IF_NEEDED));
            // Accepted launch requests only; other launchers and old use are unknown.
            launches.edit().putLong(entry.component.flattenToString(),
                    System.currentTimeMillis()).apply();
        } catch (ActivityNotFoundException | SecurityException failure) {
            launching = false;
            setAppButtonsEnabled(true);
            catalog.invalidate();
            error = "Unable to open this application. Tap to refresh.";
            showStatus();
        }
    }

    @Override public void onBackPressed() {
        // Session exit is explicit in the host-controlled pull-down menu.
    }
}
