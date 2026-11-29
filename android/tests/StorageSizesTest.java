package org.kairos.launcher;

public final class StorageSizesTest {
    public static void main(String[] args) {
        if (StorageSizes.sum(1024, 2048, 0) != 3072) throw new AssertionError("Storage total");
        if (!StorageSizes.format(1024 * 1024).equals("1.0 MiB")) throw new AssertionError("MiB units");
        if (!StorageSizes.format(0).equals("0 B")) throw new AssertionError("Measured zero");
        if (!StorageSizes.format(-1).equals("Unavailable")) throw new AssertionError("Unavailable is not zero");
        try { StorageSizes.sum(1, -1); throw new AssertionError("Negative size"); } catch (IllegalArgumentException expected) { }
        try { StorageSizes.sum(Long.MAX_VALUE, 1); throw new AssertionError("Overflow"); } catch (IllegalArgumentException expected) { }
        System.out.println("STORAGE_UNITS_AND_UNKNOWN_ACCOUNTING_PASS");
    }
}
