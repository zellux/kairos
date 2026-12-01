package org.kairos.launcher;

import java.util.Locale;

/** Nonnegative byte accounting; format deterministically without device locale. */
final class StorageSizes {
    static long sum(long... values) {
        long total = 0;
        for (long value : values) {
            if (value < 0) throw new IllegalArgumentException("Unavailable size");
            if (Long.MAX_VALUE - total < value) throw new IllegalArgumentException("Size overflow");
            total += value;
        }
        return total;
    }
    static String format(long bytes) {
        if (bytes < 0) return "Unavailable";
        if (bytes < 1024) return bytes + " B";
        if (bytes < 1024 * 1024) return String.format(Locale.US, "%.1f KiB", bytes / 1024.0);
        if (bytes < 1024L * 1024 * 1024) return String.format(Locale.US, "%.1f MiB", bytes / (1024.0 * 1024));
        return String.format(Locale.US, "%.2f GiB", bytes / (1024.0 * 1024 * 1024));
    }
}
