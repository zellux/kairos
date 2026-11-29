package org.kairos.launcher;

import java.util.HashSet;
import java.util.Set;
import java.util.concurrent.CountDownLatch;
import java.util.concurrent.TimeUnit;
import java.util.concurrent.atomic.AtomicInteger;
import java.util.concurrent.atomic.AtomicReference;

/** Block a real worker to exercise replacement, lifecycle and shutdown races. */
public final class LatestQueryTest {
    private static void check(boolean ok, String message) {
        if (!ok) throw new AssertionError(message);
    }
    private static void await(CountDownLatch latch) {
        try { check(latch.await(5, TimeUnit.SECONDS), "Timed out waiting for worker"); }
        catch (InterruptedException failure) { throw new AssertionError(failure); }
    }
    public static void main(String[] args) {
        final LatestQuery queries = new LatestQuery();
        final CountDownLatch running = new CountDownLatch(1), release = new CountDownLatch(1), done = new CountDownLatch(1);
        final AtomicInteger calls = new AtomicInteger(), selected = new AtomicInteger();
        final Set<Long> threads = new HashSet<Long>();
        final AtomicReference<Thread> idleWorker = new AtomicReference<Thread>();
        try {
            queries.submit(new Runnable() { @Override public void run() {
                calls.incrementAndGet(); threads.add(Thread.currentThread().getId());
                idleWorker.set(Thread.currentThread());
                running.countDown(); await(release);
            } });
            await(running);
            for (int i = 1; i <= 32; i++) {
                final int id = i;
                queries.submit(new Runnable() { @Override public void run() {
                    calls.incrementAndGet(); threads.add(Thread.currentThread().getId());
                    selected.set(id); done.countDown();
                } });
            }
            release.countDown(); await(done);
            check(calls.get() == 2 && selected.get() == 32, "Only running and latest query should execute");
            check(threads.size() == 1, "Refresh burst must not spawn concurrent workers");
            System.out.println("LATEST_QUERY_BURST submitted=33 executed=2 worker_threads=1 superseded=31");
            try { idleWorker.get().join(5000); }
            catch (InterruptedException failure) { throw new AssertionError(failure); }
            check(!idleWorker.get().isAlive(), "Inactive manager must release its worker thread");
            System.out.println("LATEST_QUERY_IDLE worker_threads=0");

            final CountDownLatch paused = new CountDownLatch(1), resume = new CountDownLatch(1), resumed = new CountDownLatch(1);
            queries.submit(new Runnable() { @Override public void run() { paused.countDown(); await(resume); } });
            await(paused);
            queries.submit(new Runnable() { @Override public void run() { selected.set(-1); } });
            queries.discardPending();
            queries.submit(new Runnable() { @Override public void run() { resumed.countDown(); } });
            resume.countDown(); await(resumed);
            check(selected.get() == 32, "Paused page's pending query ran after resume");

            final CountDownLatch closing = new CountDownLatch(1), interrupted = new CountDownLatch(1);
            queries.submit(new Runnable() { @Override public void run() {
                closing.countDown();
                try { new CountDownLatch(1).await(); }
                catch (InterruptedException expected) { interrupted.countDown(); }
            } });
            await(closing);
            queries.submit(new Runnable() { @Override public void run() { selected.set(-2); } });
            queries.close(); await(interrupted);
            queries.submit(new Runnable() { @Override public void run() { selected.set(-3); } });
            check(selected.get() == 32, "Destroy must reject pending and future work");
            System.out.println("LATEST_QUERY_REPLACEMENT_PAUSE_RESUME_AND_SHUTDOWN_PASS");
        } finally { release.countDown(); queries.close(); }
    }
}
