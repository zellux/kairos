package org.kairos.launcher;

import java.io.File;
import java.io.FileOutputStream;
import java.io.IOException;
import java.lang.management.ManagementFactory;
import java.util.Arrays;
import java.util.Enumeration;
import java.util.HashSet;
import java.util.Set;
import java.util.zip.ZipEntry;
import java.util.zip.ZipFile;
import java.util.zip.ZipOutputStream;

/** Host-JDK microbenchmark, never a Kindle latency or peak-memory claim. */
public final class ApkCompatibilityBenchmark {
    private static boolean baseline(File apk, String[] supported) throws IOException {
        Set<String> accepted = new HashSet<String>(Arrays.asList(supported));
        boolean nativeCode = false, compatible = false;
        int entries = 0;
        try (ZipFile archive = new ZipFile(apk)) {
            Enumeration<? extends ZipEntry> files = archive.entries();
            while (files.hasMoreElements()) {
                if (++entries > 100000) throw new IOException("APK has too many archive entries.");
                String[] parts = files.nextElement().getName().split("/");
                if (parts.length == 3 && "lib".equals(parts[0]) && parts[2].endsWith(".so")) {
                    nativeCode = true;
                    if (accepted.contains(parts[1])) compatible = true;
                }
            }
        }
        return !nativeCode || compatible;
    }
    private static void run(File apk, boolean candidate, int trial,
                            com.sun.management.ThreadMXBean bean) throws Exception {
        String[] supported = {"armeabi-v7a", "armeabi"};
        long thread = Thread.currentThread().getId();
        long beforeBytes = bean.getThreadAllocatedBytes(thread);
        long beforeNs = System.nanoTime();
        boolean accepted = candidate ? ApkCompatibility.nativeCodeSupported(apk, supported) : baseline(apk, supported);
        long ns = System.nanoTime() - beforeNs;
        long bytes = bean.getThreadAllocatedBytes(thread) - beforeBytes;
        if (!accepted) throw new AssertionError("Fixture compatibility");
        if (trial >= 0) System.out.println(trial + "\t" + (candidate ? "candidate" : "baseline") + "\t" + ns + "\t" + bytes);
    }
    public static void main(String[] args) throws Exception {
        com.sun.management.ThreadMXBean bean = (com.sun.management.ThreadMXBean) ManagementFactory.getThreadMXBean();
        if (!bean.isThreadAllocatedMemorySupported()) throw new AssertionError("Allocation counter unavailable");
        bean.setThreadAllocatedMemoryEnabled(true);
        File apk = File.createTempFile("kairos-resource-scan", ".apk");
        try {
            try (ZipOutputStream out = new ZipOutputStream(new FileOutputStream(apk))) {
                for (int i = 0; i < 20000; i++) {
                    out.putNextEntry(new ZipEntry("res/drawable/fixture_" + i + ".xml"));
                    out.write(0); out.closeEntry();
                }
                for (String abi : new String[] {"armeabi-v7a", "arm64-v8a", "x86"}) {
                    out.putNextEntry(new ZipEntry("lib/" + abi + "/libfixture.so"));
                    out.write(0); out.closeEntry();
                }
            }
            for (int i = 0; i < 6; i++) { run(apk, false, -1, bean); run(apk, true, -1, bean); }
            System.out.println("trial\tmode\tnanoseconds\tthread_allocated_bytes");
            for (int i = 0; i < 12; i++) {
                boolean first = i % 2 == 0;
                run(apk, first, i, bean);
                run(apk, !first, i, bean);
            }
        } finally { apk.delete(); }
    }
}
