package com.wereader.test;

import android.app.ActivityManager;
import android.app.ActivityManagerNative;
import android.app.IActivityManager;
import android.content.ComponentName;
import android.content.Intent;
import android.content.pm.ApplicationInfo;
import android.content.pm.IPackageManager;
import android.content.pm.ResolveInfo;
import android.graphics.Bitmap;
import android.graphics.Canvas;
import android.graphics.Color;
import android.graphics.Paint;
import android.os.ServiceManager;
import android.os.SystemProperties;
import android.os.IUserManager;
import android.os.Binder;
import android.os.IPowerManager;
import android.os.PowerManager;
import android.os.SystemClock;
import android.view.IWindowManager;
import android.os.storage.IMountService;
import android.os.storage.VolumeInfo;
import android.util.Log;
import android.view.ThreadedRenderer;
import android.net.ConnectivityManager;
import android.net.IConnectivityManager;
import android.net.NetworkInfo;
import android.net.IEthernetManager;
import android.net.IpConfiguration;
import android.net.LinkAddress;
import android.net.StaticIpConfiguration;
import java.net.InetAddress;
import java.net.URL;
import javax.net.ssl.HttpsURLConnection;
import java.io.File;
import java.io.FileInputStream;
import java.io.FileOutputStream;
import java.util.List;
import java.util.ArrayList;

public final class FrameworkProbe {
    private static void preferKairosHome(IPackageManager pm) throws Exception {
        if (!"1".equals(SystemProperties.get("sys.kindle.prefer_home", "0"))) return;
        final ComponentName target = new ComponentName("org.kairos.launcher",
                "org.kairos.launcher.LauncherActivity");
        List<ResolveInfo> candidates = new ArrayList<>();
        pm.getHomeActivities(candidates);
        boolean eligible = false;
        for (ResolveInfo candidate : candidates) {
            if (candidate.activityInfo != null &&
                    target.getPackageName().equals(candidate.activityInfo.packageName) &&
                    target.getClassName().equals(candidate.activityInfo.name)) eligible = true;
        }
        if (!eligible) {
            Log.i("KindleFrameworkProbe", "KAIROS_HOME_PREFERENCE_UNAVAILABLE");
            return;
        }
        pm.setHomeActivity(target, 0);
        // PackageManager normally delays this write for ten seconds. Sessions
        // may exit sooner; use its persistence API rather than editing XML.
        pm.flushPackageRestrictionsAsUser(0);
        candidates.clear();
        if (!target.equals(pm.getHomeActivities(candidates))) {
            throw new AssertionError("Kairos HOME preference verification failed");
        }
        Log.i("KindleFrameworkProbe", "KAIROS_HOME_PREFERENCE_PERSISTED");
    }

