package org.wereader.kindle;

import android.app.ActivityManagerNative;
import android.app.IActivityManager;
import android.content.IContentProvider;
import android.net.ConnectivityManager;
import android.net.IConnectivityManager;
import android.net.IEthernetManager;
import android.net.IpConfiguration;
import android.net.LinkAddress;
import android.net.NetworkInfo;
import android.net.StaticIpConfiguration;
import android.os.IUserManager;
import android.os.Binder;
import android.os.Bundle;
import android.os.ServiceManager;
import android.os.SystemClock;
import android.os.SystemProperties;
import android.os.storage.IMountService;
import android.os.storage.VolumeInfo;
import android.provider.Settings;
import android.util.Log;
import android.view.IWindowManager;
import java.io.File;
import java.io.FileInputStream;
import java.io.FileOutputStream;
import java.net.InetAddress;

/** Normal-bootstrap checks inside the required private controls process. */
final class ReaderStartupChecks {
    private static final String TAG = "KindleReaderBootstrap";

    private static String setting(IContentProvider provider, String key) throws Exception {
        Bundle args = new Bundle();
        args.putInt(Settings.CALL_METHOD_USER_KEY, 0);
        Bundle result = provider.call("root", Settings.CALL_METHOD_GET_GLOBAL, key, args);
        if (result == null) throw new IllegalStateException("Missing settings read result");
        return result.getPairValue();
    }

    static void prepare(IWindowManager windows) throws Exception {
        long started = SystemClock.elapsedRealtime();
        windows.setOverscan(0, 0, 0, 0, 0);
        IUserManager users = IUserManager.Stub.asInterface(ServiceManager.getService("user"));
        if (!users.isUserUnlocked(0)) throw new IllegalStateException("User 0 is locked");
        IMountService storage = IMountService.Stub.asInterface(ServiceManager.getService("mount"));
        boolean mounted = false;
        for (VolumeInfo volume : storage.getVolumes(0)) {
            if (volume.getType() == VolumeInfo.TYPE_EMULATED && volume.isMountedWritable()) mounted = true;
        }
        if (!mounted) throw new IllegalStateException("Private emulated storage is not writable");
        File probe = File.createTempFile("kairos-bootstrap-", ".tmp", new File("/mnt/runtime/write/emulated/0"));
        try {
            try (FileOutputStream output = new FileOutputStream(probe)) { output.write(0x57); }
            try (FileInputStream input = new FileInputStream(probe)) {
                if (input.read() != 0x57 || input.read() != -1) throw new IllegalStateException("Private FUSE readback failed");
            }
        } finally {
            if (!probe.delete()) Log.w(TAG, "Private bootstrap probe cleanup failed");
        }
        long storageMs = SystemClock.elapsedRealtime() - started;
        int writes = 0;
        // Like Android 7's settings CLI, acquire an external provider. This
        // standalone root VM is not an AMS-registered application process.
        IActivityManager activity = ActivityManagerNative.getDefault();
        Binder token = new Binder();
        IActivityManager.ContentProviderHolder holder = activity.getContentProviderExternal("settings", 0, token);
        if (holder == null) throw new IllegalStateException("Settings provider unavailable");
        try {
            IContentProvider provider = holder.provider;
            if (provider == null) throw new IllegalStateException("Settings provider disconnected");
            for (String key : new String[] {Settings.Global.WINDOW_ANIMATION_SCALE,
                    Settings.Global.TRANSITION_ANIMATION_SCALE, Settings.Global.ANIMATOR_DURATION_SCALE}) {
                if (!"0".equals(setting(provider, key))) {
                    Bundle args = new Bundle();
                    args.putInt(Settings.CALL_METHOD_USER_KEY, 0);
                    args.putString(Settings.NameValueTable.VALUE, "0");
                    provider.call("root", Settings.CALL_METHOD_PUT_GLOBAL, key, args);
                    writes++;
                }
                if (!"0".equals(setting(provider, key))) throw new IllegalStateException("Animation setting readback failed");
            }
        } finally {
            activity.removeContentProviderExternal("settings", token);
        }
        SystemProperties.set("sys.kindle.storage_probe", "pass");
        Log.i(TAG, "READER_BOOTSTRAP_STORAGE_SETTINGS_PASS storage_ms=" + storageMs +
                " settings_writes=" + writes + " total_ms=" + (SystemClock.elapsedRealtime() - started));
    }

    static void startNetwork() {
        SystemProperties.set("sys.kindle.network_ready", "pending");
        new Thread(new Runnable() {
            @Override public void run() {
                long started = SystemClock.elapsedRealtime();
                try {
                    if (!"1".equals(SystemProperties.get("ro.boot.private_network")) ||
                            !new File("/sys/class/net/eth0").isDirectory() || new File("/sys/class/net/wlan0").exists()) {
                        throw new IllegalStateException("Not a private Ethernet namespace");
                    }
                    IEthernetManager ethernet = IEthernetManager.Stub.asInterface(ServiceManager.getService("ethernet"));
                    StaticIpConfiguration ip = new StaticIpConfiguration();
                    ip.ipAddress = new LinkAddress("10.0.2.100/24");
                    ip.gateway = InetAddress.getByName("10.0.2.2");
                    ip.dnsServers.add(InetAddress.getByName("10.0.2.3"));
                    ethernet.setConfiguration(new IpConfiguration(IpConfiguration.IpAssignment.STATIC,
                            IpConfiguration.ProxySettings.NONE, ip, null));
                    IConnectivityManager connectivity = IConnectivityManager.Stub.asInterface(ServiceManager.getService("connectivity"));
                    NetworkInfo network = connectivity.getActiveNetworkInfo();
                    for (int i = 0; (network == null || !network.isConnected()) && i < 30; i++) {
                        Thread.sleep(500);
                        network = connectivity.getActiveNetworkInfo();
                    }
                    if (network == null || !network.isConnected() || network.getType() != ConnectivityManager.TYPE_ETHERNET) {
                        throw new IllegalStateException("Private Ethernet unavailable");
                    }
                    SystemProperties.set("sys.kindle.network_ready", "pass");
                    Log.i(TAG, "READER_BOOTSTRAP_NETWORK_PASS total_ms=" + (SystemClock.elapsedRealtime() - started));
                } catch (Exception failure) {
                    SystemProperties.set("sys.kindle.network_ready", "fail");
                    Log.e(TAG, "READER_BOOTSTRAP_NETWORK_FAILED", failure);
                }
            }
        }, "kairos-network-setup").start();
    }
}
