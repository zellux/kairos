package com.android.server.wm;

import android.graphics.PixelFormat;
import android.view.WindowManager.LayoutParams;

/** Executes the production selector against constants from the target framework. */
public final class ReaderWindowFormatTest {
    private static int choose(boolean enabled, int owner, int verified, String name,
            int type, int flags, int format, boolean insets) {
        return KindleReaderWindowFormat.choose(enabled, false, owner, verified, name, type, flags, format, insets);
    }

    public static void main(String[] args) {
        String reader = "com.tencent.weread.eink";
        int app = LayoutParams.TYPE_APPLICATION;
        for (int format : new int[] {PixelFormat.OPAQUE, PixelFormat.RGBX_8888}) {
            assert choose(true, 10042, 10042, reader, app, 0, format, false) == PixelFormat.RGB_565;
            assert choose(true, 10042, 10042, reader, LayoutParams.TYPE_BASE_APPLICATION, 0,
                    format, false) == PixelFormat.RGB_565;
            assert choose(false, 10042, 10042, reader, app, 0, format, false) == format;
            assert choose(true, 10043, 10042, reader, app, 0, format, false) == format;
            assert choose(true, 10042, -1, reader, app, 0, format, false) == format;
            assert choose(true, 10042, 10042, "org.kairos.launcher", app, 0, format, false) == format;
            assert choose(true, 10042, 10042, null, app, 0, format, false) == format;
            assert choose(true, 10042, 10042, reader, app,
                    LayoutParams.FLAG_HARDWARE_ACCELERATED, format, false) == format;
            assert choose(true, 10042, 10042, reader, app, 0, format, true) == format;
            for (int type : new int[] {LayoutParams.TYPE_APPLICATION_STARTING,
                    LayoutParams.TYPE_APPLICATION_PANEL, LayoutParams.TYPE_STATUS_BAR,
                    LayoutParams.TYPE_BOOT_PROGRESS}) {
                assert choose(true, 10042, 10042, reader, type, 0, format, false) == format;
            }
        }
        for (int format : new int[] {PixelFormat.RGBA_8888, PixelFormat.TRANSLUCENT,
                PixelFormat.TRANSPARENT, PixelFormat.RGB_565, PixelFormat.UNKNOWN}) {
            assert choose(true, 10042, 10042, reader, app, 0, format, false) == format;
        }
        int flags = LayoutParams.FLAG_HARDWARE_ACCELERATED | LayoutParams.FLAG_SECURE |
                LayoutParams.FLAG_FULLSCREEN;
        for (int format : new int[] {PixelFormat.OPAQUE, PixelFormat.RGBX_8888}) {
            int selected = KindleReaderWindowFormat.choose(true, true, 10042, 10042,
                    reader, app, flags, format, false);
            assert selected == PixelFormat.RGB_565;
            assert KindleReaderWindowFormat.effectiveFlags(flags, format, selected, true) ==
                    (flags & ~LayoutParams.FLAG_HARDWARE_ACCELERATED);
            assert KindleReaderWindowFormat.effectiveFlags(flags, format, selected, false) == flags;
            assert KindleReaderWindowFormat.effectiveFlags(flags, format, format, true) == flags;
        }
        assert KindleReaderWindowFormat.choose(true, true, 10042, 10042, reader,
                app, flags, PixelFormat.RGBA_8888, false) == PixelFormat.RGBA_8888;
        assert KindleReaderWindowFormat.effectiveFlags(flags, PixelFormat.RGBA_8888,
                PixelFormat.RGBA_8888, true) == flags;
        System.out.println("PASS: verified UID/package scope, opaque software allocations, alpha/system/inset/HW exclusions");
    }
}
