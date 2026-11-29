package org.kairos.launcher;

import java.util.concurrent.ArrayBlockingQueue;
import java.util.concurrent.ThreadFactory;
import java.util.concurrent.ThreadPoolExecutor;
import java.util.concurrent.TimeUnit;

/** One running read and at most the latest waiting read for this Activity. */
final class LatestQuery {
    private final ThreadPoolExecutor worker = new ThreadPoolExecutor(1, 1, 1,
            TimeUnit.SECONDS, new ArrayBlockingQueue<Runnable>(1), new ThreadFactory() {
                @Override public Thread newThread(Runnable task) {
                    return new Thread(task, "kairos-manager-query");
                }
            });

    LatestQuery() { worker.allowCoreThreadTimeOut(true); }

    synchronized void submit(Runnable task) {
        if (worker.isShutdown()) return;
        worker.getQueue().clear();
        worker.execute(task);
    }

    synchronized void discardPending() { worker.getQueue().clear(); }

    synchronized void close() { worker.shutdownNow(); }
}