    public static void main(String[] args) throws Exception {
        if (args.length == 2 && ("--launch-reader".equals(args[0]) || "--launch-home".equals(args[0]))) {
            boolean kairos = "--launch-home".equals(args[0]);
            boolean early = "early".equals(args[1]);
            boolean headless = "1".equals(SystemProperties.get("sys.kindle.headless")) &&
                    "0".equals(SystemProperties.get("sys.kindle.frames")) &&
                    !"1".equals(SystemProperties.get("sys.kindle.display"));
            boolean managed = "1".equals(SystemProperties.get("sys.kindle.reader_managed")) &&
                    "ready".equals(SystemProperties.get("sys.kindle.controls")) &&
                    "preparing".equals(SystemProperties.get("sys.kindle.reader_state"));
            if ((!early && !"late".equals(args[1])) || android.os.Process.myUid() != android.os.Process.SYSTEM_UID ||
                    !new File("/.android_container").isFile() ||
                    !(headless || managed)) {
                throw new AssertionError("reader launch requires the private headless system service");
            }
            final String reader = kairos ? "org.kairos.launcher" : "com.tencent.weread.eink";
            final String home = "com.android.launcher";
            IActivityManager am = ActivityManagerNative.getDefault();
            IPackageManager pm = IPackageManager.Stub.asInterface(ServiceManager.getService("package"));
            if (kairos) preferKairosHome(pm);
            ApplicationInfo homeInfo = pm.getApplicationInfo(home, 0, 0);
            if (homeInfo == null) throw new AssertionError("missing Android launcher");
            Intent intent = new Intent().setComponent(new ComponentName(reader,
                    kairos ? "org.kairos.launcher.LauncherActivity" :
                            "com.tencent.weread.LauncherActivity")).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK);
            long started = SystemClock.elapsedRealtime();
            int result = am.startActivityAsUser(null, null, intent, null, null, null,
                    0, 0, null, null, 0);
            if (result != ActivityManager.START_SUCCESS && result != ActivityManager.START_TASK_TO_FRONT &&
                    result != ActivityManager.START_DELIVERED_TO_TOP) {
                throw new AssertionError("reader launch rejected: " + result);
            }
            if (early) {
                // Reclaim only after the selected app is top, even while its first window
                // is still drawing. Never stop the currently foreground home.
                boolean readerOnTop = false;
                for (int i = 0; i < 50; i++) {
                    List<ActivityManager.RunningTaskInfo> tasks = am.getTasks(1, 0);
                    if (tasks != null && !tasks.isEmpty() && tasks.get(0).topActivity != null &&
                            reader.equals(tasks.get(0).topActivity.getPackageName())) {
                        readerOnTop = true;
                        break;
                    }
                    Thread.sleep(100);
                }
                if (!readerOnTop) throw new AssertionError("reader not top; launcher retained");
                // The system-only interface removes the retained activities
                // without forceStopPackage's persistent stopped-state write.
                // An interrupted probe therefore cannot leave that flag set.
                am.killApplication(home, android.os.UserHandle.getAppId(homeInfo.uid), 0,
                        "kindle-reader-handoff");
                boolean alive = true;
                for (int i = 0; i < 50 && alive; i++) {
                    List<ActivityManager.RunningAppProcessInfo> processes = am.getRunningAppProcesses();
                    alive = processes == null;
                    if (processes != null) {
                        for (ActivityManager.RunningAppProcessInfo process : processes) {
                            if (home.equals(process.processName)) alive = true;
                        }
                    }
                    if (alive) Thread.sleep(100);
                }
                if (alive) throw new AssertionError("launcher not reclaimed");
                ApplicationInfo restored = pm.getApplicationInfo(home, 0, 0);
                if (restored == null || (restored.flags & ApplicationInfo.FLAG_STOPPED) !=
                        (homeInfo.flags & ApplicationInfo.FLAG_STOPPED)) {
                    throw new AssertionError("launcher package state changed");
                }
            }
            String message = (kairos ? "KAIROS" : "READER") + "_LAUNCH_REQUEST_PASS reclaim=" + args[1] + " result=" + result +
                    " request_ms=" + (SystemClock.elapsedRealtime() - started);
            Log.i("KindleFrameworkProbe", message);
            System.out.println(message);
            SystemProperties.set("sys.kindle.launch_probe", "pass");
            return;
        }
        if (args.length == 1 && ("--network".equals(args[0]) || "--network-setup".equals(args[0]))) {
            if (!"1".equals(SystemProperties.get("ro.boot.private_network")) ||
                    !new File("/sys/class/net/eth0").isDirectory() ||
                    new File("/sys/class/net/wlan0").exists()) {
                throw new AssertionError("not a private slirp Ethernet namespace");
            }
            // Match slirp4netns's fixed /24 without requiring IpManager's
            // IPv6 sysctl initialization. EthernetService still creates the
            // real NetworkAgent and programs netd routes and DNS normally.
            IEthernetManager ethernet = IEthernetManager.Stub.asInterface(ServiceManager.getService("ethernet"));
            StaticIpConfiguration ip = new StaticIpConfiguration();
            ip.ipAddress = new LinkAddress("10.0.2.100/24");
            ip.gateway = InetAddress.getByName("10.0.2.2");
            ip.dnsServers.add(InetAddress.getByName("10.0.2.3"));
            ethernet.setConfiguration(new IpConfiguration(IpConfiguration.IpAssignment.STATIC,
                    IpConfiguration.ProxySettings.NONE, ip, null));
            IConnectivityManager connectivity = IConnectivityManager.Stub.asInterface(
                    ServiceManager.getService("connectivity"));
            NetworkInfo network = connectivity.getActiveNetworkInfo();
            for (int i = 0; (network == null || !network.isConnected()) && i < 30; i++) {
                Thread.sleep(500);
                network = connectivity.getActiveNetworkInfo();
            }
            if (network == null || !network.isConnected() ||
                    network.getType() != ConnectivityManager.TYPE_ETHERNET) {
                throw new AssertionError("no connected default Ethernet network: " + network);
            }
            if ("--network-setup".equals(args[0])) {
                SystemProperties.set("sys.kindle.network_ready", "pass");
                Log.i("KindleFrameworkProbe", "PRIVATE_ETHERNET_SETUP_PASS");
                return;
            }
            InetAddress[] addresses = InetAddress.getAllByName("weread.qq.com");
            if (addresses.length == 0) throw new AssertionError("DNS returned no addresses");
            HttpsURLConnection connection = (HttpsURLConnection) new URL("https://weread.qq.com/").openConnection();
            connection.setConnectTimeout(12000);
            connection.setReadTimeout(12000);
            try {
                int status = connection.getResponseCode();
                if (status != 200) throw new AssertionError("unexpected HTTPS status " + status);
                if (connection.getInputStream().read() < 0) throw new AssertionError("empty HTTPS response");
                Log.i("KindleFrameworkProbe", "DEFAULT_ETHERNET_DNS_AND_VERIFIED_HTTPS_PASS status=" + status);
                SystemProperties.set("sys.kindle.network_probe", "pass");
            } finally { connection.disconnect(); }
            return;
        }
        if (args.length == 1 && "--boot".equals(args[0])) {
            // A stopped/crashed reader may have left its toolbar inset in private
            // display settings. Every new boot starts from the diagnostic layout.
            IWindowManager bootWindow = IWindowManager.Stub.asInterface(ServiceManager.getService("window"));
            bootWindow.setOverscan(0, 0, 0, 0, 0);
            IUserManager users = IUserManager.Stub.asInterface(ServiceManager.getService("user"));
            if (!users.isUserUnlocked(0)) throw new AssertionError("user 0 locked");
            IMountService storage = IMountService.Stub.asInterface(ServiceManager.getService("mount"));
            boolean mounted = false;
            for (VolumeInfo volume : storage.getVolumes(0)) {
                if (volume.getType() == VolumeInfo.TYPE_EMULATED && volume.isMountedWritable()) mounted = true;
            }
            if (!mounted) throw new AssertionError("emulated volume not mounted writable");
            File probe = File.createTempFile("wereader-probe-", ".tmp", new File("/mnt/runtime/write/emulated/0"));
            try {
                try (FileOutputStream output = new FileOutputStream(probe)) { output.write(0x57); }
                try (FileInputStream input = new FileInputStream(probe)) {
                    if (input.read() != 0x57 || input.read() != -1) throw new AssertionError("FUSE readback failed");
                }
            } finally { probe.delete(); }
            Log.i("KindleFrameworkProbe", "USER_UNLOCK_AND_PRIVATE_FUSE_IO_PASS");
            // Keep only Android's virtual display awake for the host's bounded
            // desktop check. Binder death also releases this lock on cleanup.
            IPowerManager power = IPowerManager.Stub.asInterface(ServiceManager.getService("power"));
            Binder token = new Binder();
            power.acquireWakeLock(token, PowerManager.SCREEN_BRIGHT_WAKE_LOCK |
                    PowerManager.ACQUIRE_CAUSES_WAKEUP, "kindle:desktop-probe", "android", null, null);
            try {
                IWindowManager window = IWindowManager.Stub.asInterface(ServiceManager.getService("window"));
                window.dismissKeyguard();
                power.userActivity(SystemClock.uptimeMillis(), 0, 0);
                if (!power.isInteractive()) throw new AssertionError("virtual display asleep");
                SystemProperties.set("sys.kindle.storage_probe", "pass");
                Log.i("KindleFrameworkProbe", "VIRTUAL_DISPLAY_AWAKE_FOR_DESKTOP_CHECK");
                Thread.sleep(45000);
            } finally { power.releaseWakeLock(token, 0); }
            return;
        }
        if (ThreadedRenderer.isAvailable()) throw new AssertionError("HWUI unexpectedly enabled");
        IPackageManager pm = IPackageManager.Stub.asInterface(ServiceManager.getService("package"));
        ApplicationInfo app = pm.getApplicationInfo("android", 0, 0);
        if (app == null || app.uid != 1000) throw new AssertionError("framework package RPC failed");
        Bitmap bitmap = Bitmap.createBitmap(16, 16, Bitmap.Config.ARGB_8888);
        Canvas canvas = new Canvas(bitmap);
        if (canvas.isHardwareAccelerated()) throw new AssertionError("not a software Canvas");
        canvas.drawColor(Color.RED);
        Paint paint = new Paint();
        paint.setColor(Color.GREEN);
        canvas.drawRect(8, 0, 16, 16, paint);
        for (int y = 0; y < 16; y++) for (int x = 0; x < 16; x++) {
            if (bitmap.getPixel(x, y) != (x < 8 ? Color.RED : Color.GREEN)) {
                throw new AssertionError("software Canvas pixel mismatch");
            }
        }
        bitmap.recycle();
        Log.i("KindleFrameworkProbe", "JAVA_PACKAGE_RPC_AND_SOFTWARE_CANVAS_PASS");
        SystemProperties.set("sys.kindle.java_probe", "pass");
    }
}
