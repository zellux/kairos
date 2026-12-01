package org.kairos.launcher;

import java.lang.management.ManagementFactory;

/** Host repeated-formatting allocations/CPU, not Android startup timing. */
public final class VersionFormatBenchmark {
    private static volatile int checksum;
    private static final String[] INPUTS = {"0.1", "2.1.2.10245900", " 1.0 beta ", "4\n\tbuild 2", "", null,
            "1.0\u0000release", "12.34.56"};
    private static String baseline(CharSequence value) {
        String text = value == null ? "" : value.toString().replaceAll("[\\s\\p{Cntrl}]+", " ").trim();
        if (text.isEmpty()) return "";
        if (text.codePointCount(0, text.length()) > 40)
            text = text.substring(0, text.offsetByCodePoints(0, 39)) + "\u2026";
        return text;
    }
    private static void run(boolean candidate, int trial, com.sun.management.ThreadMXBean bean) {
        long thread = Thread.currentThread().getId();
        long beforeBytes = bean.getThreadAllocatedBytes(thread);
        long beforeCpu = bean.getCurrentThreadCpuTime();
        for (int i = 0; i < 1000; i++) {
            for (String input : INPUTS) checksum += (candidate ? AppDetails.version(input) : baseline(input)).length();
        }
        long cpu = bean.getCurrentThreadCpuTime() - beforeCpu;
        long bytes = bean.getThreadAllocatedBytes(thread) - beforeBytes;
        if (trial >= 0) System.out.println(trial + "\t" + (candidate ? "candidate" : "baseline") +
                "\t8000\t" + cpu + "\t" + bytes);
    }
    public static void main(String[] args) {
        int warmups = args.length == 0 ? 60 : Integer.parseInt(args[0]);
        if (warmups < 0 || warmups > 1000) throw new IllegalArgumentException("Warmup pairs outside 0..1000");
        com.sun.management.ThreadMXBean bean = (com.sun.management.ThreadMXBean) ManagementFactory.getThreadMXBean();
        if (!bean.isThreadAllocatedMemorySupported() || !bean.isCurrentThreadCpuTimeSupported())
            throw new AssertionError("Host allocation/CPU counter unavailable");
        bean.setThreadAllocatedMemoryEnabled(true);
        bean.setThreadCpuTimeEnabled(true);
        for (String input : INPUTS) {
            if (!AppDetails.version(input).equals(baseline(input))) throw new AssertionError("Formatting changed");
        }
        for (int i = 0; i < warmups; i++) { run(false, -1, bean); run(true, -1, bean); }
        System.out.println("VERSION_FORMAT_WARMUP_PAIRS n=" + warmups);
        System.out.println("trial\tmode\tnormalizations\tthread_cpu_nanoseconds\tthread_allocated_bytes");
        for (int i = 0; i < 12; i++) {
            boolean first = i % 2 == 0;
            run(first, i, bean); run(!first, i, bean);
        }
    }
}
