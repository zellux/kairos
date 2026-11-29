// Synthetic software producer -> Binder BufferQueue -> SurfaceFlinger -> HAL.
#include <binder/ProcessState.h>
#include <android/native_window.h>
#include <gui/Surface.h>
#include <gui/SurfaceComposerClient.h>
#include <gui/SurfaceControl.h>
#include <ui/PixelFormat.h>
#include <utils/String8.h>
#include <stdio.h>
#include <fcntl.h>
#include <linux/fb.h>
#include <sys/ioctl.h>
#include <unistd.h>

using namespace android;
int main() {
    ProcessState::self()->startThreadPool();
    sp<SurfaceComposerClient> client = new SurfaceComposerClient;
    if (client->initCheck() != NO_ERROR) return 1;
    sp<SurfaceControl> control = client->createSurface(String8("Kindle graphics smoke test"),
                                                       1272, 1696, PIXEL_FORMAT_RGBA_8888, 0);
    if (control == nullptr || !control->isValid()) return 2;
    SurfaceComposerClient::openGlobalTransaction();
    status_t layer = control->setLayer(0x3fffffff);
    status_t shown = control->show();
    SurfaceComposerClient::closeGlobalTransaction(true);
    if (layer || shown) return 3;
    sp<Surface> surface = control->getSurface();
    ANativeWindow_Buffer buffer;
    if (surface->lock(&buffer, nullptr)) return 4;
    if (buffer.width != 1272 || buffer.height != 1696 || buffer.format != PIXEL_FORMAT_RGBA_8888) {
        surface->unlockAndPost();
        return 5;
    }
    for (int y = 0; y < buffer.height; ++y) {
        auto* row = static_cast<unsigned char*>(buffer.bits) + size_t(y) * buffer.stride * 4;
        for (int x = 0; x < buffer.width; ++x) {
            bool ink = (y >= 160 && y < 270 && x >= 90 && x < 1060) ||
                       (y >= 370 && y < 1100 && y % 100 < 14 && x >= 90 && x < 1180);
            unsigned char gray = ink ? 24 : 248;
            row[x * 4] = gray;
            row[x * 4 + 1] = gray;
            row[x * 4 + 2] = gray;
            row[x * 4 + 3] = 255;
        }
    }
    if (surface->unlockAndPost()) return 6;
    // Keep the layer alive long enough for a 5 Hz compositor and EPD update.
    sleep(3);
    int fd = open("/dev/graphics/fb0", O_RDONLY | O_CLOEXEC);
    fb_fix_screeninfo fixed;
    unsigned char dark[4], light[4];
    if (fd < 0 || ioctl(fd, FBIOGET_FSCREENINFO, &fixed) ||
        pread(fd, dark, 4, 200 * fixed.line_length + 100 * 4) != 4 ||
        pread(fd, light, 4, 300 * fixed.line_length + 100 * 4) != 4) return 7;
    close(fd);
    if (dark[0] != 24 || dark[1] != 24 || dark[2] != 24 ||
        light[0] != 248 || light[1] != 248 || light[2] != 248) {
        fprintf(stderr, "surface pixels mismatch dark=%u,%u,%u light=%u,%u,%u\n",
                dark[0], dark[1], dark[2], light[0], light[1], light[2]);
        return 8;
    }
    puts("SURFACEFLINGER_SOFTWARE_COMPOSITION_PIXEL_CHECK_PASS");
    return 0;
}
