// Low-overhead benchmark input: no per-tap Java VM and no wait for app handling.
#define LOG_TAG "KindleNativeInput"
#include <binder/IBinder.h>
#include <binder/IServiceManager.h>
#include <binder/Parcel.h>
#include <binder/Binder.h>
#include <cutils/log.h>
#include <cutils/properties.h>
#include <input/Input.h>
#include <powermanager/IPowerManager.h>
#include <errno.h>
#include <signal.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>
#include <utils/Timers.h>

using namespace android;

static volatile sig_atomic_t awakeStop = 0;
static void stopAwake(int) { awakeStop = 1; }

static int keepAwake(const char* duration) {
    char* end;
    long seconds = strtol(duration, &end, 10);
    if (!*duration || *end || seconds < 1 || seconds > 600 || geteuid() ||
        access("/.android_container", F_OK)) return 1;
    sp<IBinder> service = defaultServiceManager()->checkService(String16("power"));
    if (!service.get()) return 1;
    sp<IPowerManager> power = interface_cast<IPowerManager>(service);
    sp<IBinder> token = new BBinder();
    // SCREEN_BRIGHT_WAKE_LOCK | ACQUIRE_CAUSES_WAKEUP, matching the Java probe.
    if (power->acquireWakeLock(0x1000000a, token, String16("KindleLaunchHold"), String16("android")) != OK) return 1;
    signal(SIGTERM, stopAwake);
    signal(SIGINT, stopAwake);
    property_set("sys.kindle.native_awake", "held");
    ALOGI("native wake held seconds=%ld", seconds);
    for (long i = 0; i < seconds && !awakeStop; ++i) sleep(1);
    status_t result = power->releaseWakeLock(token, 0);
    property_set("sys.kindle.native_awake", "released");
    return result == OK ? 0 : 1;
}

static void makeEvent(MotionEvent* event, int action, int x, int y, nsecs_t when,
                      nsecs_t downTime = -1) {
    PointerProperties pointer;
    pointer.clear();
    pointer.id = 0;
    pointer.toolType = AMOTION_EVENT_TOOL_TYPE_FINGER;
    PointerCoords coords;
    coords.clear();
    coords.setAxisValue(AMOTION_EVENT_AXIS_X, x);
    coords.setAxisValue(AMOTION_EVENT_AXIS_Y, y);
    coords.setAxisValue(AMOTION_EVENT_AXIS_PRESSURE, action == AMOTION_EVENT_ACTION_UP ? 0 : 1);
    coords.setAxisValue(AMOTION_EVENT_AXIS_SIZE, 1);
    event->initialize(0, AINPUT_SOURCE_TOUCHSCREEN, action, 0, 0, 0, 0, 0,
                      0, 0, 1, 1, downTime < 0 ? when : downTime, when, 1, &pointer, &coords);
}

static bool inject(const sp<IBinder>& input, MotionEvent* event) {
    Parcel data, reply;
    data.writeInterfaceToken(String16("android.hardware.input.IInputManager"));
    data.writeInt32(1); // Present Parcelable<InputEvent>.
    data.writeInt32(1); // InputEvent.PARCEL_TOKEN_MOTION_EVENT.
    if (event->writeToParcel(&data) != OK) return false;
    data.writeInt32(0); // INJECT_INPUT_EVENT_MODE_ASYNC.
    // AOSP N generated IInputManager.Stub: FIRST_CALL_TRANSACTION + 4.
    if (input->transact(IBinder::FIRST_CALL_TRANSACTION + 4, data, &reply) != OK ||
        reply.dataSize() < 8 || reply.readExceptionCode() != 0) return false;
    return reply.readInt32() != 0;
}

static int selfTest() {
    MotionEvent original, decoded;
    makeEvent(&original, AMOTION_EVENT_ACTION_DOWN, 1100, 850, 123456789);
    Parcel wire;
    if (original.writeToParcel(&wire) != OK) return 1;
    wire.setDataPosition(0);
    if (decoded.readFromParcel(&wire) != OK || decoded.getAction() != AMOTION_EVENT_ACTION_DOWN ||
        decoded.getPointerCount() != 1 || decoded.getX(0) != 1100 || decoded.getY(0) != 850 ||
        decoded.getSource() != AINPUT_SOURCE_TOUCHSCREEN || decoded.getDownTime() != 123456789) return 1;
    MotionEvent move, restored;
    makeEvent(&move, AMOTION_EVENT_ACTION_MOVE, 1000, 600, 123556789, 123456789);
    Parcel moved;
    if (move.writeToParcel(&moved) != OK) return 1;
    moved.setDataPosition(0);
    if (restored.readFromParcel(&moved) != OK || restored.getDownTime() != 123456789 ||
        restored.getEventTime() != 123556789 || restored.getAction() != AMOTION_EVENT_ACTION_MOVE) return 1;
    puts("NATIVE_TAP_PARCEL_ROUNDTRIP_PASS");
    return 0;
}

