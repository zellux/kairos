# Empty package whose only job is LOCAL_OVERRIDES_PACKAGES: drop stock apps
# that this single-purpose reader never needs, so their processes (notably
# the persistent com.android.phone and the IME that lmkd kept killing and
# restarting) stop competing for the container's memory. Inherited
# PRODUCT_PACKAGES cannot otherwise be removed in Android 7.
LOCAL_PATH := $(call my-dir)
include $(CLEAR_VARS)
LOCAL_PACKAGE_NAME := KindleOverrides
LOCAL_MODULE_TAGS := optional
LOCAL_SDK_VERSION := current
LOCAL_CERTIFICATE := platform
LOCAL_OVERRIDES_PACKAGES := \
    LatinIME \
    TeleService MmsService \
    Email Calendar CalendarProvider Contacts DeskClock \
    Camera2 Gallery2 Music MusicFX QuickSearchBox Browser2 \
    EasterEgg ExactCalculator BasicDreams PicoTts \
    Bluetooth BluetoothMidiService PrintRecommendationService \
    EmergencyInfo ManagedProvisioning StorageManager
include $(BUILD_PACKAGE)
