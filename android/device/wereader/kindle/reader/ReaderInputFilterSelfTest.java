package org.wereader.kindle;

import android.os.Handler;
import android.os.Looper;
import android.os.SystemClock;
import android.view.InputDevice;
import android.view.InputEvent;
import android.view.MotionEvent;
import android.view.WindowManagerPolicy;
import java.util.ArrayList;

/** Direct filter tests: no registration, input injection, window or panel use. */
final class ReaderInputFilterSelfTest {
    private static final int FLAGS = WindowManagerPolicy.FLAG_PASS_TO_USER | 0x123;
    private static final class Menu implements ReaderInputFilter.Menu {
        boolean enabled = true;
        int opened;
        @Override public boolean enabled() { return enabled; }
        @Override public void open() { opened++; enabled = false; }
    }
    private static final class Sample {
        int action, flags;
        float x, y;
        long when;
        long down;
        Sample(MotionEvent event, int flags) {
            action = event.getActionMasked(); x = event.getX(); y = event.getY();
            when = event.getEventTime(); this.flags = flags;
            down = event.getDownTime();
        }
    }
    private static final class Filter extends ReaderInputFilter {
        final ArrayList<Sample> sent = new ArrayList<Sample>();
        long down;
        Filter(Menu menu) { super(Looper.myLooper(), menu); }
        boolean blocked;
        @Override boolean panelBlocked() { return blocked; }
        @Override public void sendInputEvent(InputEvent event, int flags) {
            sent.add(new Sample((MotionEvent) event, flags));
        }
        void event(int action, float x, float y, long when, int flags) {
            if (action == MotionEvent.ACTION_DOWN) down = when;
            MotionEvent event = MotionEvent.obtain(down, when, action, x, y, 0);
            event.setSource(InputDevice.SOURCE_TOUCHSCREEN);
            onInputEvent(event, flags);
            event.recycle();
        }
    }
    private static void check(boolean value, String message) {
        if (!value) throw new AssertionError(message);
    }
    static void run() {
        long now = SystemClock.uptimeMillis() - 1000;
        Menu menu = new Menu();
        Filter f = new Filter(menu);
        f.event(0, 600, 400, now, FLAGS);
        f.event(2, 620, 450, now + 10, FLAGS);
        f.event(1, 620, 450, now + 20, FLAGS);
        check(f.sent.size() == 3 && menu.opened == 0, "Normal body input changed");
        check(f.sent.get(1).x == 620 && f.sent.get(1).when == now + 10 &&
                f.sent.get(1).down == now && f.sent.get(1).flags == FLAGS, "Coordinates/time/policy changed");
        f.sent.clear();
        f.event(0, 600, 20, now + 30, FLAGS);
        check(f.sent.isEmpty(), "Edge candidate leaked DOWN");
        f.event(1, 600, 20, now + 40, FLAGS);
        check(f.sent.size() == 2 && f.sent.get(0).action == 0 && f.sent.get(1).action == 1,
                "Edge tap did not replay its complete stream");
        f.sent.clear();
        f.event(0, 600, 20, now + 50, FLAGS);
        f.event(2, 610, 220, now + 100, FLAGS);
        f.event(1, 610, 240, now + 150, FLAGS);
        check(f.sent.isEmpty() && menu.opened == 1, "Recognized swipe reached the app");
        menu.enabled = true;
        f.event(0, 600, 20, now + 160, FLAGS);
        f.event(2, 600, 100, now + 170, 0);
        f.event(1, 600, 100, now + 175, FLAGS);
        check(f.sent.isEmpty(), "Blocked candidate leaked an orphan UP");
        f.event(0, 600, 400, now + 176, FLAGS);
        f.event(2, 600, 420, now + 177, 0);
        f.event(1, 600, 420, now + 178, FLAGS);
        check(f.sent.size() == 2 && f.sent.get(1).action == MotionEvent.ACTION_CANCEL,
                "Screen-off did not cancel the app's delivered stream");
        f.sent.clear();
        f.event(0, 600, 20, now + 180, FLAGS);
        for (int i = 1; i < 128; i++) f.event(2, 600, 20 + i / 4, now + 180 + i, FLAGS);
        f.event(1, 600, 60, now + 400, FLAGS);
        check(f.sent.size() == 129 && menu.opened == 1, "Bounded buffer broke event forwarding");
        f.sent.clear();
        f.event(0, 600, 400, now + 410, FLAGS);
        f.blocked = true;
        f.blockTouches();
        check(f.sent.size() == 2 && f.sent.get(1).action == MotionEvent.ACTION_CANCEL &&
                f.sent.get(1).flags == FLAGS, "Panel sleep did not cancel the delivered touch");
        f.event(1, 600, 400, now + 420, FLAGS);
        f.event(0, 600, 20, now + 430, FLAGS);
        f.event(2, 600, 250, now + 440, FLAGS);
        f.event(1, 600, 250, now + 450, FLAGS);
        check(f.sent.size() == 2 && menu.opened == 1, "Sleeping panel leaked input or opened a menu");
        f.blocked = false;
        f.event(0, 600, 400, now + 460, FLAGS);
        f.event(1, 600, 400, now + 470, FLAGS);
        check(f.sent.size() == 4, "Panel wake did not restore ordinary input");
        final Filter timed = new Filter(new Menu());
        timed.event(0, 600, 20, now, FLAGS);
        new Handler().postDelayed(new Runnable() {
            @Override public void run() {
                check(timed.sent.size() == 1 && timed.sent.get(0).action == 0,
                        "Timeout did not release held DOWN");
                timed.event(1, 600, 20, SystemClock.uptimeMillis(), FLAGS);
                check(timed.sent.size() == 2 && timed.sent.get(1).action == 1,
                        "Timeout orphaned the later UP");
                System.out.println("READER_FILTER_SELF_TEST_PASS forwarding, flags, order, swipe, policy, buffer, timeout");
                Looper.myLooper().quit();
            }
        }, PullDownGesture.TIMEOUT_MS + 100);
        Looper.loop();
    }
}
