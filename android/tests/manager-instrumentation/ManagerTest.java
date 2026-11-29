package org.kairos.managertest;

import android.app.Activity;
import android.app.Instrumentation;
import android.app.UiAutomation;
import android.app.AlarmManager;
import android.app.PendingIntent;
import android.accessibilityservice.AccessibilityServiceInfo;
import android.content.ComponentName;
import android.content.Intent;
import android.content.BroadcastReceiver;
import android.content.Context;
import android.content.IntentFilter;
import android.content.pm.PackageInfo;
import android.content.pm.PackageManager;
import android.os.Bundle;
import android.os.SystemClock;
import android.os.Handler;
import android.os.Looper;
import android.view.accessibility.AccessibilityNodeInfo;
import java.io.BufferedReader;
import java.io.InputStreamReader;
import java.io.File;
import java.io.FileOutputStream;
import java.util.List;
import java.util.concurrent.CountDownLatch;
import java.util.concurrent.TimeUnit;
import java.util.concurrent.atomic.AtomicInteger;

/** Actual manager and stock installer UI. Host must enforce virtual-only mode. */
public final class ManagerTest extends Instrumentation {
    private static final String FIXTURE = "org.kairos.managerfixture";
    private UiAutomation ui;
    private Bundle arguments;
    @Override public void onCreate(Bundle args) { arguments = args; start(); }
    private void check(boolean ok, String label) { if (!ok) throw new AssertionError(label); }
    private AccessibilityNodeInfo find(String value, boolean id) {
        AccessibilityNodeInfo root = ui.getRootInActiveWindow();
        if (root == null) return null;
        List<AccessibilityNodeInfo> matches = id ? root.findAccessibilityNodeInfosByViewId(value) : root.findAccessibilityNodeInfosByText(value);
        root.recycle();
        AccessibilityNodeInfo selected = null;
        for (AccessibilityNodeInfo node : matches) {
            if (selected == null && node.isVisibleToUser() && (id || node.getText() != null && node.getText().toString().contains(value))) selected = node;
            else node.recycle();
        }
        return selected;
    }
    private AccessibilityNodeInfo await(String value, boolean id) {
        long end = SystemClock.uptimeMillis() + 45000;
        do {
            AccessibilityNodeInfo node = find(value, id);
            if (node != null) return node;
            SystemClock.sleep(250);
        } while (SystemClock.uptimeMillis() < end);
        throw new AssertionError("UI element unavailable: " + value);
    }
    private void text(String value) { await(value, false).recycle(); }
    private String value(String query) {
        AccessibilityNodeInfo node = await(query, false);
        try { return node.getText().toString(); }
        finally { node.recycle(); }
    }
    private void click(String value, boolean id) {
        AccessibilityNodeInfo node = await(value, id);
        try {
            while (!node.isClickable()) {
                AccessibilityNodeInfo parent = node.getParent();
                check(parent != null, "No clickable parent: " + value);
                node.recycle(); node = parent;
            }
            check(node.isEnabled() && node.performAction(AccessibilityNodeInfo.ACTION_CLICK), "Click failed: " + value);
        } finally { node.recycle(); }
        SystemClock.sleep(750);
    }
    private void click(String value) { click(value, false); }
    private void installer(String id) { click("com.android.packageinstaller:id/" + id, true); }
    private PackageInfo installed() {
        try { return getTargetContext().getPackageManager().getPackageInfo(FIXTURE, PackageManager.GET_META_DATA); }
        catch (PackageManager.NameNotFoundException missing) { return null; }
    }
    private void version(int expected) {
        long end = SystemClock.uptimeMillis() + 45000;
        do {
            PackageInfo info = installed();
            if (info != null && info.versionCode == expected) {
                check(info.applicationInfo.metaData != null && "kairos-manager-tests".equals(info.applicationInfo.metaData.getString("org.kairos.test.owner")), "Fixture ownership");
                return;
            }
            SystemClock.sleep(250);
        } while (SystemClock.uptimeMillis() < end);
        throw new AssertionError("Expected fixture version " + expected);
    }
    private void back() { check(ui.performGlobalAction(1), "Back action"); SystemClock.sleep(750); }
    private void launchManager() {
        Intent intent = new Intent().setComponent(new ComponentName("org.kairos.launcher", "org.kairos.launcher.ManagerActivity"))
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK | Intent.FLAG_ACTIVITY_CLEAR_TASK);
        startActivitySync(intent);
        text("Android storage"); text("Kindle storage");
    }
    private void choose(String filename) {
        click("Install an APK"); text("copy standalone"); click(filename); text("Signer SHA-256:");
    }
    private void marker() {
        click("Open application"); text("preserved-reading-state"); back(); text("Application details");
    }
    private String property(String name) throws Exception {
        Process process = new ProcessBuilder("/system/bin/getprop", name).start();
        String value;
        try (BufferedReader reader = new BufferedReader(new InputStreamReader(process.getInputStream(), "UTF-8"))) { value = reader.readLine(); }
        check(process.waitFor() == 0, "Read virtual display property");
        return value;
    }
    private void capture(String name) throws Exception {
        SystemClock.sleep(750);
        // UiAutomation screenshots can be unavailable in this software-only
        // product. The guarded host exports its existing virtual composite.
        File request = new File(getTargetContext().getFilesDir(), "manager-preview.request");
        File ack = new File(getTargetContext().getFilesDir(), "manager-preview.ack");
        ack.delete();
        try (FileOutputStream out = new FileOutputStream(request)) { out.write(name.getBytes("UTF-8")); }
        long end = SystemClock.uptimeMillis() + 45000;
        try {
            while (SystemClock.uptimeMillis() < end) {
                if (ack.isFile()) {
                    try (BufferedReader reader = new BufferedReader(new InputStreamReader(new java.io.FileInputStream(ack), "UTF-8"))) {
                        check(name.equals(reader.readLine()), "Composite capture failed: " + name);
                        return;
                    }
                }
                SystemClock.sleep(100);
            }
            throw new AssertionError("Host composite capture timed out: " + name);
        } finally { request.delete(); ack.delete(); }
    }
    private void alarms(Bundle results) throws Exception {
        final Context context = getTargetContext();
        final AlarmManager alarms = (AlarmManager) context.getSystemService(Context.ALARM_SERVICE);
        final CountDownLatch delivered = new CountDownLatch(3);
        final AtomicInteger canceled = new AtomicInteger();
        final long start = SystemClock.elapsedRealtime();
        final long[] firstDelivered = {0};
        final String action = "org.kairos.managertest.ALARM";
        BroadcastReceiver receiver = new BroadcastReceiver() {
            @Override public void onReceive(Context ignored, Intent intent) {
                if (intent.getBooleanExtra("canceled", false)) canceled.incrementAndGet();
                else delivered.countDown();
            }
        };
        context.registerReceiver(receiver, new IntentFilter(action));
        PendingIntent pending = PendingIntent.getBroadcast(context, 901,
                new Intent(action).setPackage(context.getPackageName()), PendingIntent.FLAG_CANCEL_CURRENT);
        PendingIntent canceledPending = PendingIntent.getBroadcast(context, 902,
                new Intent(action).setPackage(context.getPackageName()).putExtra("canceled", true), PendingIntent.FLAG_CANCEL_CURRENT);
        AlarmManager.OnAlarmListener first = new AlarmManager.OnAlarmListener() {
            @Override public void onAlarm() { firstDelivered[0] = SystemClock.elapsedRealtime() - start; delivered.countDown(); }
        };
        AlarmManager.OnAlarmListener second = new AlarmManager.OnAlarmListener() {
            @Override public void onAlarm() { delivered.countDown(); }
        };
        AlarmManager.OnAlarmListener canceledListener = new AlarmManager.OnAlarmListener() {
            @Override public void onAlarm() { canceled.incrementAndGet(); }
        };
        Handler handler = new Handler(Looper.getMainLooper());
        try {
            alarms.setExact(AlarmManager.ELAPSED_REALTIME, start + 6000, "kairos-first", first, handler);
            alarms.setExact(AlarmManager.ELAPSED_REALTIME_WAKEUP, start + 20000, pending);
            alarms.setExact(AlarmManager.ELAPSED_REALTIME, start + 13000, "kairos-second", second, handler);
            alarms.setExact(AlarmManager.ELAPSED_REALTIME, start + 10000, "kairos-canceled", canceledListener, handler);
            alarms.setExact(AlarmManager.ELAPSED_REALTIME_WAKEUP, start + 16000, canceledPending);
            alarms.cancel(canceledListener); alarms.cancel(canceledPending);
            check(delivered.await(35, TimeUnit.SECONDS), "Both direct listeners and PendingIntent must fire");
            check(firstDelivered[0] > 0 && firstDelivered[0] < 12000, "Earlier non-wakeup deadline must not be overwritten by later wakeup");
            check(canceled.get() == 0, "Canceled alarms must not fire");
            results.putLong("first_alarm_ms", firstDelivered[0]);
            results.putLong("elapsed_uptime_offset_ms", SystemClock.elapsedRealtime() - SystemClock.uptimeMillis());
            results.putString("alarm_test", "DIRECT_PENDING_FUTURE_CANCEL_ALARMS_PASS");
        } finally {
            alarms.cancel(first); alarms.cancel(second); alarms.cancel(canceledListener);
            alarms.cancel(pending); alarms.cancel(canceledPending);
            pending.cancel(); canceledPending.cancel(); context.unregisterReceiver(receiver);
        }
    }
    @Override public void onStart() {
        Bundle results = new Bundle();
        try {
            check("1".equals(property("sys.kindle.headless")) && "0".equals(property("sys.kindle.frames")) &&
                    !"1".equals(property("sys.kindle.display")) && !new File("/dev/input/event1").exists(), "Virtual-only test required");
            ui = getUiAutomation();
            AccessibilityServiceInfo service = ui.getServiceInfo();
            service.flags |= AccessibilityServiceInfo.FLAG_REPORT_VIEW_IDS;
            ui.setServiceInfo(service);
            if ("cleanup".equals(arguments.getString("mode"))) {
                PackageInfo info = installed();
                if (info != null) {
                    check(info.applicationInfo.metaData != null && "kairos-manager-tests".equals(info.applicationInfo.metaData.getString("org.kairos.test.owner")), "Cleanup ownership");
                    results.putString("fixture_owned", "yes");
                }
                android.content.SharedPreferences history = getTargetContext().getSharedPreferences("recent-launches", 0);
                android.content.SharedPreferences.Editor edit = history.edit();
                for (String key : history.getAll().keySet()) if (key.startsWith(FIXTURE + "/")) edit.remove(key);
                check(edit.commit(), "Fixture history cleanup");
                new File(getTargetContext().getFilesDir(), "manager-history.snapshot").delete();
            } else if ("alarms".equals(arguments.getString("mode"))) {
                check(installed() == null, "Alarm contract must not retain a fixture");
                alarms(results);
            } else if (arguments.getString("mode", "").startsWith("history-")) {
                version(1);
                ComponentName component = new ComponentName(FIXTURE, FIXTURE + ".ManagerFixtureActivity");
                android.content.SharedPreferences history = getTargetContext().getSharedPreferences("recent-launches", 0);
                File snapshot = new File(getTargetContext().getFilesDir(), "manager-history.snapshot");
                Intent intent = new Intent().setComponent(new ComponentName("org.kairos.launcher", "org.kairos.launcher.LauncherActivity"))
                        .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK | Intent.FLAG_ACTIVITY_CLEAR_TASK);
                startActivitySync(intent); text("applications");
                if ("history-prepare".equals(arguments.getString("mode"))) {
                    click("Kairos manager fixture"); text("preserved-reading-state");
                    long recorded = history.getLong(component.flattenToString(), 0);
                    check(recorded > 0, "Accepted home launch must be recorded");
                    try (FileOutputStream out = new FileOutputStream(snapshot)) {
                        out.write((android.os.Process.myPid() + "\n" + recorded + "\n").getBytes("UTF-8")); out.getFD().sync();
                    }
                    back(); text("Last opened");
                    results.putString("history_test", "HOME_HISTORY_PREPARED");
                } else {
                    int previousPid;
                    long previousTime;
                    try (BufferedReader reader = new BufferedReader(new InputStreamReader(new java.io.FileInputStream(snapshot), "UTF-8"))) {
                        previousPid = Integer.parseInt(reader.readLine()); previousTime = Long.parseLong(reader.readLine());
                    }
                    check(previousPid != android.os.Process.myPid(), "History check needs a new launcher process");
                    check(history.getLong(component.flattenToString(), 0) == previousTime && previousTime > 0,
                            "Accepted home-launch timestamp must survive process recreation");
                    text("Last opened");
                    results.putString("history_test", "HOME_HISTORY_PROCESS_PERSISTENCE_PASS");
                }
            } else if ("preview".equals(arguments.getString("mode"))) {
                check(installed() == null, "Preview must not retain a fixture");
                launchManager();
                String androidStorage = value("Android storage"), kindleStorage = value("Kindle storage");
                check(!androidStorage.contains("Unavailable") && androidStorage.contains(" available of "), "Android storage measurement");
                check(!kindleStorage.contains("Unavailable") && kindleStorage.contains(" available of "), "Kindle storage measurement");
                results.putString("android_storage", androidStorage.replace('\n', ';'));
                results.putString("kindle_storage", kindleStorage.replace('\n', ';'));
                capture("home");
                click("Manage installed apps"); text("universe.constellation.orion.viewer"); capture("apps");
                click("universe.constellation.orion.viewer"); text("App files:");
                results.putString("orion_storage", value("App files:").replace('\n', ';'));
                capture("details");
                Intent intent = new Intent().setComponent(new ComponentName("org.kairos.launcher", "org.kairos.launcher.LauncherActivity"))
                        .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK | Intent.FLAG_ACTIVITY_CLEAR_TASK);
                startActivitySync(intent); text("applications"); capture("launcher");
                results.putString("manager_test", "MANAGER_LAYOUT_PREVIEW_PASS");
            } else {
                check(installed() == null, "Fixture must be absent before the test");
                launchManager();
                choose("kairos-manager-fixture-1.apk");
                click("Continue to install"); installer("cancel_button");
                text("Installation canceled."); check(installed() == null, "Canceled install changed packages");
                click("Continue to install"); installer("ok_button");
                version(1); text("Installation complete."); text("App files:"); marker();
                click("Uninstall app and its data"); click("android:id/button2", true);
                text("Uninstall canceled."); version(1);
                back(); back();
                choose("kairos-manager-fixture-2.apk"); text("Update / reinstall from");
                click("Continue to update / reinstall"); installer("ok_button");
                version(2); text("Installation complete."); marker();
                back(); back(); click("Install an APK"); click("kairos-manager-fixture-1.apk");
                text("Downgrades are not supported."); back(); back();
                click("Manage installed apps"); text("Version unavailable"); click("org.kairos.managerfixture"); text("App files:");
                click("Uninstall app and its data"); click("android:id/button1", true);
                text("Application uninstalled."); check(installed() == null, "Uninstall retained fixture");
                results.putString("manager_test", "MANAGER_INSTALL_CANCEL_UPDATE_DATA_UNINSTALL_PASS");
            }
            finish(Activity.RESULT_OK, results);
        } catch (Throwable failure) {
            results.putString("manager_error", failure.toString());
            finish(Activity.RESULT_CANCELED, results);
        }
    }
}
