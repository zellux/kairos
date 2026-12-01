// On-device smoke tests. Default mode never opens or writes the framebuffer.
#include <hardware/gralloc.h>
#include <hardware/fb.h>
#include <EGL/egl.h>
#include <GLES/gl.h>
#include <cutils/properties.h>
#include <errno.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/wait.h>
#include <unistd.h>

#define REQUIRE(x) do { if (!(x)) { fprintf(stderr, "FAIL line %d: %s (EGL 0x%x)\n", __LINE__, #x, eglGetError()); return 1; } } while (0)

static int buffers(const gralloc_module_t* module, alloc_device_t* allocator) {
    buffer_handle_t buffer = nullptr;
    int stride = 0;
    REQUIRE(allocator->alloc(allocator, 13, 7, HAL_PIXEL_FORMAT_RGBA_8888,
                            GRALLOC_USAGE_SW_READ_OFTEN | GRALLOC_USAGE_SW_WRITE_OFTEN,
                            &buffer, &stride) == 0);
    REQUIRE(stride >= 13);
    void* pixels = nullptr;
    REQUIRE(module->lock(module, buffer, GRALLOC_USAGE_SW_WRITE_OFTEN, 0, 0, 13, 7, &pixels) == 0);
    memset(pixels, 0x3a, stride * 7 * 4);
    REQUIRE(module->unlock(module, buffer) == 0);
    pid_t child = fork();
    REQUIRE(child >= 0);
    if (!child) {
        // Force a fresh per-process mapping, just as a Binder receiver does.
        if (module->registerBuffer(module, buffer) ||
            module->lock(module, buffer, GRALLOC_USAGE_SW_WRITE_OFTEN, 0, 0, 13, 7, &pixels)) _exit(2);
        auto* bytes = static_cast<unsigned char*>(pixels);
        for (int i = 0; i < stride * 7 * 4; ++i) if (bytes[i] != 0x3a) _exit(3);
        bytes[stride * 6 * 4 + 12 * 4] = 0x7b;
        if (module->unlock(module, buffer) || module->unregisterBuffer(module, buffer)) _exit(4);
        _exit(0);
    }
    int status;
    REQUIRE(waitpid(child, &status, 0) == child && WIFEXITED(status) && WEXITSTATUS(status) == 0);
    REQUIRE(static_cast<unsigned char*>(pixels)[stride * 6 * 4 + 12 * 4] == 0x7b);
    REQUIRE(module->lock(module, buffer, 0, 12, 0, 2, 7, &pixels) == -EINVAL);
    // Importing a copy within the allocating process must not unmap its owner.
    auto* copy = native_handle_create(buffer->numFds, buffer->numInts);
    REQUIRE(copy);
    memcpy(copy->data, buffer->data, (buffer->numFds + buffer->numInts) * sizeof(int));
    copy->data[0] = dup(buffer->data[0]);
    REQUIRE(copy->data[0] >= 0);
    REQUIRE(module->registerBuffer(module, copy) == 0);
    REQUIRE(module->unregisterBuffer(module, copy) == 0);
    native_handle_close(copy);
    native_handle_delete(copy);
    REQUIRE(module->lock(module, buffer, 0, 0, 0, 13, 7, &pixels) == 0);
    REQUIRE(static_cast<unsigned char*>(pixels)[stride * 6 * 4 + 12 * 4] == 0x7b);
    REQUIRE(module->unlock(module, buffer) == 0);
    REQUIRE(allocator->free(allocator, buffer) == 0);
    REQUIRE(allocator->alloc(allocator, -1, 7, HAL_PIXEL_FORMAT_RGBA_8888, 0, &buffer, &stride) == -EINVAL);
    REQUIRE(allocator->alloc(allocator, 32768, 32768, HAL_PIXEL_FORMAT_RGBA_8888, 0, &buffer, &stride) == -ENOMEM);
    puts("MEMFD_GRALLOC_CROSS_PROCESS_PASS");
    return 0;
}
static int offscreen(int wantedVisual) {
    EGLDisplay display = eglGetDisplay(EGL_DEFAULT_DISPLAY);
    REQUIRE(display != EGL_NO_DISPLAY);
    EGLint major, minor;
    REQUIRE(eglInitialize(display, &major, &minor));
    const EGLint attributes[] = {EGL_SURFACE_TYPE, EGL_PBUFFER_BIT | EGL_WINDOW_BIT,
        EGL_RENDERABLE_TYPE, EGL_OPENGL_ES_BIT, EGL_RED_SIZE, 5,
        EGL_GREEN_SIZE, 6, EGL_BLUE_SIZE, 5,
        EGL_NATIVE_VISUAL_ID, wantedVisual, EGL_NONE};
    EGLConfig config = nullptr;
    bool found = false;
    EGLConfig candidates[32];
    EGLint count;
    REQUIRE(eglChooseConfig(display, attributes, candidates, 32, &count) && count > 0 && count <= 32);
    // libagl ignores EGL_NATIVE_VISUAL_ID during matching.
    // SurfaceFlinger also checks visual IDs itself.
    for (int i = 0; i < count; ++i) {
        EGLint visual;
        REQUIRE(eglGetConfigAttrib(display, candidates[i], EGL_NATIVE_VISUAL_ID, &visual));
        if (visual == wantedVisual) { config = candidates[i]; found = true; break; }
    }
    // libagl's first valid config is represented by index/pointer zero.
    REQUIRE(found);
    const EGLint pbuffer[] = {EGL_WIDTH, 16, EGL_HEIGHT, 16, EGL_NONE};
    EGLSurface surface = eglCreatePbufferSurface(display, config, pbuffer);
    REQUIRE(surface != EGL_NO_SURFACE);
    const EGLint version[] = {EGL_CONTEXT_CLIENT_VERSION, 1, EGL_NONE};
    EGLContext context = eglCreateContext(display, config, EGL_NO_CONTEXT, version);
    REQUIRE(context != EGL_NO_CONTEXT);
    REQUIRE(eglMakeCurrent(display, surface, surface, context));
    printf("EGL %d.%d; GL %s; renderer %s; visual=%d\n", major, minor, glGetString(GL_VERSION), glGetString(GL_RENDERER), wantedVisual);
    glViewport(0, 0, 16, 16);
    glClearColor(1, 0, 0, 1);
    glClear(GL_COLOR_BUFFER_BIT);
    glEnable(GL_SCISSOR_TEST);
    glScissor(8, 0, 8, 16);
    glClearColor(0, 1, 0, 1);
    glClear(GL_COLOR_BUFFER_BIT);
    glDisable(GL_SCISSOR_TEST);
    glFinish();
    REQUIRE(glGetError() == GL_NO_ERROR);
    unsigned char pixel[4] = {0xcc, 0xcc, 0xcc, 0xcc};
    glReadPixels(2, 2, 1, 1, GL_RGBA, GL_UNSIGNED_BYTE, pixel);
    GLenum error = glGetError();
    printf("red readback=%u,%u,%u,%u GL=0x%x\n", pixel[0], pixel[1], pixel[2], pixel[3], error);
    bool red = error == GL_NO_ERROR && pixel[0] == 255 && pixel[1] == 0 && pixel[2] == 0;
    glReadPixels(12, 2, 1, 1, GL_RGBA, GL_UNSIGNED_BYTE, pixel);
    error = glGetError();
    printf("green readback=%u,%u,%u,%u GL=0x%x\n", pixel[0], pixel[1], pixel[2], pixel[3], error);
    bool green = error == GL_NO_ERROR && pixel[0] == 0 && pixel[1] == 255 && pixel[2] == 0;
    unsigned char all[16 * 16 * 4] = {};
    glReadPixels(0, 0, 16, 16, GL_RGBA, GL_UNSIGNED_BYTE, all);
    printf("full readback red=%u,%u,%u green=%u,%u,%u\n", all[0], all[1], all[2], all[12 * 4], all[12 * 4 + 1], all[12 * 4 + 2]);
    REQUIRE(red && green && glGetError() == GL_NO_ERROR);
    for (int y = 0; y < 16; ++y) for (int x = 0; x < 16; ++x) {
        const unsigned char* p = all + (y * 16 + x) * 4;
        REQUIRE(p[0] == (x < 8 ? 255 : 0) && p[1] == (x < 8 ? 0 : 255) && p[2] == 0);
    }
    REQUIRE(eglMakeCurrent(display, EGL_NO_SURFACE, EGL_NO_SURFACE, EGL_NO_CONTEXT));
    REQUIRE(eglDestroyContext(display, context));
    REQUIRE(eglDestroySurface(display, surface));
    REQUIRE(eglTerminate(display));
    puts("SOFTWARE_GLES_PBUFFER_READBACK_PASS screen_drawn=false");
    return 0;
}
static int framebuffer(const gralloc_module_t* module, alloc_device_t* allocator, bool draw, bool capture) {
    framebuffer_device_t* fb = nullptr;
    REQUIRE(framebuffer_open(&module->common, &fb) == 0);
    printf("framebuffer %ux%u stride=%d format=%d dpi=%.0f fps=%.0f\n",
           fb->width, fb->height, fb->stride, fb->format, fb->xdpi, fb->fps);
    buffer_handle_t buffer;
    int stride;
    REQUIRE(allocator->alloc(allocator, fb->width, fb->height, fb->format,
                            GRALLOC_USAGE_HW_FB | GRALLOC_USAGE_SW_WRITE_OFTEN, &buffer, &stride) == 0);
    if (!draw) {
        REQUIRE(!property_get_bool("sys.kindle.display", false));
        REQUIRE(fb->post(fb, buffer) == -EPERM);
        puts("FRAMEBUFFER_INSPECT_AND_WRITE_GATE_PASS screen_drawn=false");
    } else {
        REQUIRE(property_get_bool("sys.kindle.headless", false) == capture);
        if (capture) {
            REQUIRE(!property_get_bool("sys.kindle.display", false));
            REQUIRE(property_set("sys.kindle.capture", "request") == 0);
        }
        void* pixels;
        REQUIRE(module->lock(module, buffer, GRALLOC_USAGE_SW_WRITE_OFTEN, 0, 0, fb->width, fb->height, &pixels) == 0);
        for (unsigned y = 0; y < fb->height; ++y) {
            auto* row = static_cast<unsigned char*>(pixels) + size_t(y) * stride * 4;
            for (unsigned x = 0; x < fb->width; ++x) {
                // RGBX: grayscale ramp above, RGB color blocks below.
                unsigned char gray = (x * 16 / fb->width) * 17;
                row[x * 4] = y < fb->height / 2 ? gray : (x < fb->width / 3 ? 255 : 0);
                row[x * 4 + 1] = y < fb->height / 2 ? gray : (x >= fb->width / 3 && x < fb->width * 2 / 3 ? 255 : 0);
                row[x * 4 + 2] = y < fb->height / 2 ? gray : (x >= fb->width * 2 / 3 ? 255 : 0);
                row[x * 4 + 3] = 255;
            }
        }
        REQUIRE(module->unlock(module, buffer) == 0);
        REQUIRE(fb->post(fb, buffer) == 0);
        if (capture) {
            char state[PROPERTY_VALUE_MAX];
            property_get("sys.kindle.capture", state, "");
            REQUIRE(!strcmp(state, "done"));
            REQUIRE(property_get_int32("sys.kindle.frames", 0) == 0);
            FILE* image = fopen("/data/misc/kindle-capture/frame.ppm", "rb");
            REQUIRE(image);
            char line[64];
            REQUIRE(fgets(line, sizeof(line), image) && !strcmp(line, "P6\n"));
            unsigned width, height;
            REQUIRE(fscanf(image, "%u %u", &width, &height) == 2 && fgetc(image) == '\n');
            REQUIRE(width == fb->width && height == fb->height);
            REQUIRE(fgets(line, sizeof(line), image) && !strcmp(line, "255\n"));
            auto* readback = static_cast<unsigned char*>(malloc(width * 3));
            REQUIRE(readback);
            for (unsigned y = 0; y < height; ++y) {
                REQUIRE(fread(readback, 1, width * 3, image) == width * 3);
                const auto* input = static_cast<const unsigned char*>(pixels) + size_t(y) * stride * 4;
                for (unsigned x = 0; x < width; ++x) {
                    REQUIRE(!memcmp(readback + x * 3, input + x * 4, 3));
                }
            }
            REQUIRE(fgetc(image) == EOF);
            free(readback);
            REQUIRE(fclose(image) == 0);
            puts("HEADLESS_CAPTURE_ALL_PIXELS_PASS screen_drawn=false");
        } else puts("HWTCON_FRAMEBUFFER_POST_PASS");
    }
    REQUIRE(allocator->free(allocator, buffer) == 0);
    REQUIRE(framebuffer_close(fb) == 0);
    return 0;
}
int main(int argc, char** argv) {
    bool info = argc == 2 && !strcmp(argv[1], "--fb-info");
    bool capture = argc == 2 && !strcmp(argv[1], "--headless-capture");
    bool draw = capture || (argc == 2 && !strcmp(argv[1], "--post"));
    REQUIRE(argc == 1 || info || draw);
    const hw_module_t* hardware;
    REQUIRE(hw_get_module(GRALLOC_HARDWARE_MODULE_ID, &hardware) == 0);
    REQUIRE(!strcmp(hardware->name, "Kindle memfd software gralloc"));
    auto* module = reinterpret_cast<const gralloc_module_t*>(hardware);
    alloc_device_t* allocator;
    REQUIRE(gralloc_open(hardware, &allocator) == 0);
    int rc = info || draw ? framebuffer(module, allocator, draw, capture) : buffers(module, allocator);
    REQUIRE(gralloc_close(allocator) == 0);
    if (rc) return rc;
    if (info || draw) return 0;
    REQUIRE(offscreen(HAL_PIXEL_FORMAT_RGBX_8888) == 0);
    REQUIRE(offscreen(HAL_PIXEL_FORMAT_RGBA_8888) == 0);
    return offscreen(HAL_PIXEL_FORMAT_RGB_565);
}
