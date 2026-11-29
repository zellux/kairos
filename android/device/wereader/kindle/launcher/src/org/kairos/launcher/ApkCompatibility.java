package org.kairos.launcher;

import java.io.File;
import java.io.IOException;
import java.util.Arrays;
import java.util.Enumeration;
import java.util.HashSet;
import java.util.Set;
import java.util.zip.ZipEntry;
import java.util.zip.ZipFile;

/** Inspect native library directories without extracting or loading code. */
final class ApkCompatibility {
    static boolean nativeCodeSupported(File apk, String[] supported) throws IOException {
        Set<String> accepted = new HashSet<String>(Arrays.asList(supported));
        boolean nativeCode = false, compatible = false;
        int entries = 0;
        try (ZipFile archive = new ZipFile(apk)) {
            Enumeration<? extends ZipEntry> files = archive.entries();
            while (files.hasMoreElements()) {
                if (++entries > 100000) throw new IOException("APK has too many archive entries.");
                String path = files.nextElement().getName();
                // Most entries are resources, not native libraries. Avoid a
                // split array and substrings for every resource path. Continue
                // counting all entries even after finding a supported ABI.
                if (!path.startsWith("lib/")) continue;
                int end = path.length();
                // String.split previously ignored trailing empty components.
                while (end > 0 && path.charAt(end - 1) == '/') end--;
                if (end < 3 || !path.regionMatches(end - 3, ".so", 0, 3)) continue;
                int slash = path.indexOf('/', 4);
                if (slash < 0 || slash >= end) continue;
                int nested = path.indexOf('/', slash + 1);
                if (nested >= 0 && nested < end) continue;
                nativeCode = true;
                if (accepted.contains(path.substring(4, slash))) compatible = true;
            }
        }
        return !nativeCode || compatible;
    }
}
