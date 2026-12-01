package org.kairos.launcher;

/** Bound retained labels without splitting a supplementary Unicode character. */
final class CatalogLabels {
    static String normalize(CharSequence value, String fallback) {
        String label = value == null ? "" : value.toString().trim();
        if (label.isEmpty()) label = fallback;
        // A code point occupies at most two UTF-16 units. Oversized labels
        // cannot fit, so do not scan their entire contents just to truncate.
        if (label.length() > 256 || label.codePointCount(0, label.length()) > 128) {
            label = label.substring(0, label.offsetByCodePoints(0, 127)) + "\u2026";
        }
        return label;
    }
}
