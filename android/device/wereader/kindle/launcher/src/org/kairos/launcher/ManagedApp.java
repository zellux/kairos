package org.kairos.launcher;

import java.text.Collator;
import java.util.Collections;
import java.util.Comparator;
import java.util.List;

/** Lightweight query snapshot; sorting never reopens application resources. */
final class ManagedApp {
    final String packageName, label;
    private final String description;

    ManagedApp(String packageName, CharSequence label, CharSequence version) {
        this.packageName = packageName;
        this.label = CatalogLabels.normalize(label, packageName);
        String normalized = AppDetails.version(version);
        String versionText = normalized.isEmpty() ? "unavailable" : normalized;
        description = this.label + "\nVersion " + versionText + "\n" + packageName;
    }

    static void sort(List<ManagedApp> apps) {
        final Collator collator = Collator.getInstance();
        Collections.sort(apps, new Comparator<ManagedApp>() {
            @Override public int compare(ManagedApp a, ManagedApp b) {
                int order = collator.compare(a.label, b.label);
                return order != 0 ? order : a.packageName.compareTo(b.packageName);
            }
        });
    }

    @Override public String toString() {
        return description;
    }
}
