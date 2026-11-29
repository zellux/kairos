package org.wereader.kindle;

/** Milestone progress, not an elapsed-time estimate or a background animation. */
final class StartupProgress {
    static final int START = 0, PREPARE = 1, OPEN = 2, READY = 3;
    private static final String[] LABELS = {
        "Starting Kairos", "Preparing your apps", "Opening your library", "Ready"
    };
    private int step = START;

    boolean update(String stage, boolean ready) {
        int next = ready ? READY : "Opening applications".equals(stage) ? OPEN :
                "Preparing applications".equals(stage) ? PREPARE : START;
        if (next <= step) return false;
        step = next;
        return true;
    }
    int step() { return step; }
    String label() { return LABELS[step]; }
    float fraction() { return step == READY ? 1f : (step + .5f) / READY; }
}
