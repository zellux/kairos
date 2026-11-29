package org.kairos.launcher;

import java.lang.management.ManagementFactory;
import java.util.regex.Pattern;

/** Compare against OPT-066's cached Pattern, not its earlier per-call compiler. */
public final class VersionAsciiBenchmark {
    private static final Pattern SPACE = Pattern.compile("[\\s\\p{Cntrl}]+");
    private static volatile int checksum;
    private static String baseline(CharSequence value) {
        String text = value == null ? "" : SPACE.matcher(value.toString()).replaceAll(" ").trim();
        if (text.isEmpty()) return "";
        if (text.codePointCount(0, text.length()) > 40)
            text = text.substring(0, text.offsetByCodePoints(0, 39)) + "\u2026";
        return text;
    }
    private static void run(String workload, String[] inputs, boolean candidate, int trial,
                            com.sun.management.ThreadMXBean bean) {
        long thread = Thread.currentThread().getId();
        long beforeBytes = bean.getThreadAllocatedBytes(thread);
        long beforeCpu = bean.getCurrentThreadCpuTime();
        for (int i = 0; i < 1000; i++) {
            for (String input : inputs) checksum += (candidate ? AppDetails.version(input) : baseline(input)).length();
        }
        long cpu = bean.getCurrentThreadCpuTime() - beforeCpu;
        long bytes = bean.getThreadAllocatedBytes(thread) - beforeBytes;
        if (trial >= 0) System.out.println(workload + "\t" + trial + "\t" + (candidate ? "candidate" : "baseline") +
                "\t8000\t" + cpu + "\t" + bytes);
    }
    public static void main(String[] args) {
        String workload = args.length == 0 ? "ascii" : args[0];
        String[] inputs;
        if ("ascii".equals(workload)) inputs = new String[] {"0.1", "2.1.2.10245900", "1.0-beta", "v6.6.1", "", null,
                "12.34.56", "1234567890123456789012345678901234567890"};
        else if ("mixed".equals(workload)) inputs = new String[] {"0.1", "2.1.2.10245900", " 1.0 beta ", "4\n\tbuild 2", "", null,
                "1.0\u0000release", "12.34.56"};
        else throw new IllegalArgumentException("Expected ascii or mixed workload");
        com.sun.management.ThreadMXBean bean = (com.sun.management.ThreadMXBean) ManagementFactory.getThreadMXBean();
        if (!bean.isThreadAllocatedMemorySupported() || !bean.isCurrentThreadCpuTimeSupported())
            throw new AssertionError("Host allocation/CPU counter unavailable");
        bean.setThreadAllocatedMemoryEnabled(true);
        bean.setThreadCpuTimeEnabled(true);
        for (String input : inputs) if (!AppDetails.version(input).equals(baseline(input))) throw new AssertionError("Text changed");
        for (int i = 0; i < 60; i++) { run(workload, inputs, false, -1, bean); run(workload, inputs, true, -1, bean); }
        System.out.println("workload\ttrial\tmode\tnormalizations\tthread_cpu_nanoseconds\tthread_allocated_bytes");
        for (int i = 0; i < 12; i++) {
            boolean first = i % 2 == 0;
            run(workload, inputs, first, i, bean); run(workload, inputs, !first, i, bean);
        }
    }
}
