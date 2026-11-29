package org.kairos.launcher;

public final class CatalogStateTest {
    private static void check(boolean value, String message) {
        if (!value) throw new AssertionError(message);
    }

    public static void main(String[] args) {
        CatalogState state = new CatalogState();
        long first = state.begin();
        check(first != 0 && state.busy(), "Initial query not leased");
        check(state.current(first), "Fresh query not current");
        check(state.begin() == 0, "Concurrent query accepted");
        state.invalidate();
        state.invalidate();
        check(!state.current(first), "Invalidation left query current");
        check(!state.finish(first, true), "Package event accepted stale catalog");
        check(!state.busy() && !state.valid(), "Stale completion blocked retry");
        long second = state.begin();
        check(state.finish(second, true) && state.valid(), "Fresh snapshot rejected");
        for (int i = 0; i < 100; i++) check(state.begin() == 0, "Resume queried valid cache");
        check(state.queryCount() == 2, "Cache hit changed query count");
        state.invalidate();
        long failed = state.begin();
        check(!state.finish(failed, false) && !state.valid(), "Failure cached as valid");
        long retry = state.begin();
        check(retry != failed, "Retry reused a stale token");
        check(!state.finish(failed, true) && state.busy(), "Late callback consumed retry");
        check(state.finish(retry, true), "Retry did not recover");
        state.invalidate();
        long last = state.begin();
        state.close();
        check(!state.finish(last, true) && state.begin() == 0, "Destroyed catalog revived");

        check(CatalogLabels.normalize(null, "fallback").equals("fallback"), "Null label");
        check(CatalogLabels.normalize("  ", "fallback").equals("fallback"), "Blank label");
        check(CatalogLabels.normalize("  Reader  ", "fallback").equals("Reader"), "Whitespace");
        StringBuilder longLabel = new StringBuilder();
        for (int i = 0; i < 200; i++) longLabel.append("\ud83d\udcd6");
        String bounded = CatalogLabels.normalize(longLabel, "fallback");
        check(bounded.codePointCount(0, bounded.length()) == 128, "Unbounded retained label");
        check(bounded.endsWith("\u2026") && !Character.isHighSurrogate(
                bounded.charAt(bounded.length() - 2)), "Split Unicode character");
        for (int length : new int[] {1, 127, 128, 129, 256, 100000}) {
            for (String unit : new String[] {"a", "\ud83d\udcd6", "\ud83d"}) {
                StringBuilder input = new StringBuilder();
                for (int i = 0; i < length; i++) input.append(unit);
                String original = input.toString();
                String expected = original.codePointCount(0, original.length()) > 128 ?
                        original.substring(0, original.offsetByCodePoints(0, 127)) + "\u2026" : original;
                check(CatalogLabels.normalize(original, "fallback").equals(expected),
                        "Length shortcut changed Unicode or truncation boundary");
            }
        }
        System.out.println("PASS: coalesced catalog leases, cache hits, invalidation races, retry, destruction and bounded Unicode labels");
    }
}
