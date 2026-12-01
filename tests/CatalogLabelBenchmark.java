package org.kairos.launcher;

import java.lang.management.ManagementFactory;

/** Host CPU microbenchmark of pathological labels, not normal app startup. */
public final class CatalogLabelBenchmark {
    private static volatile int checksum;
    private static String baseline(String value) {
        String label = value.trim();
        if (label.isEmpty()) label = "fallback";
        if (label.codePointCount(0, label.length()) > 128)
            label = label.substring(0, label.offsetByCodePoints(0, 127)) + "\u2026";
        return label;
    }
    private static void run(String label, boolean candidate, int trial,
                            java.lang.management.ThreadMXBean bean) {
        long before = bean.getCurrentThreadCpuTime();
        for (int i = 0; i < 100; i++) {
            String result = candidate ? CatalogLabels.normalize(label, "fallback") : baseline(label);
            checksum += result.length();
        }
        long cpu = bean.getCurrentThreadCpuTime() - before;
        if (trial >= 0) System.out.println(trial + "\t" + (candidate ? "candidate" : "baseline") +
                "\t100\t" + cpu);
    }
    public static void main(String[] args) {
        java.lang.management.ThreadMXBean bean = ManagementFactory.getThreadMXBean();
        if (!bean.isCurrentThreadCpuTimeSupported()) throw new AssertionError("CPU counter unavailable");
        bean.setThreadCpuTimeEnabled(true);
        StringBuilder value = new StringBuilder();
        // Include supplementary characters so this exercises code-point work
        // rather than a host JDK's possible ASCII-only implementation shortcut.
        for (int i = 0; i < 50000; i++) value.append("a\ud83d\udcd6");
        String label = value.toString();
        if (!baseline(label).equals(CatalogLabels.normalize(label, "fallback")))
            throw new AssertionError("Label text changed");
        for (int i = 0; i < 5; i++) { run(label, false, -1, bean); run(label, true, -1, bean); }
        System.out.println("trial\tmode\tnormalizations\tthread_cpu_nanoseconds");
        for (int i = 0; i < 12; i++) {
            boolean first = i % 2 == 0;
            run(label, first, i, bean); run(label, !first, i, bean);
        }
    }
}
