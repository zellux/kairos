// Kindle Android 7.1 software gralloc / framebuffer HAL.
// All exported buffers are memfd-backed via libcutils, never framebuffer slices.
#include <hardware/gralloc.h>
#include <hardware/fb.h>
#include <cutils/ashmem.h>
#include <cutils/log.h>
#include <cutils/properties.h>
#include <errno.h>
#include <fcntl.h>
#include <linux/fb.h>
#include <pthread.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/mman.h>
#include <sys/stat.h>
#include <time.h>
#include <unistd.h>
#include "hwtcon.h"

namespace {
constexpr int kMagic = 0x4b474c31;
constexpr size_t kMaxBuffer = 128 * 1024 * 1024;
struct Handle : native_handle_t {
    int fd;
    int magic, width, height, stride, format, size, owner;
    uint64_t address;
};
constexpr int kInts = (sizeof(Handle) - sizeof(native_handle_t)) / sizeof(int) - 1;
int bytesPerPixel(int format) {
    switch (format) {
    case HAL_PIXEL_FORMAT_RGBA_8888:
    case HAL_PIXEL_FORMAT_RGBX_8888:
    case HAL_PIXEL_FORMAT_BGRA_8888: return 4;
    case HAL_PIXEL_FORMAT_RGB_888: return 3;
    case HAL_PIXEL_FORMAT_RGB_565: return 2;
    default: return 0;
    }
}
Handle* checked(buffer_handle_t buffer) {
    if (!buffer || buffer->version != sizeof(native_handle_t) ||
        buffer->numFds != 1 || buffer->numInts != kInts) return nullptr;
    auto* h = const_cast<Handle*>(static_cast<const Handle*>(buffer));
    int bpp = bytesPerPixel(h->format);
    if (h->magic != kMagic || h->fd < 0 || !bpp || h->width <= 0 || h->height <= 0 ||
        h->stride < h->width || h->size <= 0 || size_t(h->size) > kMaxBuffer ||
        uint64_t(h->stride) * h->height * bpp > uint64_t(h->size)) return nullptr;
    return h;
}
int mapHandle(Handle* h) {
    if (h->owner == getpid() && h->address) return 0;
    struct stat st;
    if (fstat(h->fd, &st) || st.st_size < h->size) return -EINVAL;
    void* p = mmap(nullptr, h->size, PROT_READ | PROT_WRITE, MAP_SHARED, h->fd, 0);
    if (p == MAP_FAILED) return -errno;
    h->address = reinterpret_cast<uintptr_t>(p);
    h->owner = getpid();
    return 0;
}
int registerBuffer(const gralloc_module_t*, buffer_handle_t buffer) {
    Handle* h = checked(buffer);
    if (!h) return -EINVAL;
    // The imported pointer is never trusted, even when the sender PID matches
    // ours (a Binder round-trip can return a distinct copy of a local handle).
    h->address = 0;
    h->owner = 0;
    return mapHandle(h);
}
int writeAll(int fd, const void* data, size_t length) {
    const auto* p = static_cast<const uint8_t*>(data);
    while (length) {
        ssize_t n = write(fd, p, length);
        if (n < 0 && errno == EINTR) continue;
        if (n <= 0) return n < 0 ? -errno : -EIO;
        p += n;
        length -= size_t(n);
    }
    return 0;
}
int captureComposite(Handle* h) {
    // This maps only the memfd composite buffer, never the framebuffer.
    int rc = mapHandle(h);
    if (rc) return rc;
    const char* temporary = "/data/misc/kindle-capture/frame.ppm.tmp";
    const char* output = "/data/misc/kindle-capture/frame.ppm";
    int fd = open(temporary, O_WRONLY | O_CREAT | O_TRUNC | O_CLOEXEC | O_NOFOLLOW, 0600);
    if (fd < 0) return -errno;
    char header[64];
    int headerSize = snprintf(header, sizeof(header), "P6\n%d %d\n255\n", h->width, h->height);
    rc = writeAll(fd, header, size_t(headerSize));
    auto* row = static_cast<uint8_t*>(malloc(size_t(h->width) * 3));
    if (!row) rc = -ENOMEM;
    const auto* source = reinterpret_cast<const uint8_t*>(uintptr_t(h->address));
    for (int y = 0; !rc && y < h->height; ++y) {
        const uint8_t* input = source + size_t(y) * h->stride * 4;
        for (int x = 0; x < h->width; ++x) {
            memcpy(row + x * 3, input + x * 4, 3); // RGBX -> RGB, no display transform.
        }
        rc = writeAll(fd, row, size_t(h->width) * 3);
    }
    free(row);
    if (close(fd) && !rc) rc = -errno;
    if (!rc && rename(temporary, output)) rc = -errno;
    if (rc) unlink(temporary);
    return rc;
}
int unregisterBuffer(const gralloc_module_t*, buffer_handle_t buffer) {
    Handle* h = checked(buffer);
    if (!h) return -EINVAL;
    if (h->owner == getpid() && h->address) {
        if (munmap(reinterpret_cast<void*>(uintptr_t(h->address)), h->size)) return -errno;
    }
    h->address = 0;
    h->owner = 0;
    return 0;
}
int lockBuffer(const gralloc_module_t*, buffer_handle_t buffer, int,
               int left, int top, int width, int height, void** address) {
    Handle* h = checked(buffer);
    if (!h || !address || left < 0 || top < 0 || width < 0 || height < 0 ||
        int64_t(left) + width > h->width || int64_t(top) + height > h->height) return -EINVAL;
    int rc = mapHandle(h);
    if (rc) return rc;
    *address = reinterpret_cast<void*>(uintptr_t(h->address));
    return 0;
}
int unlockBuffer(const gralloc_module_t*, buffer_handle_t buffer) {
    return checked(buffer) ? 0 : -EINVAL;
}
int allocate(alloc_device_t*, int width, int height, int format, int,
             buffer_handle_t* output, int* stride) {
    int bpp = bytesPerPixel(format);
    if (!output || !stride || !bpp || width <= 0 || height <= 0 || width > 32768 || height > 32768)
        return -EINVAL;
    *output = nullptr;
    // 8-pixel row alignment; clients must use the returned stride.
    int pitch = (width + 7) & ~7;
    uint64_t size = uint64_t(pitch) * height * bpp;
    if (size > kMaxBuffer) return -ENOMEM;
    auto* h = new Handle{};
    h->version = sizeof(native_handle_t);
    h->numFds = 1;
    h->numInts = kInts;
    h->fd = ashmem_create_region("kindle-gralloc", size);
    if (h->fd < 0) { int rc = -errno; delete h; return rc; }
    h->magic = kMagic;
    h->width = width;
    h->height = height;
    h->stride = pitch;
    h->format = format;
    h->size = size;
    int rc = mapHandle(h);
    if (rc) { close(h->fd); delete h; return rc; }
    *output = h;
    *stride = pitch;
    return 0;
}
int release(alloc_device_t*, buffer_handle_t buffer) {
    Handle* h = checked(buffer);
    if (!h) return -EINVAL;
    int rc = unregisterBuffer(nullptr, buffer);
    if (rc) return rc;
    close(h->fd);
    delete h;
    return 0;
}
int closeAllocator(hw_device_t* dev) { free(dev); return 0; }

struct Rect32 {
    int left, top, right, bottom;
    bool empty() const { return right <= left || bottom <= top; }
    void unite(const Rect32& r) {
        if (r.empty()) return;
        if (empty()) { *this = r; return; }
        if (r.left < left) left = r.left;
        if (r.top < top) top = r.top;
        if (r.right > right) right = r.right;
        if (r.bottom > bottom) bottom = r.bottom;
    }
};
constexpr Rect32 kEmpty = {0, 0, 0, 0};

// hwtcon waveforms (FBInk eink/mtk-kindle.h):
// Colorsoft (32-bpp): DU=1, GCC16=14 (with COLOR_NON_REGAL=0x20000), GLRC16=15.
// Paperwhite 5 / Malbec (8-bpp Y8): DU=1, GC16=2 (flags=0), GLR16=4 (REAGL).
constexpr uint32_t kWaveformDU = 1, kWaveformGC16 = 2, kWaveformGLR16 = 4,
                   kWaveformGCC16 = 14, kWaveformGLRC16 = 15;
constexpr uint32_t kModePartial = 0, kModeFull = 1;
// Frames closer together than this are treated as one burst (scrolling,
// animation) and drawn with fast DU, then cleaned up with GLRC16 once idle.
constexpr int64_t kBurstGapNs = 350 * 1000000LL;
constexpr int64_t kCleanupIdleNs = 600 * 1000000LL;
// A flashing GCC16 full-screen pass after this many non-flashing updates
// clears accumulated ghosting; it also waits for idle.
constexpr unsigned kFlashEvery = 12;

int64_t nowNs() {
    timespec t;
    clock_gettime(CLOCK_MONOTONIC, &t);
    return int64_t(t.tv_sec) * 1000000000LL + t.tv_nsec;
}
double toMs(int64_t ns) { return ns / 1e6; }

struct Framebuffer {
    framebuffer_device_t device;
    int fd;
    fb_var_screeninfo info;
    fb_fix_screeninfo fixed;
    uint8_t* pixels;
    size_t length;
    bool grayscale;
    uint32_t marker;
    unsigned frames;
    unsigned headlessFrames;
    bool failed;
    pthread_mutex_t mutex;
    // Damage policy state, guarded by mutex.
    bool inflight;
    uint32_t inflightMarker;
    int64_t lastPostEnd;
    Rect32 burst;
    unsigned sinceFlash;
    bool stop;
    bool cleanerStarted;
    pthread_cond_t wake;
    pthread_t cleaner;
};
int swapInterval(framebuffer_device_t*, int interval) { return interval == 1 ? 0 : -EINVAL; }

bool displayAllowed() {
    return !property_get_bool("sys.kindle.headless", false) &&
           property_get_bool("sys.kindle.display", false);
}

// Waits for the most recent update before the framebuffer is written again.
// A marker the driver has already retired may be reported as an error; that
// is not a failed frame, so only log it.
int64_t waitInflight(Framebuffer* fb) {
    if (!fb->inflight) return 0;
    int64_t start = nowNs();
    KindleMarker wait{fb->inflightMarker, 0};
    if (ioctl(fb->fd, KINDLE_WAIT_UPDATE, &wait) < 0)
        ALOGW("wait for marker %u: %s", fb->inflightMarker, strerror(errno));
    fb->inflight = false;
    return nowNs() - start;
}

uint32_t fullWaveform(const Framebuffer* fb) {
    return fb->grayscale ? kWaveformGC16 : kWaveformGCC16;
}
uint32_t reaglWaveform(const Framebuffer* fb) {
    return fb->grayscale ? kWaveformGLR16 : kWaveformGLRC16;
}

int sendUpdate(Framebuffer* fb, const Rect32& r, uint32_t waveform, uint32_t mode) {
    property_set("sys.kindle.display_idle", "0");
    KindleUpdate update{};
    update.region = {uint32_t(r.top), uint32_t(r.left), uint32_t(r.right - r.left), uint32_t(r.bottom - r.top)};
    update.waveform = waveform;
    update.mode = mode;
    update.marker = ++fb->marker;
    update.temperature = 0x1000; // Ambient sensor.
    // Colorsoft GCC16 keeps the tested COLOR_NON_REGAL flag; CFA stays enabled.
    // Monochrome panels do not set color flags.
    update.flags = (!fb->grayscale && waveform == kWaveformGCC16) ? 0x20000 : 0;
    update.histogram_bw = kWaveformDU;
    update.histogram_gray = kWaveformGC16;
    if (ioctl(fb->fd, KINDLE_SEND_UPDATE, &update) < 0) return -errno;
    fb->inflight = true;
    fb->inflightMarker = update.marker;
    char count[32];
    snprintf(count, sizeof(count), "%u", ++fb->frames);
    property_set("sys.kindle.frames", count);
    return 0;
}

// Copies the composite into the framebuffer and returns the bounds of the
// changed pixels (left edge and width aligned to 8 pixels).
Rect32 copyChanged(Framebuffer* fb, const Handle* h) {
    const auto* source = reinterpret_cast<const uint8_t*>(uintptr_t(h->address));
    int minX = h->width, maxX = -1, minY = -1, maxY = -1;
    if (fb->grayscale) {
        for (int y = 0; y < h->height; ++y) {
            const auto* in = reinterpret_cast<const uint32_t*>(source + size_t(y) * h->stride * 4);
            uint8_t* out = fb->pixels + size_t(y) * fb->fixed.line_length;
            int first = -1, last = -1;
            for (int x = 0; x < h->width; ++x) {
                // libagl supplies RGBX (R in low byte). Convert to BT.601 Y8.
                uint32_t s = in[x];
                uint8_t v = uint8_t((77u * (s & 0xffu) + 150u * ((s >> 8) & 0xffu) +
                                     29u * ((s >> 16) & 0xffu) + 128u) >> 8);
                if (out[x] != v) {
                    out[x] = v;
                    if (first < 0) first = x;
                    last = x;
                }
            }
            if (first >= 0) {
                if (minY < 0) minY = y;
                maxY = y;
                if (first < minX) minX = first;
                if (last > maxX) maxX = last;
            }
        }
    } else {
        const bool swap = fb->info.red.offset != 0;
        for (int y = 0; y < h->height; ++y) {
            const auto* in = reinterpret_cast<const uint32_t*>(source + size_t(y) * h->stride * 4);
            auto* out = reinterpret_cast<uint32_t*>(fb->pixels + size_t(y) * fb->fixed.line_length);
            int first = -1, last = -1;
            for (int x = 0; x < h->width; ++x) {
                // libagl supplies RGBX (red in the low byte). The tested Colorsoft
                // also has red at bit 0; swap red/blue for the other layout.
                uint32_t s = in[x];
                uint32_t v = (swap ? ((s & 0xff) << 16) | (s & 0xff00) | ((s >> 16) & 0xff)
                                   : (s & 0xffffff)) | 0xff000000u;
                if (out[x] != v) {
                    out[x] = v;
                    if (first < 0) first = x;
                    last = x;
                }
            }
            if (first >= 0) {
                if (minY < 0) minY = y;
                maxY = y;
                if (first < minX) minX = first;
                if (last > maxX) maxX = last;
            }
        }
    }
    if (minY < 0) return kEmpty;
    int left = minX & ~7;
    int right = (maxX + 8) & ~7;
    if (right > h->width) right = h->width;
    return {left, minY, right, maxY + 1};
}

void* cleanerMain(void* arg) {
    auto* fb = static_cast<Framebuffer*>(arg);
    pthread_mutex_lock(&fb->mutex);
    while (!fb->stop) {
        bool pending = !fb->burst.empty() || fb->sinceFlash >= kFlashEvery;
        if (!pending) {
            pthread_cond_wait(&fb->wake, &fb->mutex);
            continue;
        }
        int64_t due = fb->lastPostEnd + kCleanupIdleNs;
        int64_t now = nowNs();
        if (now < due) {
            timespec until{time_t(due / 1000000000LL), long(due % 1000000000LL)};
            pthread_cond_timedwait(&fb->wake, &fb->mutex, &until);
            continue;
        }
        // Never draw once the session has handed the panel back.
        if (fb->failed || !displayAllowed()) {
            fb->burst = kEmpty;
            fb->sinceFlash = 0;
            continue;
        }
        int64_t waited = waitInflight(fb);
        Rect32 region;
        uint32_t waveform;
        const char* reason;
        if (fb->sinceFlash >= kFlashEvery) {
            region = {0, 0, int(fb->device.width), int(fb->device.height)};
            waveform = fullWaveform(fb);
            reason = "flash";
            fb->sinceFlash = 0;
            fb->burst = kEmpty;
        } else {
            region = fb->burst;
            waveform = reaglWaveform(fb);
            reason = "burst-cleanup";
            fb->burst = kEmpty;
            fb->sinceFlash++;
        }
        int64_t start = nowNs();
        int rc = sendUpdate(fb, region, waveform, kModeFull);
        if (rc) fb->failed = true;
        ALOGI("kindle cleanup %s rect=%d,%d %dx%d wf=%u wait_prev_ms=%.1f send_ms=%.1f rc=%d",
              reason, region.left, region.top, region.right - region.left, region.bottom - region.top,
              waveform, toMs(waited), toMs(nowNs() - start), rc);
    }
    pthread_mutex_unlock(&fb->mutex);
    return nullptr;
}

int post(framebuffer_device_t* device, buffer_handle_t buffer) {
    // Opening fb0 and running offscreen EGL never grants permission to draw.
    auto* fb = reinterpret_cast<Framebuffer*>(device);
    Handle* h = checked(buffer);
    if (!h || h->width != int(device->width) || h->height != int(device->height) ||
        h->format != device->format) return -EINVAL;
    pthread_mutex_lock(&fb->mutex);
    // Re-read ownership under the compositor lock. A queued post cannot
    // paint after the host has requested sleep or released the display.
    bool headless = property_get_bool("sys.kindle.headless", false);
    bool allowed = property_get_bool("sys.kindle.display", false);
    if (headless || !allowed) {
        waitInflight(fb);
        property_set("sys.kindle.display_idle", "1");
    }
    if (!headless && !allowed) {
        pthread_mutex_unlock(&fb->mutex);
        return -EPERM;
    }
    if (headless) {
        // Bootstrap framework/window management without touching the panel.
        char count[32];
        snprintf(count, sizeof(count), "%u", ++fb->headlessFrames);
        property_set("sys.kindle.headless_frames", count);
        char request[PROPERTY_VALUE_MAX];
        property_get("sys.kindle.capture", request, "");
        if (!strcmp(request, "request")) {
            int captureResult = captureComposite(h);
            property_set("sys.kindle.capture", captureResult ? "error" : "done");
            ALOGI("headless composite capture result=%d", captureResult);
        }
        pthread_mutex_unlock(&fb->mutex);
        return 0;
    }
    const int64_t start = nowNs();
    const int64_t gap = fb->lastPostEnd ? start - fb->lastPostEnd : -1;
    // "full" keeps the original behavior (whole-panel GCC16, wait for
    // completion) as the measured baseline; "damage" is the e-ink policy.
    char policy[PROPERTY_VALUE_MAX];
    property_get("sys.kindle.refresh", policy, "full");
    const bool forceFull = property_get_bool("sys.kindle.force_full", false);
    const bool damage = !forceFull && !strcmp(policy, "damage");
    int rc = fb->failed ? -EIO : mapHandle(h);
    if (!rc && !fb->pixels) {
        void* p = mmap(nullptr, fb->length, PROT_READ | PROT_WRITE, MAP_SHARED, fb->fd, 0);
        if (p == MAP_FAILED) rc = -errno;
        else fb->pixels = static_cast<uint8_t*>(p);
    }
    int64_t waitedPrev = 0, diffNs = 0, sendNs = 0, waitNs = 0;
    Rect32 dirty = kEmpty;
    uint32_t waveform = 0, mode = 0;
    if (!rc) {
        // The panel may still be reading the previous update's pixels.
        waitedPrev = waitInflight(fb);
        int64_t t = nowNs();
        dirty = copyChanged(fb, h);
        diffNs = nowNs() - t;
    }
    if (!rc && !dirty.empty()) {
        Rect32 region = dirty;
        if (!damage) {
            region = {0, 0, int(device->width), int(device->height)};
            waveform = fullWaveform(fb);
            mode = kModeFull;
        } else if (gap >= 0 && gap < kBurstGapNs) {
            waveform = kWaveformDU;
            mode = kModePartial;
            fb->burst.unite(dirty);
        } else {
            waveform = reaglWaveform(fb);
            mode = kModeFull; // REAGL-family waveforms pair with FULL (non-flashing).
            fb->sinceFlash++;
        }
        int64_t t = nowNs();
        rc = sendUpdate(fb, region, waveform, mode);
        sendNs = nowNs() - t;
        if (!rc && !damage) waitNs = waitInflight(fb);
        // A failed update must not be mistaken for an unchanged frame.
        if (rc) fb->failed = true;
    }
    fb->lastPostEnd = nowNs();
    if (damage && !fb->cleanerStarted && !rc) {
        fb->cleanerStarted = pthread_create(&fb->cleaner, nullptr, cleanerMain, fb) == 0;
    }
    pthread_cond_signal(&fb->wake);
    const int area = int(int64_t(dirty.right - dirty.left) * (dirty.bottom - dirty.top) * 1000 /
                         (int64_t(device->width) * device->height));
    ALOGI("kindle frame n=%u policy=%s gap_ms=%.1f wait_prev_ms=%.1f diff_ms=%.1f rect=%d,%d %dx%d "
          "area=%d.%d%% wf=%u mode=%u send_ms=%.1f wait_ms=%.1f total_ms=%.1f rc=%d",
          fb->frames, damage ? "damage" : "full", gap < 0 ? -1.0 : toMs(gap), toMs(waitedPrev),
          toMs(diffNs), dirty.left, dirty.top, dirty.right - dirty.left, dirty.bottom - dirty.top,
          area / 10, area % 10, waveform, mode, toMs(sendNs), toMs(waitNs),
          toMs(fb->lastPostEnd - start), rc);
    // Capture only Android's own composite, including while it owns the panel.
    // Benchmark capture markers exclude this diagnostic repaint/I/O from timing.
    char request[PROPERTY_VALUE_MAX];
    property_get("sys.kindle.capture", request, "");
    if (!rc && !strcmp(request, "request")) {
        int result = captureComposite(h);
        property_set("sys.kindle.capture", result ? "error" : "done");
    }
    if (!rc && forceFull) property_set("sys.kindle.force_full", "0");
    pthread_mutex_unlock(&fb->mutex);
    return rc;
}
int closeFramebuffer(hw_device_t* dev) {
    auto* fb = reinterpret_cast<Framebuffer*>(dev);
    pthread_mutex_lock(&fb->mutex);
    fb->stop = true;
    pthread_cond_signal(&fb->wake);
    bool joined = fb->cleanerStarted;
    pthread_mutex_unlock(&fb->mutex);
    if (joined) pthread_join(fb->cleaner, nullptr);
    if (fb->pixels) munmap(fb->pixels, fb->length);
    close(fb->fd);
    pthread_cond_destroy(&fb->wake);
    pthread_mutex_destroy(&fb->mutex);
    free(fb);
    return 0;
}
int openDevice(const hw_module_t* module, const char* name, hw_device_t** output) {
    if (!name || !output) return -EINVAL;
    *output = nullptr;
    if (!strcmp(name, GRALLOC_HARDWARE_GPU0)) {
        auto* dev = static_cast<alloc_device_t*>(calloc(1, sizeof(alloc_device_t)));
        if (!dev) return -ENOMEM;
        dev->common.tag = HARDWARE_DEVICE_TAG;
        dev->common.module = const_cast<hw_module_t*>(module);
        dev->common.close = closeAllocator;
        dev->alloc = allocate;
        dev->free = release;
        *output = &dev->common;
        return 0;
    }
    if (strcmp(name, GRALLOC_HARDWARE_FB0)) return -EINVAL;
    auto* fb = static_cast<Framebuffer*>(calloc(1, sizeof(Framebuffer)));
    if (!fb) return -ENOMEM;
    fb->fd = open("/dev/graphics/fb0", O_RDWR | O_CLOEXEC);
    if (fb->fd < 0) { int rc = -errno; free(fb); return rc; }
    int rc = 0;
    if (ioctl(fb->fd, FBIOGET_FSCREENINFO, &fb->fixed) ||
        ioctl(fb->fd, FBIOGET_VSCREENINFO, &fb->info)) rc = -errno;
    // Match only verified hwtcon_v2 panel ABIs (Colorsoft 32-bpp RGBX and
    // Paperwhite 5 / Malbec 8-bpp Y8). Do not guess on other devices or switch
    // modes to fit Android. x/y offsets must already be zero.
    bool colorsoft = fb->info.xres == 1272 && fb->info.yres == 1696 &&
        fb->info.bits_per_pixel == 32 &&
        (fb->info.red.offset == 0 || fb->info.red.offset == 16) &&
        fb->info.green.offset == 8 && fb->info.blue.offset == 16 - fb->info.red.offset &&
        fb->info.red.length == 8 && fb->info.green.length == 8 && fb->info.blue.length == 8 &&
        fb->fixed.line_length >= fb->info.xres * 4;
    bool malbec = fb->info.xres == 1236 && fb->info.yres == 1648 &&
        fb->info.bits_per_pixel == 8 &&
        fb->fixed.line_length >= fb->info.xres;
    if (!rc && (strncmp(fb->fixed.id, "hwtcon", 6) ||
        fb->info.xoffset || fb->info.yoffset || (!colorsoft && !malbec) ||
        uint64_t(fb->fixed.line_length) * fb->info.yres > fb->fixed.smem_len)) rc = -ENOTSUP;
    if (rc) {
        ALOGE("framebuffer rejected rc=%d id=%.16s %ux%u bpp=%u offset=%u,%u rgb=%u/%u,%u/%u,%u/%u stride=%u memory=%u",
              rc, fb->fixed.id, fb->info.xres, fb->info.yres, fb->info.bits_per_pixel,
              fb->info.xoffset, fb->info.yoffset, fb->info.red.offset, fb->info.red.length,
              fb->info.green.offset, fb->info.green.length, fb->info.blue.offset, fb->info.blue.length,
              fb->fixed.line_length, fb->fixed.smem_len);
        close(fb->fd); free(fb); return rc;
    }
    fb->grayscale = malbec;
    fb->length = size_t(fb->fixed.line_length) * fb->info.yres;
    fb->marker = (uint32_t(getpid()) << 16);
    pthread_mutex_init(&fb->mutex, nullptr);
    pthread_condattr_t attributes;
    pthread_condattr_init(&attributes);
    pthread_condattr_setclock(&attributes, CLOCK_MONOTONIC);
    pthread_cond_init(&fb->wake, &attributes);
    pthread_condattr_destroy(&attributes);
    auto& d = fb->device;
    d.common.tag = HARDWARE_DEVICE_TAG;
    d.common.module = const_cast<hw_module_t*>(module);
    d.common.close = closeFramebuffer;
    const_cast<uint32_t&>(d.width) = fb->info.xres;
    const_cast<uint32_t&>(d.height) = fb->info.yres;
    const_cast<int&>(d.stride) = fb->grayscale ? int(fb->fixed.line_length)
                                               : int(fb->fixed.line_length / 4);
    const_cast<int&>(d.format) = HAL_PIXEL_FORMAT_RGBX_8888;
    const_cast<float&>(d.xdpi) = 300;
    const_cast<float&>(d.ydpi) = 300;
    const_cast<float&>(d.fps) = 5;
    const_cast<int&>(d.minSwapInterval) = 1;
    const_cast<int&>(d.maxSwapInterval) = 1;
    const_cast<int&>(d.numFramebuffers) = 2;
    d.setSwapInterval = swapInterval;
    d.post = post;
    ALOGI("opened %ux%u %s, stride %d; no modeset or framebuffer write",
          d.width, d.height, fb->grayscale ? "Y8" : "RGBX", d.stride);
    *output = &d.common;
    return 0;
}
hw_module_methods_t methods = {openDevice};
} // namespace

gralloc_module_t HAL_MODULE_INFO_SYM = {
    .common = {
        .tag = HARDWARE_MODULE_TAG,
        .module_api_version = GRALLOC_MODULE_API_VERSION_0_1,
        .hal_api_version = HARDWARE_HAL_API_VERSION,
        .id = GRALLOC_HARDWARE_MODULE_ID,
        .name = "Kindle memfd software gralloc",
        .author = "WeReader on Kindle",
        .methods = &methods,
    },
    .registerBuffer = registerBuffer,
    .unregisterBuffer = unregisterBuffer,
    .lock = lockBuffer,
    .unlock = unlockBuffer,
};
