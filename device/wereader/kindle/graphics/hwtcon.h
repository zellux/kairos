// Minimal fixed-width userspace ABI, checked against FBInk eink/mtk-kindle.h:
// https://github.com/NiLuJe/FBInk/blob/master/eink/mtk-kindle.h
// No mode-setting, panning, power, or global driver configuration ioctls.
#pragma once
#include <stdint.h>
#include <sys/ioctl.h>

struct KindleRect { uint32_t top, left, width, height; };
struct KindleUpdate {
    KindleRect region;
    uint32_t waveform, mode, marker;
    int32_t temperature;
    uint32_t flags;
    int32_t dither, quantization;
    uint32_t alternate_address, alternate_width, alternate_height;
    KindleRect alternate_region;
    uint32_t swipe_direction, swipe_steps;
    uint32_t histogram_bw, histogram_gray, timestamp_pxp, timestamp_epdc;
};
struct KindleMarker { uint32_t marker, collision; };
static_assert(sizeof(KindleUpdate) == 96, "hwtcon update ABI");
static_assert(sizeof(KindleMarker) == 8, "hwtcon marker ABI");
#define KINDLE_SEND_UPDATE _IOW('F', 0x2e, KindleUpdate)
#define KINDLE_WAIT_UPDATE _IOWR('F', 0x2f, KindleMarker)
