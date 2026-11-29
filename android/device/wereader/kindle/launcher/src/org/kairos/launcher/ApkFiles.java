package org.kairos.launcher;

import java.io.File;
import java.io.IOException;
import java.util.ArrayList;
import java.util.Collections;
import java.util.Comparator;
import java.util.List;
import java.util.Locale;

/** The USB inbox is read-only inside Android; never traverse outside it. */
final class ApkFiles {
    static final File INBOX = new File("/kairos-apks");
    static final long MAX_BYTES = 512L * 1024 * 1024;
    static final int MAX_FILES = 256;

    static File resolve(File root, String name) throws IOException {
        if (name == null || name.isEmpty() || name.indexOf('/') >= 0 ||
                name.indexOf('\\') >= 0 || !name.toLowerCase(Locale.ROOT).endsWith(".apk")) {
            throw new IOException("Choose a single APK file from the inbox.");
        }
        File path = new File(root, name).getAbsoluteFile();
        if (!root.getAbsoluteFile().equals(root.getCanonicalFile()) ||
                !path.equals(path.getCanonicalFile()) || !path.isFile() || !path.canRead()) {
            throw new IOException("This APK is missing, unreadable or a symbolic link.");
        }
        long bytes = path.length();
        if (bytes <= 0 || bytes > MAX_BYTES) throw new IOException("APK size must be between 1 byte and 512 MiB.");
        return path;
    }

    static List<File> list(File root) throws IOException {
        if (!root.isDirectory()) throw new IOException("The APK inbox is unavailable. Exit Kairos and reopen it.");
        File[] files = root.listFiles();
        if (files == null) throw new IOException("The APK inbox could not be read.");
        ArrayList<File> result = new ArrayList<File>();
        for (File path : files) {
            try { result.add(resolve(root, path.getName())); }
            catch (IOException unsupported) { continue; }
            if (result.size() > MAX_FILES) throw new IOException("Keep at most 256 APKs in the inbox, then refresh.");
        }
        Collections.sort(result, new Comparator<File>() {
            @Override public int compare(File a, File b) { return a.getName().compareToIgnoreCase(b.getName()); }
        });
        return result;
    }
}
