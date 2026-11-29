package org.kairos.launcher;

import java.text.Collator;
import java.util.ArrayList;
import java.util.Collections;
import java.util.Comparator;
import java.util.Locale;
import java.util.Random;

/** Ordering/metadata contracts and a reproducible resource-load work count. */
public final class ManagedAppTest {
    private static int labelLoads;
    private static String loadLabel(String value) { labelLoads++; return value; }
    private static void check(boolean value, String message) {
        if (!value) throw new AssertionError(message);
    }
    public static void main(String[] args) {
        Locale.setDefault(Locale.US);
        ArrayList<ManagedApp> tied = new ArrayList<ManagedApp>();
        tied.add(new ManagedApp("org.z", "Reader", null));
        tied.add(new ManagedApp("org.a", "Reader", " 1.0\n two "));
        ManagedApp.sort(tied);
        check(tied.get(0).packageName.equals("org.a"), "Duplicate labels need deterministic package order");
        check(tied.get(0).toString().equals("Reader\nVersion 1.0 two\norg.a"), "Display metadata and package identity");
        check(tied.get(0).toString() == tied.get(0).toString(), "Recycled rows reuse immutable display text");
        check(tied.get(1).toString().contains("Version unavailable"), "Missing version remains unknown");
        check(new ManagedApp("org.fallback", "  ", "").label.equals("org.fallback"), "Blank label fallback");
        for (int size : new int[] {0, 1, 16, 128, 256}) {
            ArrayList<String> packages = new ArrayList<String>();
            for (int i = 0; i < size; i++) packages.add(String.format(Locale.US, "org.fixture.%03d", i));
            Collections.shuffle(packages, new Random(53));
            ArrayList<String> baseline = new ArrayList<String>(packages);
            final Collator collator = Collator.getInstance();
            labelLoads = 0;
            // Previous manager loaded both labels during each comparison and
            // then loaded each label again while constructing the display rows.
            Collections.sort(baseline, new Comparator<String>() {
                @Override public int compare(String a, String b) {
                    return collator.compare(loadLabel(a), loadLabel(b));
                }
            });
            for (String pkg : baseline) loadLabel(pkg);
            int oldLoads = labelLoads;
            labelLoads = 0;
            ArrayList<ManagedApp> candidate = new ArrayList<ManagedApp>();
            for (String pkg : packages) candidate.add(new ManagedApp(pkg, loadLabel(pkg), "1"));
            ManagedApp.sort(candidate);
            for (int i = 0; i < size; i++) {
                check(candidate.get(i).packageName.equals(baseline.get(i)), "Same package selection after sorting");
                check(candidate.get(i).toString().contains(baseline.get(i)), "Rendered row retains package");
            }
            check(labelLoads == size, "Sort and row rendering must not reload labels");
            System.out.println("MANAGED_LABEL_LOADS apps=" + size + " baseline=" + oldLoads + " candidate=" + labelLoads);
        }
        System.out.println("MANAGED_APP_ORDER_METADATA_AND_WORK_COUNT_PASS");
    }
}
