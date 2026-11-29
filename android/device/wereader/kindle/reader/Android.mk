LOCAL_PATH := $(call my-dir)
include $(CLEAR_VARS)
LOCAL_MODULE := kindle_reader_controls
LOCAL_SRC_FILES := ReaderControls.java ReaderInputFilter.java PullDownGesture.java ReaderInputFilterSelfTest.java StartupProgress.java ReaderStartupChecks.java
LOCAL_DEX_PREOPT := false
LOCAL_JAVA_LIBRARIES := framework
include $(BUILD_JAVA_LIBRARY)
