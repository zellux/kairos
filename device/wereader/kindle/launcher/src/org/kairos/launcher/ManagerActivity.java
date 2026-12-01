package org.kairos.launcher;

import android.app.Activity;
import android.content.ActivityNotFoundException;
import android.content.Intent;
import android.content.pm.ApplicationInfo;
import android.content.pm.IPackageStatsObserver;
import android.content.pm.PackageInfo;
import android.content.pm.PackageManager;
import android.content.pm.PackageStats;
import android.content.pm.Signature;
import android.graphics.Color;
import android.graphics.PixelFormat;
import android.graphics.Typeface;
import android.graphics.drawable.ColorDrawable;
import android.net.Uri;
import android.os.Bundle;
import android.os.Build;
import android.os.Environment;
import android.os.Handler;
import android.os.Looper;
import android.os.StatFs;
import android.os.SystemClock;
import android.provider.Settings;
import android.text.TextUtils;
import android.util.Log;
import android.view.View;
import android.view.ViewGroup;
import android.view.WindowManager;
import android.widget.ArrayAdapter;
import android.widget.Button;
import android.widget.LinearLayout;
import android.widget.ListView;
import android.widget.ScrollView;
import android.widget.TextView;
import java.io.File;
import java.io.IOException;
import java.security.MessageDigest;
import java.util.Arrays;
import java.util.HashSet;
import java.util.ArrayList;
import java.util.List;

/** Small on-demand manager. Android owns install/uninstall confirmation. */
public final class ManagerActivity extends Activity {
    private static final int UNINSTALL = 101, INSTALL = 102;
    private LinearLayout root, content;
    private String page = "home", selected, message, removing;
    private String apkName, installing;
    private int installingVersion;
    private volatile int generation;
    private final LatestQuery queries = new LatestQuery();
    private final Handler storageCallbacks = new Handler(Looper.getMainLooper());
    private Runnable storageTimeout;
    private boolean resumed;