static bool number(const char* value, long maximum, int* output) {
    char* end;
    errno = 0;
    long parsed = strtol(value, &end, 10);
    if (!*value || *end || errno || parsed < 0 || parsed > maximum) return false;
    *output = int(parsed);
    return true;
}

static int swipe(char** args) {
    int x1, y1, x2, y2, duration;
    if (!number(args[0], 1271, &x1) || !number(args[1], 1695, &y1) ||
        !number(args[2], 1271, &x2) || !number(args[3], 1695, &y2) ||
        !number(args[4], 1200, &duration) || duration < 80) return 1;
    sp<IBinder> input = defaultServiceManager()->checkService(String16("input"));
    if (!input.get()) return 1;
    nsecs_t start = systemTime(SYSTEM_TIME_MONOTONIC);
    MotionEvent event;
    makeEvent(&event, AMOTION_EVENT_ACTION_DOWN, x1, y1, start);
    bool accepted = inject(input, &event);
    const int steps = duration / 16;
    for (int step = 1; accepted && step <= steps; ++step) {
        nsecs_t target = start + nsecs_t(duration) * 1000000 * step / steps;
        nsecs_t now = systemTime(SYSTEM_TIME_MONOTONIC);
        if (target > now) usleep(useconds_t((target - now + 999) / 1000));
        int action = step == steps ? AMOTION_EVENT_ACTION_UP : AMOTION_EVENT_ACTION_MOVE;
        makeEvent(&event, action, x1 + (x2 - x1) * step / steps,
                y1 + (y2 - y1) * step / steps, systemTime(SYSTEM_TIME_MONOTONIC), start);
        accepted = inject(input, &event);
    }
    if (!accepted) {
        makeEvent(&event, AMOTION_EVENT_ACTION_CANCEL, x2, y2,
                systemTime(SYSTEM_TIME_MONOTONIC), start);
        inject(input, &event);
    }
    printf("NATIVE_SWIPE accepted=%d elapsed_ms=%.3f\n", accepted,
            (systemTime(SYSTEM_TIME_MONOTONIC) - start) / 1e6);
    return accepted ? 0 : 1;
}

int main(int argc, char** argv) {
    if (argc == 2 && !strcmp(argv[1], "--self-test")) return selfTest();
    if (argc == 3 && !strcmp(argv[1], "--keep-awake")) return keepAwake(argv[2]);
    bool headlessTap = argc == 4 && !strcmp(argv[1], "--headless-tap");
    bool headlessSwipe = argc == 7 && !strcmp(argv[1], "--headless-swipe");
    if (!headlessSwipe && (argc != 4 || (!headlessTap && strcmp(argv[1], "--tap")))) {
        fputs("usage: kindle_tap_test --self-test | --tap X Y | --headless-tap X Y | --headless-swipe X1 Y1 X2 Y2 MS\n", stderr);
        return 1;
    }
    if (geteuid() || access("/.android_container", F_OK)) return 1;
    if (headlessTap || headlessSwipe) {
        char frames[PROPERTY_VALUE_MAX];
        property_get("sys.kindle.frames", frames, "");
        // A distinct virtual-only diagnostic: no panel output or host input
        // device may have been enabled in this framework session.
        if (!property_get_bool("sys.kindle.headless", false) ||
            property_get_bool("sys.kindle.display", false) || strcmp(frames, "0")) return 1;
        errno = 0;
        if (!access("/dev/input/event1", F_OK) || errno != ENOENT) return 1;
    } else if (property_get_bool("sys.kindle.headless", true) ||
               !property_get_bool("sys.kindle.display", false)) {
        return 1;
    }
    if (headlessSwipe) return swipe(argv + 2);
    char *endX, *endY;
    long x = strtol(argv[2], &endX, 10), y = strtol(argv[3], &endY, 10);
    if (!*argv[2] || !*argv[3] || *endX || *endY || x < 0 || x >= 1272 || y < 0 || y >= 1696) return 1;
    sp<IBinder> input = defaultServiceManager()->checkService(String16("input"));
    if (!input.get()) return 1;
    nsecs_t start = systemTime(SYSTEM_TIME_MONOTONIC);
    MotionEvent down, up;
    makeEvent(&down, AMOTION_EVENT_ACTION_DOWN, int(x), int(y), start);
    makeEvent(&up, AMOTION_EVENT_ACTION_UP, int(x), int(y), start);
    ALOGI("native down x=%ld y=%ld mode=%s", x, y, headlessTap ? "headless" : "foreground");
    bool downAccepted = inject(input, &down);
    // Always submit UP, even if DOWN failed, to avoid leaving an injected gesture.
    bool upAccepted = inject(input, &up);
    double submitMs = (systemTime(SYSTEM_TIME_MONOTONIC) - start) / 1e6;
    ALOGI("native up accepted=%d submit_ms=%.3f", downAccepted && upAccepted, submitMs);
    printf("NATIVE_TAP accepted=%d submit_ms=%.3f\n", downAccepted && upAccepted, submitMs);
    // Acceptance means enqueued, not processed; snapshots must validate the page.
    return downAccepted && upAccepted ? 0 : 1;
}
