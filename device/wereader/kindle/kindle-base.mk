# Shared product definition for Kairos Kindle targets: a plain AOSP framework
# without telephony, wallpapers, or emulator-specific (goldfish) packages.

$(call inherit-product, $(SRC_TARGET_DIR)/product/locales_full.mk)
$(call inherit-product, $(SRC_TARGET_DIR)/product/generic_no_telephony.mk)

PRODUCT_LOCALES := zh_CN en_US

PRODUCT_PACKAGES += gralloc.kindle libGLES_android kindle_graphics_test kindle_surface_test
PRODUCT_PACKAGES += kindle_zygote_test kindle_input_test kindle_tap_test
PRODUCT_PACKAGES += kindle_container_enter kindle_loop_cache
PRODUCT_PACKAGES += kindle_framework_probe
PRODUCT_PACKAGES += kindle_reader_controls
PRODUCT_PACKAGES += Kairos
# Removes unused stock apps; see overrides/Android.mk.
PRODUCT_PACKAGES += KindleOverrides

# Shared resource defaults; per-device overlays (DEVICE_PACKAGE_OVERLAYS) add to these.
PRODUCT_PACKAGE_OVERLAYS += device/wereader/kindle/overlay

# Container boot: the marker switches init into container mode and doubles as
# its kernel command line; init.container.rc replaces /init.rc.
PRODUCT_COPY_FILES += \
    device/wereader/kindle/android_container:root/.android_container \
    device/wereader/kindle/init.container.rc:root/init.container.rc
PRODUCT_COPY_FILES += \
    device/wereader/kindle/netd-container.sh:system/etc/netd-container.sh
PRODUCT_COPY_FILES += \
    device/wereader/kindle/fstab.kindle:root/fstab.kindle
PRODUCT_COPY_FILES += \
    device/wereader/kindle/pt_mt.idc:system/usr/idc/pt_mt.idc
PRODUCT_COPY_FILES += \
    frameworks/native/data/etc/android.software.app_widgets.xml:system/etc/permissions/android.software.app_widgets.xml
PRODUCT_COPY_FILES += \
    frameworks/native/data/etc/android.hardware.ethernet.xml:system/etc/permissions/android.hardware.ethernet.xml

# logd must not drain the host's /proc/kmsg or read its audit netlink socket.
PRODUCT_DEFAULT_PROPERTY_OVERRIDES += \
    logd.kernel=false \
    logd.auditd=false

# Every non-user build sets ro.kernel.android.checkjni=1; an explicit
# dalvik.vm.checkjni=false wins (AndroidRuntime::startVm), removing CheckJNI
# overhead from every JNI call.
PRODUCT_PROPERTY_OVERRIDES += \
    ro.kindle.software_ui=true \
    ro.hardware.egl=android \
    ro.opengles.version=65536 \
    ro.sf.lcd_density=280 \
    ro.config.low_ram=true \
    dalvik.vm.checkjni=false
