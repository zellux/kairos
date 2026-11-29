package org.wereader.kindle;

import android.app.ActivityThread;
import android.app.ActivityManager;
import android.app.ActivityManagerNative;
import android.content.ComponentName;
import android.content.Context;
import android.content.Intent;
import android.graphics.Canvas;
import android.graphics.Color;
import android.graphics.Paint;
import android.graphics.PixelFormat;
import android.graphics.RectF;
import android.graphics.Typeface;
import android.graphics.drawable.Drawable;
import android.os.Binder;
import android.os.Handler;
import android.os.IBinder;
import android.os.IPowerManager;
import android.os.Looper;
import android.os.Parcel;
import android.os.PowerManager;
import android.os.ServiceManager;
import android.os.SystemClock;
import android.os.SystemProperties;
import android.util.Log;
import android.view.IWindowManager;
import android.view.MotionEvent;
import android.view.View;
import android.view.WindowManager;
import java.io.File;

/** Independent startup cancellation and pull-down exit, without a reader inset. */
public final class ReaderControls {
    private static final String TAG = "KindleReaderControls";
    private static final String[] STARTUP_STEPS = {"Start", "Prepare", "Open"};

    private static boolean registerFilter(IBinder filter) throws Exception {
        Parcel data = Parcel.obtain(), reply = Parcel.obtain();
        try {
            data.writeInterfaceToken("android.hardware.input.IInputManager");
            data.writeStrongBinder(filter);
            IBinder input = ServiceManager.getService("input");
            if (input == null || !input.transact(20001, data, reply, 0)) return false;
            reply.readException();
            return reply.readInt() == 1;
        } finally { data.recycle(); reply.recycle(); }
    }

    private static final class SessionUI implements ReaderInputFilter.Menu {
        final WindowManager manager;
        final WindowManager.LayoutParams params;
        final Controls controls;
        final boolean launcherMode = "kairos".equals(SystemProperties.get("sys.kindle.profile"));
        final Handler handler = new Handler();
        Drawable logo;
        final StartupProgress startup = new StartupProgress();
        boolean preparing = true, menu, asleep, panelAsleep, attached;
        boolean openingApps;
        String navigationError = "";
        String stage = launcherMode ? "Starting Kairos" : "Starting WeRead";

