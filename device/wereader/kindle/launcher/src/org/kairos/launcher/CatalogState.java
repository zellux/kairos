package org.kairos.launcher;

/** Main-thread query lease: coalesce events and reject superseded snapshots. */
final class CatalogState {
    private long revision;
    private long serial;
    private long active;
    private long activeRevision;
    private boolean valid;
    private boolean closed;

    boolean valid() { return valid && !closed; }
    boolean busy() { return active != 0; }
    long queryCount() { return serial; }
    boolean current(long token) {
        return !closed && token != 0 && token == active && activeRevision == revision;
    }

    void invalidate() {
        revision++;
        valid = false;
    }

    long begin() {
        if (closed || valid || active != 0) return 0;
        active = ++serial;
        activeRevision = revision;
        return active;
    }

    boolean finish(long token, boolean success) {
        if (token == 0 || token != active) return false;
        active = 0;
        valid = success && !closed && activeRevision == revision;
        return valid;
    }

    void close() {
        closed = true;
        valid = false;
        active = 0;
    }
}
