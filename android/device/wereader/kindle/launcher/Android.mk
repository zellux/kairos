LOCAL_PATH := $(call my-dir)
include $(CLEAR_VARS)
LOCAL_PACKAGE_NAME := Kairos
LOCAL_MODULE_TAGS := optional
LOCAL_SRC_FILES := $(call all-java-files-under, src)
# The fixed Android 7 product provides PackageStats for on-demand size queries.
# No install/delete privilege or platform signing is granted to this app.
LOCAL_DEX_PREOPT := false
# Keep this small APK intact; the release gate also verifies its Activity.
# Earlier resource-free builds lost the entry point through N's shrinker.
LOCAL_PROGUARD_ENABLED := disabled
include $(BUILD_PACKAGE)
