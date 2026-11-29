/* Subset of Android's <cutils/multiuser.h>. */
#pragma once
#include <sys/types.h>
#define AID_USER 100000
static inline uid_t multiuser_get_app_id(uid_t uid) { return uid % AID_USER; }
