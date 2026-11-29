package org.wereader.kindle;

import android.os.Handler;
import android.os.Looper;
import android.os.SystemProperties;
import android.view.InputDevice;
import android.view.InputEvent;
import android.view.InputFilter;
import android.view.MotionEvent;
import android.view.WindowManagerPolicy;
import java.util.ArrayList;
import java.util.HashMap;

/** Observe only private Android touch; other input passes unchanged. */
class ReaderInputFilter extends InputFilter {
    interface Menu {
        boolean enabled();
        void open();
    }
    private final Menu menu;
    private final Handler handler;
    private final PullDownGesture gesture = new PullDownGesture();
    private final ArrayList<MotionEvent> pending = new ArrayList<MotionEvent>();
    private final ArrayList<Integer> policies = new ArrayList<Integer>();
    private final HashMap<Long, MotionEvent> delivered = new HashMap<Long, MotionEvent>();
    private final HashMap<Long, Integer> deliveredPolicies = new HashMap<Long, Integer>();
    private int device, source;
    boolean installed;
    private final Runnable timeout = new Runnable() {
        @Override public void run() {
            if (gesture.pending()) { gesture.timeout(); flush(); }
        }
    };

    ReaderInputFilter(Looper looper, Menu menu) {
        super(looper);
        handler = new Handler(looper);
        this.menu = menu;
    }
    @Override public void onInstalled() {
        installed = true;
        SystemProperties.set("sys.kindle.gesture_filter", "ready");
    }
    @Override public void onUninstalled() {
        installed = false;
        discard();
        for (MotionEvent event : delivered.values()) event.recycle();
        delivered.clear();
        deliveredPolicies.clear();
        SystemProperties.set("sys.kindle.controls", "failed");
        // An external filter replaced us: let host recovery return to Kindle.
        System.exit(1);
    }
    private void discard() {
        handler.removeCallbacks(timeout);
        for (MotionEvent event : pending) event.recycle();
        pending.clear(); policies.clear();
    }
    private void flush() {
        if (panelBlocked()) { blockTouches(); return; }
        for (int i = 0; i < pending.size(); i++) forward(pending.get(i), policies.get(i));
        discard();
    }
    boolean panelBlocked() { return SystemProperties.getBoolean("sys.kindle.panel_sleep", false); }
    void blockTouches() {
        discard();
        gesture.consumeUntilEnd();
        for (MotionEvent event : new ArrayList<MotionEvent>(delivered.values())) {
            cancelForwarded(event, WindowManagerPolicy.FLAG_PASS_TO_USER);
        }
    }
    private long stream(MotionEvent event) {
        return ((long) event.getDeviceId() << 32) | (event.getSource() & 0xffffffffL);
    }
    private void forward(MotionEvent event, int flags) {
        sendInputEvent(event, flags);
        MotionEvent old = delivered.remove(stream(event));
        deliveredPolicies.remove(stream(event));
        if (old != null) old.recycle();
        if (event.getActionMasked() != MotionEvent.ACTION_UP &&
                event.getActionMasked() != MotionEvent.ACTION_CANCEL) {
            MotionEvent retained;
            if (event.getActionMasked() == MotionEvent.ACTION_POINTER_UP) {
                int bits = 0;
                for (int i = 0; i < event.getPointerCount(); i++) {
                    if (i != event.getActionIndex()) bits |= 1 << event.getPointerId(i);
                }
                retained = event.split(bits);
            } else retained = MotionEvent.obtain(event);
            delivered.put(stream(event), retained);
            deliveredPolicies.put(stream(event), flags);
        }
    }
    private void cancelForwarded(MotionEvent event, int flags) {
        MotionEvent old = delivered.remove(stream(event));
        Integer previousFlags = deliveredPolicies.remove(stream(event));
        if (old != null) {
            // Complete any stream the app already saw before screen-off policy.
            MotionEvent.PointerCoords[] coords = new MotionEvent.PointerCoords[old.getPointerCount()];
            for (int i = 0; i < coords.length; i++) {
                coords[i] = new MotionEvent.PointerCoords();
                old.getPointerCoords(i, coords[i]);
            }
            old.setAction(MotionEvent.ACTION_MOVE);
            old.addBatch(android.os.SystemClock.uptimeMillis(), coords, old.getMetaState());
            old.setAction(MotionEvent.ACTION_CANCEL);
            sendInputEvent(old, (previousFlags == null ? flags : previousFlags) |
                    WindowManagerPolicy.FLAG_PASS_TO_USER);
            old.recycle();
        }
    }
    @Override public void onInputEvent(InputEvent input, int flags) {
        if (!(input instanceof MotionEvent) ||
                !input.isFromSource(InputDevice.SOURCE_TOUCHSCREEN)) {
            sendInputEvent(input, flags);
            return;
        }
        MotionEvent event = (MotionEvent) input;
        if (event.getActionMasked() == MotionEvent.ACTION_DOWN) {
            // A replacement DOWN must not orphan a buffered earlier stream.
            if (panelBlocked() || (flags & WindowManagerPolicy.FLAG_PASS_TO_USER) == 0) discard();
            else flush();
            gesture.reset();
            device = event.getDeviceId(); source = event.getSource();
        } else if (event.getDeviceId() != device || event.getSource() != source) {
            if (panelBlocked() || (flags & WindowManagerPolicy.FLAG_PASS_TO_USER) == 0) cancelForwarded(event, flags);
            else forward(event, flags);
            return;
        }
        if (panelBlocked() || (flags & WindowManagerPolicy.FLAG_PASS_TO_USER) == 0) {
            discard(); cancelForwarded(event, flags);
            gesture.consumeUntilEnd();
            if (event.getActionMasked() == MotionEvent.ACTION_UP ||
                    event.getActionMasked() == MotionEvent.ACTION_CANCEL) gesture.reset();
            return;
        }
        int result = gesture.event(event.getActionMasked(), event.getX(), event.getY(),
                event.getEventTime(), event.getPointerCount(), menu.enabled());
        if (result == PullDownGesture.PASS) { forward(event, flags); return; }
        if (result == PullDownGesture.DROP) return;
        pending.add(MotionEvent.obtain(event)); policies.add(flags);
        if (result == PullDownGesture.OPEN) {
            discard();
            menu.open();
        } else if (result == PullDownGesture.FLUSH || pending.size() >= 128) {
            gesture.timeout(); flush();
        } else if (event.getActionMasked() == MotionEvent.ACTION_DOWN) {
            handler.postDelayed(timeout, PullDownGesture.TIMEOUT_MS);
        }
    }
}