    private int dp(int value) { return Math.round(value * getResources().getDisplayMetrics().density); }
    private TextView text(String value, int size) {
        TextView text = new TextView(this);
        text.setText(value);
        text.setTextSize(size);
        text.setTextColor(Color.BLACK);
        text.setPadding(0, dp(8), 0, dp(8));
        return text;
    }
    private void action(String label, final Runnable run) {
        Button button = new Button(this);
        button.setText(label);
        button.setAllCaps(false);
        button.setTextSize(18);
        button.setMinHeight(dp(56));
        button.setOnClickListener(new View.OnClickListener() {
            @Override public void onClick(View view) { run.run(); }
        });
        content.addView(button, new LinearLayout.LayoutParams(-1, -2));
    }
    private void layout(String title, boolean scroll) {
        generation++;
        clearStorageTimeout();
        queries.discardPending();
        root = new LinearLayout(this);
        root.setOrientation(LinearLayout.VERTICAL);
        root.setBackgroundColor(Color.WHITE);
        root.setPadding(dp(24), dp(16), dp(24), dp(16));
        TextView heading = text(title, 28);
        heading.setTypeface(Typeface.SERIF);
        root.addView(heading);
        if (message != null) root.addView(text(message, 16));
        content = new LinearLayout(this);
        content.setOrientation(LinearLayout.VERTICAL);
        if (scroll) {
            ScrollView view = new ScrollView(this);
            view.setFillViewport(true);
            view.addView(content);
            root.addView(view, new LinearLayout.LayoutParams(-1, 0, 1));
        } else root.addView(content, new LinearLayout.LayoutParams(-1, 0, 1));
        Button back = new Button(this);
        back.setText("home".equals(page) ? "Back to apps" : "Back");
        back.setAllCaps(false);
        back.setOnClickListener(new View.OnClickListener() {
            @Override public void onClick(View view) { onBackPressed(); }
        });
        root.addView(back, new LinearLayout.LayoutParams(-1, dp(56)));
        setContentView(root);
    }
    @Override public void onCreate(Bundle state) {
        super.onCreate(state);
        if (state != null) {
            page = state.getString("page", "home");
            selected = state.getString("selected");
            removing = state.getString("removing");
            message = state.getString("message");
            apkName = state.getString("apkName");
            installing = state.getString("installing");
            installingVersion = state.getInt("installingVersion");
        }
        getWindow().setFlags(WindowManager.LayoutParams.FLAG_FULLSCREEN, WindowManager.LayoutParams.FLAG_FULLSCREEN);
        getWindow().setFormat(PixelFormat.RGB_565);
        getWindow().setBackgroundDrawable(new ColorDrawable(Color.WHITE));
    }
    @Override protected void onResume() { super.onResume(); resumed = true; render(); }
    @Override protected void onPause() {
        resumed = false;
        generation++;
        clearStorageTimeout();
        queries.discardPending();
        super.onPause();
    }
    @Override protected void onDestroy() { clearStorageTimeout(); queries.close(); super.onDestroy(); }
    private void clearStorageTimeout() {
        if (storageTimeout != null) {
            storageCallbacks.removeCallbacks(storageTimeout);
            storageTimeout = null;
        }
    }
    @Override protected void onSaveInstanceState(Bundle out) {
        out.putString("page", page); out.putString("selected", selected);
        out.putString("removing", removing); out.putString("message", message);
        out.putString("apkName", apkName); out.putString("installing", installing);
        out.putInt("installingVersion", installingVersion);
        super.onSaveInstanceState(out);
    }
    private boolean current(int token) { return resumed && !isFinishing() && token == generation; }
    private void navigate(String to) { page = to; message = null; render(); }
    private void render() {
        if ("apps".equals(page)) applications();
        else if ("details".equals(page) && selected != null) details();
        else if ("inbox".equals(page)) inbox();
        else if ("apk".equals(page) && apkName != null) inspectApk();
        else { page = "home"; home(); }
    }
    private void storage(String title, File path) {
        try {
            StatFs fs = new StatFs(path.getPath());
            content.addView(text(title + "\n" + StorageSizes.format(fs.getAvailableBytes()) +
                    " available of " + StorageSizes.format(fs.getTotalBytes()), 18));
        } catch (IllegalArgumentException unavailable) { content.addView(text(title + "\nUnavailable", 18)); }
    }
    private void home() {
        layout("App manager", true);
        storage("Android storage", Environment.getDataDirectory());
        storage("Kindle storage", ApkFiles.INBOX);
        content.addView(text("Apps, downloads and reading data share Android storage. Kindle free space does not enlarge it automatically.", 15));
        action("Install an APK", new Runnable() { @Override public void run() { navigate("inbox"); } });
        action("Manage installed apps", new Runnable() { @Override public void run() { navigate("apps"); } });
        action("Refresh storage", new Runnable() { @Override public void run() { render(); } });
    }
    private boolean manageable(PackageInfo info) {
        return info != null && info.applicationInfo != null && !getPackageName().equals(info.packageName) &&
                (info.applicationInfo.flags & (ApplicationInfo.FLAG_SYSTEM | ApplicationInfo.FLAG_UPDATED_SYSTEM_APP)) == 0;
    }
    private String label(PackageInfo info) {
        return CatalogLabels.normalize(info.applicationInfo.loadLabel(getPackageManager()), info.packageName);
    }
    private String versionName(PackageInfo info) {
        String version = AppDetails.version(info.versionName);
        return version.isEmpty() ? "unavailable" : version;
    }
    private void applications() {
        layout("Installed apps", false);
        final int token = generation;
        final TextView loading = text("Loading applications...", 18);
        content.addView(loading);
        queries.submit(new Runnable() {
            @Override public void run() {
                if (token != generation) return;
                final long started = SystemClock.elapsedRealtime();
                final ArrayList<ManagedApp> installed = new ArrayList<ManagedApp>();
                try {
                    for (PackageInfo info : getPackageManager().getInstalledPackages(0)) {
                        if (token != generation) return;
                        if (manageable(info)) installed.add(new ManagedApp(info.packageName,
                                info.applicationInfo.loadLabel(getPackageManager()), info.versionName));
                    }
                    ManagedApp.sort(installed);
                    Log.i("Kairos", "KAIROS_MANAGED_QUERY count=" + installed.size() +
                            " label_loads=" + installed.size() + " query_ms=" +
                            (SystemClock.elapsedRealtime() - started));
                    runOnUiThread(new Runnable() {
                        @Override public void run() {
                            if (!current(token)) return;
                            content.removeAllViews();
                            if (installed.isEmpty()) { content.addView(text("No user-installed apps.", 18)); return; }
                            ListView list = new ListView(ManagerActivity.this);
                            list.setScrollingCacheEnabled(false);
                            list.setAdapter(new ArrayAdapter<ManagedApp>(ManagerActivity.this, android.R.layout.simple_list_item_1, installed) {
                                @Override public View getView(int position, View recycled, ViewGroup parent) {
                                    TextView row = (TextView) super.getView(position, recycled, parent);
                                    row.setTextSize(17); row.setMinHeight(dp(96));
                                    row.setPadding(dp(12), dp(16), dp(12), dp(16));
                                    return row;
                                }
                            });
                            list.setOnItemClickListener(new android.widget.AdapterView.OnItemClickListener() {
                                @Override public void onItemClick(android.widget.AdapterView<?> parent, View view, int position, long id) {
                                    selected = installed.get(position).packageName; navigate("details");
                                }
                            });
                            content.addView(list, new LinearLayout.LayoutParams(-1, 0, 1));
                        }
                    });
                } catch (final RuntimeException failure) {
                    runOnUiThread(new Runnable() { @Override public void run() {
                        if (current(token)) loading.setText("Unable to load apps. Go back and retry.");
                    } });
                }
            }
        });
    }
    private void details() {
        layout("Application details", true);
        final PackageInfo info;
        try {
            info = getPackageManager().getPackageInfo(selected, 0);
            if (!manageable(info)) throw new PackageManager.NameNotFoundException();
        } catch (PackageManager.NameNotFoundException gone) {
            content.addView(text("This application is no longer available for management.", 18)); return;
        }
        content.addView(text(label(info), 24));
        content.addView(text(info.packageName + "\nVersion " + versionName(info) + " (" + info.versionCode + ")", 16));
        final int token = generation;
        final TextView sizes = text("Measuring application storage...", 18);
        content.addView(sizes);
        storageTimeout = new Runnable() { @Override public void run() {
            if (storageTimeout != this) return;
            storageTimeout = null;
            if (current(token) && "Measuring application storage...".contentEquals(sizes.getText())) sizes.setText("Storage measurement unavailable. Tap Refresh to retry.");
        } };
        storageCallbacks.postDelayed(storageTimeout, 15000);
        try {
            getPackageManager().getPackageSizeInfo(selected, new IPackageStatsObserver.Stub() {
                @Override public void onGetStatsCompleted(final PackageStats stats, final boolean success) {
                    runOnUiThread(new Runnable() { @Override public void run() {
                        if (!current(token)) return;
                        clearStorageTimeout();
                        if (!success || stats == null || !info.packageName.equals(stats.packageName)) {
                            sizes.setText("Storage measurement unavailable."); return;
                        }
                        try {
                            long code = StorageSizes.sum(stats.codeSize, stats.externalCodeSize);
                            long data = StorageSizes.sum(stats.dataSize, stats.externalDataSize, stats.externalMediaSize, stats.externalObbSize);
                            long cache = StorageSizes.sum(stats.cacheSize, stats.externalCacheSize);
                            sizes.setText("App files: " + StorageSizes.format(code) + "\nData: " + StorageSizes.format(data) +
                                    "\nCache: " + StorageSizes.format(cache) + "\nTotal: " + StorageSizes.format(StorageSizes.sum(code, data, cache)));
                        } catch (IllegalArgumentException unavailable) { sizes.setText("Storage measurement unavailable."); }
                    } });
                }
            });
        } catch (RuntimeException unavailable) { clearStorageTimeout(); sizes.setText("Storage measurement unavailable."); }
        final Intent launch = getPackageManager().getLaunchIntentForPackage(info.packageName);
        if (launch != null) action("Open application", new Runnable() { @Override public void run() {
            try {
                startActivity(launch);
                if (launch.getComponent() != null) getSharedPreferences("recent-launches", MODE_PRIVATE).edit()
                        .putLong(launch.getComponent().flattenToString(), System.currentTimeMillis()).apply();
            } catch (ActivityNotFoundException | SecurityException failure) { message = "This application is unavailable."; render(); }
        } });
        action("Android app settings", new Runnable() { @Override public void run() {
            external(new Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.parse("package:" + info.packageName)));
        } });
        action("Refresh", new Runnable() { @Override public void run() { render(); } });
        action("Uninstall app and its data", new Runnable() { @Override public void run() {
            try {
                if (!manageable(getPackageManager().getPackageInfo(info.packageName, 0))) return;
                removing = info.packageName;
                startActivityForResult(new Intent(Intent.ACTION_UNINSTALL_PACKAGE, Uri.parse("package:" + removing))
                        .putExtra(Intent.EXTRA_RETURN_RESULT, true), UNINSTALL);
            } catch (PackageManager.NameNotFoundException | ActivityNotFoundException | SecurityException failure) {
                removing = null; message = "Unable to open the uninstaller. Refresh and retry."; render();
            }
        } });
        content.addView(text("Uninstalling removes the app and its private reading data. Android will ask you to confirm. APK files in the USB inbox are kept.", 15));
    }
    private void external(Intent intent) {
        try { startActivity(intent); }
        catch (ActivityNotFoundException | SecurityException failure) { message = "This action is unavailable."; render(); }
    }
    private void inbox() {
        layout("Install an APK", false);
        content.addView(text("Exit Kairos, connect USB and copy standalone .apk files to kairos/apks. Disconnect USB, reopen Kairos and refresh this list.", 16));
        action("Refresh APK list", new Runnable() { @Override public void run() { render(); } });
        final int token = generation;
        final TextView loading = text("Reading APK inbox...", 18);
        content.addView(loading);
        queries.submit(new Runnable() { @Override public void run() {
            if (token != generation) return;
            try {
                final List<File> files = ApkFiles.list(ApkFiles.INBOX);
                final ArrayList<String> rows = new ArrayList<String>();
                for (File file : files) rows.add(file.getName() + "\n" + StorageSizes.format(file.length()));
                runOnUiThread(new Runnable() { @Override public void run() {
                    if (!current(token)) return;
                    content.removeView(loading);
                    if (files.isEmpty()) { content.addView(text("No APK files yet. This folder supports standalone APKs, not .apks or .xapk bundles.", 18)); return; }
                    ListView list = new ListView(ManagerActivity.this);
                    list.setScrollingCacheEnabled(false);
                    list.setAdapter(new ArrayAdapter<String>(ManagerActivity.this, android.R.layout.simple_list_item_1, rows));
                    list.setOnItemClickListener(new android.widget.AdapterView.OnItemClickListener() {
                        @Override public void onItemClick(android.widget.AdapterView<?> parent, View view, int position, long id) {
                            apkName = files.get(position).getName(); navigate("apk");
                        }
                    });
                    content.addView(list, new LinearLayout.LayoutParams(-1, 0, 1));
                } });
            } catch (final IOException failure) {
                runOnUiThread(new Runnable() { @Override public void run() { if (current(token)) loading.setText(failure.getMessage()); } });
            }
        } });
    }
    private static boolean sameSigners(Signature[] a, Signature[] b) {
        return a != null && b != null && a.length > 0 && a.length == b.length &&
                new HashSet<Signature>(Arrays.asList(a)).equals(new HashSet<Signature>(Arrays.asList(b)));
    }
    private String certificate(Signature signature) throws Exception {
        byte[] digest = MessageDigest.getInstance("SHA-256").digest(signature.toByteArray());
        StringBuilder text = new StringBuilder();
        for (byte value : digest) text.append(String.format(java.util.Locale.US, "%02x", value & 255));
        return text.toString();
    }
    private void inspectApk() {
        layout("APK details", true);
        final TextView result = text("Checking package, version and compatibility...", 18);
        content.addView(result);
        final int token = generation;
        final String name = apkName;
        queries.submit(new Runnable() { @Override public void run() {
            if (token != generation) return;
            try {
                final File file = ApkFiles.resolve(ApkFiles.INBOX, name);
                final long length = file.length(), modified = file.lastModified();
                final PackageInfo candidate = getPackageManager().getPackageArchiveInfo(file.getPath(), PackageManager.GET_SIGNATURES);
                if (token != generation) return;
                if (candidate == null || candidate.applicationInfo == null || candidate.signatures == null || candidate.signatures.length == 0)
                    throw new IOException("Cannot read this signed APK. It may be invalid, a split package or require newer Android. Kairos runs Android 7.1 (API 25).");
                candidate.applicationInfo.sourceDir = file.getPath();
                candidate.applicationInfo.publicSourceDir = file.getPath();
                if (candidate.applicationInfo.minSdkVersion > Build.VERSION.SDK_INT) throw new IOException("This APK requires a newer Android version.");
                if (!ApkCompatibility.nativeCodeSupported(file, Build.SUPPORTED_ABIS)) throw new IOException("This APK has no native libraries for this Kindle. Choose an ARMv7 or universal build.");
                if (token != generation) return;
                PackageInfo old = null;
                try { old = getPackageManager().getPackageInfo(candidate.packageName, PackageManager.GET_SIGNATURES); }
                catch (PackageManager.NameNotFoundException newApp) { }
                if (getPackageName().equals(candidate.packageName) || old != null && !manageable(old))
                    throw new IOException("Kairos and Android system packages cannot be replaced through this manager.");
                if (old != null && !sameSigners(candidate.signatures, old.signatures)) throw new IOException("The installed app has a different signing certificate. Choose an update from the same publisher.");
                if (old != null && candidate.versionCode < old.versionCode) throw new IOException("This APK is older than the installed version. Downgrades are not supported.");
                long available = new StatFs(Environment.getDataDirectory().getPath()).getAvailableBytes();
                if (available < length + 16L * 1024 * 1024) throw new IOException("Not enough Android space to stage this APK. Free space through Manage installed apps and retry.");
                String version = versionName(candidate) + " (" + candidate.versionCode + ")";
                final String description = label(candidate) + "\n" + candidate.packageName + "\n" +
                        (old == null ? "New installation" : "Update / reinstall from " + versionName(old)) +
                        "\nVersion " + version + "\nAPK: " + StorageSizes.format(length) + "\nAndroid available: " + StorageSizes.format(available) +
                        "\n\nSigner SHA-256:\n" + certificate(candidate.signatures[0]) +
                        "\n\nAndroid will confirm installation and check final space requirements. Updates retain app data. The APK in the inbox is kept.";
                final boolean update = old != null;
                runOnUiThread(new Runnable() { @Override public void run() {
                    if (!current(token)) return;
                    result.setText(description);
                    action(update ? "Continue to update / reinstall" : "Continue to install", new Runnable() { @Override public void run() {
                        try {
                            File current = ApkFiles.resolve(ApkFiles.INBOX, name);
                            if (current.length() != length || current.lastModified() != modified) throw new IOException("The APK changed. Go back and select it again.");
                            installing = candidate.packageName; installingVersion = candidate.versionCode;
                            Intent install = new Intent(Intent.ACTION_INSTALL_PACKAGE, ApkProvider.uri(current))
                                    .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION).putExtra(Intent.EXTRA_RETURN_RESULT, true);
                            startActivityForResult(install, INSTALL);
                        } catch (IOException | ActivityNotFoundException | SecurityException failure) {
                            installing = null; message = "Unable to open installer: " + failure.getMessage(); render();
                        }
                    } });
                } });
            } catch (final Exception failure) {
                runOnUiThread(new Runnable() { @Override public void run() {
                    if (current(token)) result.setText(failure instanceof IOException ? failure.getMessage() : "Unable to inspect this APK. Go back, refresh and retry.");
                } });
            }
        } });
    }
    @Override protected void onActivityResult(int request, int result, Intent data) {
        super.onActivityResult(request, result, data);
        if (request == UNINSTALL && removing != null) {
            boolean gone = false;
            try { getPackageManager().getPackageInfo(removing, 0); }
            catch (PackageManager.NameNotFoundException expected) { gone = true; }
            message = gone ? "Application uninstalled." : result == RESULT_CANCELED ? "Uninstall canceled." : "Application is still installed. You can retry.";
            if (gone) {
                android.content.SharedPreferences history = getSharedPreferences("recent-launches", MODE_PRIVATE);
                android.content.SharedPreferences.Editor edit = history.edit();
                for (String key : history.getAll().keySet()) if (key.startsWith(removing + "/")) edit.remove(key);
                edit.apply(); page = "apps";
            }
            removing = null;
        }
        if (request == INSTALL && installing != null) {
            boolean verified = false;
            try { verified = getPackageManager().getPackageInfo(installing, 0).versionCode == installingVersion; }
            catch (PackageManager.NameNotFoundException missing) { }
            if (result == RESULT_OK && verified) {
                message = "Installation complete."; page = "details"; selected = installing;
            } else if (result == RESULT_CANCELED) message = "Installation canceled. No data was removed by Kairos.";
            else message = "Installation did not complete. Check Android space and APK compatibility, then retry.";
            installing = null;
        }
    }
    @Override public void onBackPressed() {
        if ("home".equals(page)) finish();
        else navigate("details".equals(page) ? "apps" : "apk".equals(page) ? "inbox" : "home");
    }
}
