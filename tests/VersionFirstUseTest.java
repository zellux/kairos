package org.kairos.launcher;

import java.util.ArrayList;
import java.util.concurrent.Callable;
import java.util.concurrent.CountDownLatch;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import java.util.concurrent.Future;
import java.util.concurrent.TimeUnit;

/** Fresh JVM: race first fallback use without sharing mutable Matcher state. */
public final class VersionFirstUseTest {
    public static void main(String[] args) throws Exception {
        final String[] inputs = {" 1.0\n beta ", "v\t2.0", " \u03b2-1 ", "1\u0000release"};
        final String[] expected = {"1.0 beta", "v 2.0", "\u03b2-1", "1 release"};
        final CountDownLatch start = new CountDownLatch(1);
        ExecutorService workers = Executors.newFixedThreadPool(4);
        try {
            ArrayList<Future<Boolean>> results = new ArrayList<Future<Boolean>>();
            for (int i = 0; i < 4; i++) {
                final int index = i;
                results.add(workers.submit(new Callable<Boolean>() {
                    @Override public Boolean call() throws Exception {
                        start.await();
                        for (int repeat = 0; repeat < 1000; repeat++) {
                            if (!AppDetails.version(inputs[index]).equals(expected[index]))
                                throw new AssertionError("First-use concurrent fallback changed text");
                        }
                        return true;
                    }
                }));
            }
            start.countDown();
            for (Future<Boolean> result : results) if (!result.get(10, TimeUnit.SECONDS)) throw new AssertionError();
        } finally { start.countDown(); workers.shutdownNow(); }
        System.out.println("VERSION_FIRST_FALLBACK_CONCURRENCY_PASS calls=4000 workers=4");
    }
}
