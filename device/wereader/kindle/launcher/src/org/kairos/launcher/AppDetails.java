package org.kairos.launcher;

import java.util.regex.Pattern;

/** Compact metadata without polling, usage permissions or timezone assumptions. */
final class AppDetails {
    private static final class VersionPattern {
        static final Pattern SPACE = Pattern.compile("[\\s\\p{Cntrl}]+");
    }

    private static boolean plainVersion(String text) {
        if (text.length() > 40) return false;
        for (int index = 0; index < text.length(); index++) {
            char value = text.charAt(index);
            if (value < '!' || value > '~') return false;
        }
        return true;
    }

    static String version(CharSequence value) {
        if (value == null) return "";
        String text = value.toString();
        // Printable, non-space ASCII already satisfies both normalization and
        // the code-point bound. Unicode/control/long input keeps the regex path.
        if (plainVersion(text)) return text;
        text = VersionPattern.SPACE.matcher(text).replaceAll(" ").trim();
        if (text.isEmpty()) return "";
        if (text.codePointCount(0, text.length()) > 40) {
            text = text.substring(0, text.offsetByCodePoints(0, 39)) + "\u2026";
        }
        return text;
    }
    static String lastOpened(long recorded, long now) {
        if (recorded <= 0) return "No launch recorded";
        if (now < recorded) return "Last opened: time unavailable";
        long age = (now - recorded) / 60000;
        if (age == 0) return "Last opened just now";
        if (age < 60) return "Last opened " + age + " min ago";
        age /= 60;
        if (age < 24) return "Last opened " + age + " h ago";
        return "Last opened " + (age / 24) + " d ago";
    }
    static String line(String version, long recorded, long now) {
        return (version.isEmpty() ? "Version unavailable" : "Version " + version) +
                "  \u00b7  " + lastOpened(recorded, now);
    }
}
