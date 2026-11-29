package org.wereader.kindle;

public final class StartupProgressTest {
    private static void check(boolean value, String message) {
        if (!value) throw new AssertionError(message);
    }
    public static void main(String[] args) {
        StartupProgress progress = new StartupProgress();
        check(progress.step() == StartupProgress.START, "Unknown startup must not imply completion");
        check(!progress.update("Starting Android", false), "Repeated first milestone should not redraw");
        check(progress.update("Preparing applications", false), "Real prepare milestone must advance");
        float prepared = progress.fraction();
        check(!progress.update("unknown", false) && progress.fraction() == prepared,
                "Missing or stale stage must not move backwards");
        check(progress.update("Opening applications", false), "Real launch milestone must advance");
        check(progress.fraction() < 1, "Launch request is not readiness");
        check(!progress.update("Preparing applications", false), "Delayed stage must not regress");
        check(progress.update(null, true) && progress.fraction() == 1,
                "Only accepted readiness may complete progress");
        check(!progress.update("Starting Android", false) && progress.step() == StartupProgress.READY,
                "Completed progress must not restart on stale input");
        StartupProgress skipped = new StartupProgress();
        check(skipped.update("Opening applications", false) && skipped.step() == StartupProgress.OPEN,
                "Late UI attachment must use the observed stage without replay or delay");
        System.out.println("STARTUP_PROGRESS_MILESTONES_PASS");
    }
}
