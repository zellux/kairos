LOCAL_PATH := $(call my-dir)
include $(CLEAR_VARS)
LOCAL_MODULE := kindle_memfd_test
LOCAL_MODULE_TAGS := optional
LOCAL_SRC_FILES := memfd_test.c
LOCAL_SHARED_LIBRARIES := libcutils
LOCAL_CFLAGS := -Wall -Wextra -Werror
include $(BUILD_EXECUTABLE)

include $(CLEAR_VARS)
LOCAL_MODULE := kindle_input_test
LOCAL_SRC_FILES := input_test.c
LOCAL_FORCE_STATIC_EXECUTABLE := true
LOCAL_STATIC_LIBRARIES := libc
LOCAL_CFLAGS := -Wall -Wextra -Werror
include $(BUILD_EXECUTABLE)

include $(CLEAR_VARS)
LOCAL_MODULE := kindle_tap_test
LOCAL_SRC_FILES := tap_test.cpp
LOCAL_SHARED_LIBRARIES := libbinder libinput libutils libcutils liblog libpowermanager
LOCAL_CFLAGS := -Wall -Wextra -Werror
include $(BUILD_EXECUTABLE)

include $(CLEAR_VARS)
LOCAL_MODULE := kindle_framework_probe
LOCAL_SRC_FILES := FrameworkProbe.java
LOCAL_DEX_PREOPT := false
LOCAL_JAVA_LIBRARIES := framework
include $(BUILD_JAVA_LIBRARY)

include $(CLEAR_VARS)
LOCAL_MODULE := kindle_zygote_test
LOCAL_SRC_FILES := zygote_test.c
LOCAL_CFLAGS := -Wall -Wextra -Werror
include $(BUILD_EXECUTABLE)
