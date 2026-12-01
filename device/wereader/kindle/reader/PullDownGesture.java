package org.wereader.kindle;

/** Bounded top-edge recognizer; no Android dependencies or retained book data. */
final class PullDownGesture {
    static final int PASS = 0, HOLD = 1, FLUSH = 2, OPEN = 3, DROP = 4;
    static final int DOWN = 0, UP = 1, MOVE = 2, CANCEL = 3;
    static final long TIMEOUT_MS = 700;
    private static final int IDLE = 0, PENDING = 1, PASSING = 2, CONSUMING = 3;
    private int state;
    private float originX, originY;
    private long started;

    boolean pending() { return state == PENDING; }
    void reset() { state = IDLE; }
    void consumeUntilEnd() { state = CONSUMING; }
    void timeout() { if (state == PENDING) state = PASSING; }

    int event(int action, float x, float y, long when, int pointers, boolean enabled) {
        if (action == DOWN) {
            state = enabled && pointers == 1 && y >= 0 && y <= 64 ? PENDING : PASSING;
            originX = x; originY = y; started = when;
            return state == PENDING ? HOLD : PASS;
        }
        if (state == CONSUMING) {
            if (action == UP || action == CANCEL) state = IDLE;
            return DROP;
        }
        if (state != PENDING) {
            if (action == UP || action == CANCEL) state = IDLE;
            return PASS;
        }
        float dx = Math.abs(x - originX), dy = y - originY;
        long elapsed = when - started;
        if (!enabled || pointers != 1 || elapsed < 0 || elapsed > TIMEOUT_MS ||
                dy < -24 || dx > 80 || (action != MOVE && action != UP)) {
            state = action == UP || action == CANCEL ? IDLE : PASSING;
            return FLUSH;
        }
        if (dy >= 160 && dy >= dx * 2) {
            state = action == UP ? IDLE : CONSUMING;
            return OPEN;
        }
        if (action == UP) { state = IDLE; return FLUSH; }
        return HOLD;
    }
}