        SessionUI(Context context) {
            if (launcherMode) {
                try {
                    Context app = context.createPackageContext("org.kairos.launcher", 0);
                    int icon = app.getResources().getIdentifier("kairos_logo", "drawable", "org.kairos.launcher");
                    if (icon != 0) logo = app.getDrawable(icon);
                } catch (Exception failure) {
                    Log.w(TAG, "Kairos logo unavailable", failure);
                }
            }
            manager = (WindowManager) context.getSystemService(Context.WINDOW_SERVICE);
            params = new WindowManager.LayoutParams(
                    WindowManager.LayoutParams.MATCH_PARENT, WindowManager.LayoutParams.MATCH_PARENT,
                    WindowManager.LayoutParams.TYPE_BOOT_PROGRESS,
                    WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE |
                    WindowManager.LayoutParams.FLAG_FULLSCREEN |
                    WindowManager.LayoutParams.FLAG_LAYOUT_IN_SCREEN,
                    launcherMode ? PixelFormat.RGB_565 : PixelFormat.OPAQUE);
            params.gravity = android.view.Gravity.TOP | android.view.Gravity.LEFT;
            params.setTitle(launcherMode ? "Kairos session menu" : "WeRead session menu");
            controls = new Controls(context, this);
            refresh();
        }
        void refresh() {
            boolean visible = preparing || menu;
            if (visible && !attached) { manager.addView(controls, params); attached = true; }
            else if (!visible && attached) { manager.removeViewImmediate(controls); attached = false; }
            if (attached) controls.invalidate();
        }
        @Override public boolean enabled() { return !preparing && !menu && !asleep && !panelAsleep; }
        @Override public void open() {
            if (!enabled()) return;
            navigationError = "";
            menu = true;
            SystemProperties.set("sys.kindle.reader_menu", "1");
            refresh();
        }
        void closeMenu() {
            menu = false;
            SystemProperties.set("sys.kindle.reader_menu", "0");
            refresh();
        }
        void returnToApps() {
            if (!launcherMode || preparing || !menu || asleep || panelAsleep || openingApps) return;
            openingApps = true;
            navigationError = "";
            refresh();
            new Thread(new Runnable() {
                @Override public void run() {
                    boolean opened = false;
                    long started = SystemClock.elapsedRealtime();
                    try {
                        if (SystemProperties.getBoolean("sys.kindle.panel_sleep", false) ||
                                SystemProperties.getBoolean("sys.kindle.host_sleep", false)) {
                            throw new IllegalStateException("Panel asleep");
                        }
                        Intent intent = new Intent(Intent.ACTION_MAIN)
                                .addCategory(Intent.CATEGORY_LAUNCHER)
                                .setComponent(new ComponentName("org.kairos.launcher",
                                        "org.kairos.launcher.LauncherActivity"))
                                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK |
                                        Intent.FLAG_ACTIVITY_RESET_TASK_IF_NEEDED);
                        int result = ActivityManagerNative.getDefault().startActivityAsUser(
                                null, null, intent, null, null, null, 0, 0, null, null, 0);
                        opened = result == ActivityManager.START_SUCCESS ||
                                result == ActivityManager.START_TASK_TO_FRONT ||
                                result == ActivityManager.START_DELIVERED_TO_TOP;
                        Log.i(TAG, "KAIROS_RETURN_REQUEST result=" + result + " request_ms=" +
                                (SystemClock.elapsedRealtime() - started));
                    } catch (Exception failure) {
                        Log.e(TAG, "Cannot return to Kairos", failure);
                    }
                    final boolean success = opened;
                    handler.post(new Runnable() {
                        @Override public void run() {
                            openingApps = false;
                            if (success) closeMenu();
                            else {
                                navigationError = "Unable to open applications. Try again.";
                                refresh();
                            }
                        }
                    });
                }
            }, "kairos-return").start();
        }
        void remove() { if (attached) manager.removeViewImmediate(controls); attached = false; }
    }

    private static final class Controls extends View {
        final Paint paint = new Paint(Paint.ANTI_ALIAS_FLAG);
        final Typeface wordmark = Typeface.create("serif", Typeface.NORMAL);
        final SessionUI session;
        int pressed;
        boolean announced;

        Controls(Context context, SessionUI session) {
            super(context);
            this.session = session;
            setLayerType(View.LAYER_TYPE_NONE, null);
            setClickable(true);
            setContentDescription(session.launcherMode ? "Kairos session menu" : "WeRead session menu");
        }
        RectF primary() {
            float y = getHeight() * (session.preparing ? .66f : .42f);
            return new RectF(getWidth() / 2f - 270, y, getWidth() / 2f + 270, y + 110);
        }
        RectF secondary() {
            float y = getHeight() * .57f;
            return new RectF(getWidth() / 2f - 270, y, getWidth() / 2f + 270, y + 110);
        }
        RectF applications() {
            float y = getHeight() * .72f;
            return new RectF(getWidth() / 2f - 270, y, getWidth() / 2f + 270, y + 110);
        }
        void text(Canvas canvas, String value, float y, float size) {
            paint.setTypeface(Typeface.DEFAULT);
            paint.setStyle(Paint.Style.FILL);
            paint.setColor(Color.BLACK);
            paint.setTextSize(size);
            canvas.drawText(value, (getWidth() - paint.measureText(value)) / 2, y, paint);
        }
        void button(Canvas canvas, RectF bounds, String label) {
            paint.setColor(Color.BLACK);
            paint.setStyle(Paint.Style.STROKE);
            paint.setStrokeWidth(2);
            canvas.drawRoundRect(bounds, 12, 12, paint);
            text(canvas, label, bounds.centerY() + 11, 32);
        }
        void startup(Canvas canvas) {
            float width = getWidth(), height = getHeight();
            float center = width / 2, left = width * .22f, right = width * .78f;
            if (session.logo != null) {
                int y = (int) (height * .25f);
                session.logo.setBounds((int) center - 100, y - 100, (int) center + 100, y + 100);
                session.logo.draw(canvas);
            }
            paint.setStyle(Paint.Style.FILL);
            paint.setColor(Color.BLACK);
            paint.setTypeface(wordmark);
            paint.setTextSize(76);
            canvas.drawText("Kairos", center - paint.measureText("Kairos") / 2, height * .38f, paint);
            text(canvas, session.startup.label(), height * .49f, 32);

            float top = height * .53f, thickness = 16;
            RectF rail = new RectF(left, top, right, top + thickness);
            paint.setStyle(Paint.Style.STROKE);
            paint.setStrokeWidth(2);
            canvas.drawRoundRect(rail, thickness / 2, thickness / 2, paint);
            paint.setStyle(Paint.Style.FILL);
            RectF fill = new RectF(left + 4, top + 4,
                    left + 4 + (right - left - 8) * session.startup.fraction(), top + thickness - 4);
            canvas.drawRoundRect(fill, 4, 4, paint);

            float y = height * .58f;
            for (int index = 0; index < STARTUP_STEPS.length; index++) {
                float x = left + (right - left) * index / 2;
                boolean complete = index < session.startup.step();
                paint.setStyle(complete ? Paint.Style.FILL : Paint.Style.STROKE);
                paint.setStrokeWidth(index == session.startup.step() ? 3 : 1.5f);
                canvas.drawCircle(x, y, 5, paint);
                paint.setStyle(Paint.Style.FILL);
                paint.setTypeface(index == session.startup.step() ? Typeface.DEFAULT_BOLD : Typeface.DEFAULT);
                paint.setTextSize(22);
                canvas.drawText(STARTUP_STEPS[index],
                        x - paint.measureText(STARTUP_STEPS[index]) / 2, y + 36, paint);
            }
            RectF cancel = primary();
            paint.setStyle(Paint.Style.STROKE);
            paint.setStrokeWidth(2);
            canvas.drawRoundRect(cancel, 55, 55, paint);
            text(canvas, "Cancel", cancel.centerY() + 10, 30);
        }
        @Override protected void onDraw(Canvas canvas) {
            announced = true;
            canvas.drawColor(Color.WHITE);
            if (session.launcherMode && session.preparing) {
                startup(canvas);
                return;
            }
            if (session.logo != null) {
                int x = getWidth() / 2, y = (int) (getHeight() * .12f);
                session.logo.setBounds(x - 56, y - 56, x + 56, y + 56);
                session.logo.draw(canvas);
            }
            text(canvas, session.launcherMode ? "Kairos" : "WeRead", getHeight() * .22f, 44);
            if (session.preparing) {
                text(canvas, session.stage, getHeight() * .42f, 40);
                button(canvas, primary(), "Cancel");
            } else {
                if (session.openingApps) text(canvas, "Opening applications...", getHeight() * .32f, 28);
                else if (!session.navigationError.isEmpty()) {
                    text(canvas, session.navigationError, getHeight() * .32f, 28);
                }
                button(canvas, primary(), session.launcherMode ? "Exit Kairos" : "Return to Kindle");
                button(canvas, secondary(), session.launcherMode ? "Continue" : "Continue reading");
                if (session.launcherMode) button(canvas, applications(), "Return to apps");
            }
        }
        int buttonAt(MotionEvent event) {
            if (primary().contains(event.getX(), event.getY())) return 1;
            if (session.openingApps) return 0;
            if (!session.preparing && secondary().contains(event.getX(), event.getY())) return 2;
            if (!session.preparing && session.launcherMode &&
                    applications().contains(event.getX(), event.getY())) return 3;
            return 0;
        }
        @Override public boolean onTouchEvent(MotionEvent event) {
            if (event.getActionMasked() == MotionEvent.ACTION_DOWN) pressed = buttonAt(event);
            else if (event.getActionMasked() == MotionEvent.ACTION_UP) {
                int action = pressed;
                pressed = 0;
                if (action != 0 && action == buttonAt(event)) {
                    if (action == 1) performClick();
                    else if (action == 3) session.returnToApps();
                    else session.closeMenu();
                }
            } else if (event.getActionMasked() == MotionEvent.ACTION_CANCEL) pressed = 0;
            return true;
        }
        @Override public boolean performClick() {
            super.performClick();
            SystemProperties.set("sys.kindle.exit_request", "1");
            return true;
        }
    }

    public static void main(String[] args) throws Exception {
        if (android.os.Process.myUid() != 0 || !new File("/.android_container").isFile()) {
            throw new SecurityException("Reader controls require the private root service");
        }
        if (args.length == 1 && "--self-test".equals(args[0])) {
            Looper.prepare();
            ReaderInputFilterSelfTest.run();
            return;
        }
        Looper.prepareMainLooper();
        Context context = ActivityThread.systemMain().getSystemContext();
        final IWindowManager windows = IWindowManager.Stub.asInterface(ServiceManager.getService("window"));
        final IPowerManager power = IPowerManager.Stub.asInterface(ServiceManager.getService("power"));
        final Binder wakeToken = new Binder();
        if ("integrated".equals(SystemProperties.get("sys.kindle.bootstrap_mode"))) {
            ReaderStartupChecks.prepare(windows);
            ReaderStartupChecks.startNetwork();
        }
        // Undo the retired toolbar inset; normal reading has no overlay window.
        windows.setOverscan(0, 0, 0, 0, 0);
        SystemProperties.set("sys.kindle.controls", "starting");
        SystemProperties.set("sys.kindle.reader_menu", "0");
        SystemProperties.set("sys.kindle.panel_sleep", "0");
        SystemProperties.set("sys.kindle.controls_panel", "active");
        final SessionUI session = new SessionUI(context);
        final ReaderInputFilter filter = new ReaderInputFilter(Looper.myLooper(), session);
        if (!registerFilter(filter.asBinder())) throw new IllegalStateException("Reader input filter unavailable");
        final Handler handler = new Handler();
        handler.post(new Runnable() {
            boolean held;
            long heartbeat;
            @Override public void run() {
                try {
                    boolean panelSleep = SystemProperties.getBoolean("sys.kindle.panel_sleep", false);
                    if (panelSleep != session.panelAsleep) {
                        if (panelSleep) { filter.blockTouches(); session.closeMenu(); }
                        session.panelAsleep = panelSleep;
                        SystemProperties.set("sys.kindle.controls_panel", panelSleep ? "blocked" : "active");
                    }
                    boolean sleep = "1".equals(SystemProperties.get("sys.kindle.host_sleep"));
                    if (sleep != session.asleep || (!sleep && !held)) {
                        if (sleep) {
                            session.closeMenu();
                            if (held) power.releaseWakeLock(wakeToken, 0);
                            held = false;
                            power.goToSleep(SystemClock.uptimeMillis(), PowerManager.GO_TO_SLEEP_REASON_POWER_BUTTON, 0);
                        } else {
                            power.acquireWakeLock(wakeToken, PowerManager.SCREEN_BRIGHT_WAKE_LOCK |
                                    PowerManager.ACQUIRE_CAUSES_WAKEUP, "kindle:reader-controls", "android", null, null);
                            held = true;
                            windows.dismissKeyguard();
                        }
                        session.asleep = sleep;
                        SystemProperties.set("sys.kindle.controls_power", sleep ? "asleep" : "awake");
                    }
                    boolean preparing = !"reading".equals(SystemProperties.get("sys.kindle.reader_state"));
                    String stage = SystemProperties.get("sys.kindle.reader_stage", session.stage);
                    if (preparing != session.preparing || !stage.equals(session.stage)) {
                        session.preparing = preparing;
                        session.stage = stage;
                        session.startup.update(stage, !preparing);
                        session.closeMenu();
                    }
                    // Root diagnostic control exercises the same transient view;
                    // hardware recognition is accepted separately on the device.
                    boolean menu = "1".equals(SystemProperties.get("sys.kindle.reader_menu"));
                    if (menu && !session.menu) session.open();
                    else if (!menu && session.menu) session.closeMenu();
                    if (session.controls.announced && filter.installed &&
                            !"ready".equals(SystemProperties.get("sys.kindle.controls"))) {
                        SystemProperties.set("sys.kindle.controls", "ready");
                    }
                    long now = SystemClock.elapsedRealtime() / 1000;
                    if (now != heartbeat) {
                        SystemProperties.set("sys.kindle.controls_tick", Long.toString(now));
                        heartbeat = now;
                    }
                    handler.postDelayed(this, 200);
                } catch (Exception failure) {
                    Log.e(TAG, "Reader controls failed", failure);
                    SystemProperties.set("sys.kindle.controls", "failed");
                    System.exit(1);
                }
            }
        });
        try { Looper.loop(); }
        finally { registerFilter(null); session.remove(); windows.setOverscan(0, 0, 0, 0, 0); }
    }
}
