package org.kairos.launcher;

import java.io.File;
import java.io.FileOutputStream;
import java.util.zip.ZipEntry;
import java.util.zip.ZipOutputStream;

public final class ApkCompatibilityTest {
    private static void check(String[] paths, boolean accepted) throws Exception {
        File apk = File.createTempFile("kairos-abi", ".apk");
        try {
            try (ZipOutputStream out = new ZipOutputStream(new FileOutputStream(apk))) {
                for (String path : paths) { out.putNextEntry(new ZipEntry(path)); out.write(0); out.closeEntry(); }
            }
            if (ApkCompatibility.nativeCodeSupported(apk, new String[] {"armeabi-v7a", "armeabi"}) != accepted) throw new AssertionError(java.util.Arrays.toString(paths));
        } finally { apk.delete(); }
    }
    public static void main(String[] args) throws Exception {
        check(new String[] {"classes.dex"}, true);
        check(new String[] {"lib/arm64-v8a/libreader.so"}, false);
        check(new String[] {"lib/x86/libreader.so"}, false);
        check(new String[] {"lib/armeabi-v7a/libreader.so", "lib/arm64-v8a/libreader.so"}, true);
        check(new String[] {"lib/armeabi/libreader.so"}, true);
        check(new String[] {"res/drawable/libreader.so", "assets/lib/x86/libreader.so"}, true);
        check(new String[] {"lib/armeabi-v7a/nested/libreader.so"}, true);
        check(new String[] {"lib/arm64-v8a/libreader.so", "lib/armeabi-v7a/readme.txt"}, false);
        check(new String[] {"lib/arm64-v8a/libreader.so/"}, false);
        check(new String[] {"lib/armeabi-v7a/libreader.so///"}, true);
        File many = File.createTempFile("kairos-entry-limit", ".apk");
        try {
            try (ZipOutputStream out = new ZipOutputStream(new FileOutputStream(many))) {
                out.putNextEntry(new ZipEntry("lib/armeabi-v7a/libreader.so")); out.closeEntry();
                for (int i = 0; i < 100000; i++) {
                    out.putNextEntry(new ZipEntry("res/entry-" + i)); out.closeEntry();
                }
            }
            try {
                ApkCompatibility.nativeCodeSupported(many, new String[] {"armeabi-v7a"});
                throw new AssertionError("Supported library must not bypass the entry-count limit");
            } catch (java.io.IOException expected) {
                if (!expected.getMessage().contains("too many")) throw expected;
            }
        } finally { many.delete(); }
        System.out.println("APK_ARMV7_AND_UNIVERSAL_COMPATIBILITY_PASS");
    }
}
