LOCAL_PATH := $(call my-dir)
include $(CLEAR_VARS)
LOCAL_MODULE := gralloc.kindle
LOCAL_MODULE_RELATIVE_PATH := hw
LOCAL_SRC_FILES := gralloc.cpp
LOCAL_SHARED_LIBRARIES := liblog libcutils
LOCAL_CFLAGS := -Wall -Wextra -Werror -Wno-missing-field-initializers -DLOG_TAG=\"gralloc.kindle\"
include $(BUILD_SHARED_LIBRARY)

include $(CLEAR_VARS)
LOCAL_MODULE := kindle_graphics_test
LOCAL_SRC_FILES := graphics_test.cpp
LOCAL_SHARED_LIBRARIES := libhardware libcutils libEGL libGLESv1_CM
LOCAL_CFLAGS := -Wall -Wextra -Werror
include $(BUILD_EXECUTABLE)

include $(CLEAR_VARS)
LOCAL_MODULE := kindle_surface_test
LOCAL_SRC_FILES := surface_test.cpp
LOCAL_SHARED_LIBRARIES := libgui libui libutils libbinder
LOCAL_CFLAGS := -Wall -Wextra -Werror
include $(BUILD_EXECUTABLE)
