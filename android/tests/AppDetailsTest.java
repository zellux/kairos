package org.kairos.launcher;

import java.util.ArrayList;
import java.util.Random;
import java.util.concurrent.Callable;
import java.util.concurrent.CountDownLatch;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import java.util.concurrent.Future;
import java.util.concurrent.TimeUnit;

public final class AppDetailsTest {
    private static void check(boolean value, String message) {
        if (!value) throw new AssertionError(message);
    }
    private static String previous(CharSequence value) {
        String text = value == null ? "" : value.toString().replaceAll("[\\s\\p{Cntrl}]+", " ").trim();
        if (text.isEmpty()) return "";
        return text.codePointCount(0, text.length()) > 40 ?
                text.substring(0, text.offsetByCodePoints(0, 39)) + "\u2026" : text;
    }
    public static void main(String[] args) throws Exception {
        long now = 1800000000000L;
        check(AppDetails.lastOpened(0, now).equals("No launch recorded"), "Unknown history must not invent use");
        check(AppDetails.lastOpened(now + 1, now).endsWith("time unavailable"), "Clock rollback must not invent recency");
        check(AppDetails.lastOpened(now - 59999, now).endsWith("just now"), "Minute boundary");
        check(AppDetails.lastOpened(now - 60000, now).endsWith("1 min ago"), "One minute");
        check(AppDetails.lastOpened(now - 3600000, now).endsWith("1 h ago"), "Hour boundary");
        check(AppDetails.lastOpened(now - 86400000, now).endsWith("1 d ago"), "Day boundary");
        check(AppDetails.version(null).isEmpty(), "Unknown version");
        check(AppDetails.version("  1.0\n\tbuild 2  ").equals("1.0 build 2"), "Version whitespace");
        StringBuilder text = new StringBuilder();
        for (int i = 0; i < 80; i++) text.append("\ud83d\udcd6");
        String bounded = AppDetails.version(text);
        check(bounded.codePointCount(0, bounded.length()) == 40 && bounded.endsWith("\u2026"), "Bounded Unicode metadata");
        check(AppDetails.line("", 0, now).equals("Version unavailable  \u00b7  No launch recorded"), "Honest fallback line");
        final ArrayList<String> inputs = new ArrayList<String>();
        final ArrayList<String> expected = new ArrayList<String>();
        inputs.add(null);
        Random random = new Random(66);
        String[] units = {"1", ".", "a", " ", "\t", "\n", "\u0000", "\u001f", "\u007f",
                          "\u0085", "\u00a0", "\u2003", "\ud83d\udcd6", "\ud83d"};
        for (int i = 0; i < 256; i++) {
            StringBuilder input = new StringBuilder();
            for (int j = 0; j < i; j++) input.append(units[random.nextInt(units.length)]);
            inputs.add(input.toString());
            check(AppDetails.version(input).equals(previous(input)), "CharSequence snapshot equivalence");
        }
        for (char value = '!'; value <= '~'; value++) inputs.add(String.valueOf(value));
        for (int length : new int[] {1, 39, 40, 41}) {
            StringBuilder input = new StringBuilder();
            for (int i = 0; i < length; i++) input.append((char) ('!' + i % 94));
            inputs.add(input.toString());
            check(AppDetails.version(input).equals(previous(input)), "Printable ASCII length boundary");
        }
        for (String input : inputs) expected.add(previous(input));
        ExecutorService workers = Executors.newFixedThreadPool(4);
        final CountDownLatch start = new CountDownLatch(1);
        try {
            ArrayList<Future<Boolean>> checks = new ArrayList<Future<Boolean>>();
            for (int worker = 0; worker < 4; worker++) {
                final int offset = worker;
                checks.add(workers.submit(new Callable<Boolean>() {
                    @Override public Boolean call() throws Exception {
                        start.await();
                        for (int i = 0; i < 1000; i++) {
                            int index = (i + offset) % inputs.size();
                            check(AppDetails.version(inputs.get(index)).equals(expected.get(index)),
                                    "Concurrent formatting mixed matcher state");
                        }
                        return true;
                    }
                }));
            }
            start.countDown();
            for (Future<Boolean> result : checks) check(result.get(10, TimeUnit.SECONDS), "Concurrent formatting");
        } finally { start.countDown(); workers.shutdownNow(); }
        System.out.println("VERSION_FORMAT_EQUIVALENCE inputs=" + inputs.size() + " concurrent_calls=4000 workers=4 PASS");
        System.out.println("APP_DETAILS_FORMAT_AND_CLOCK_BOUNDARIES_PASS");
    }
}
