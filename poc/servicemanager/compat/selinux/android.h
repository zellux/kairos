#pragma once
#include <selinux/avc.h>
struct selabel_handle *selinux_android_service_context_handle(void);
int selinux_log_callback(int type, const char *fmt, ...);
