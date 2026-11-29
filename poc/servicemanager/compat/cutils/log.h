/* Minimal stand-in for Android's <cutils/log.h>: log to stderr. */
#pragma once
#include <stdio.h>
#ifndef LOG_TAG
#define LOG_TAG NULL
#endif
#define ALOG_(lvl, ...) (fprintf(stderr, "%s %s: ", lvl, LOG_TAG), fprintf(stderr, __VA_ARGS__), fputc('\n', stderr))
#define ALOGV(...) ((void)0)
#define ALOGD(...) ALOG_("D", __VA_ARGS__)
#define ALOGI(...) ALOG_("I", __VA_ARGS__)
#define ALOGW(...) ALOG_("W", __VA_ARGS__)
#define ALOGE(...) ALOG_("E", __VA_ARGS__)
