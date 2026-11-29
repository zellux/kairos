# Android 7.1 userspace running in a container on a jailbroken Kindle
# (MediaTek, 2x Cortex-A7, Amazon 5.15 kernel). See poc/README.md.

TARGET_ARCH := arm
TARGET_ARCH_VARIANT := armv7-a-neon
TARGET_CPU_VARIANT := cortex-a7
TARGET_CPU_ABI := armeabi-v7a
TARGET_CPU_ABI2 := armeabi

# The Kindle kernel only speaks the 64-bit binder protocol (v8), even for a
# 32-bit userspace. Without this libbinder/servicemanager build with
# BINDER_IPC_32BIT and fail with "kernel driver version (8) differs".
TARGET_USES_64_BIT_BINDER := true

# Kernel and bootloader are the Kindle's own; we only ship /system.
TARGET_NO_KERNEL := true
TARGET_NO_BOOTLOADER := true
TARGET_NO_RECOVERY := true

TARGET_USERIMAGES_USE_EXT4 := true
TARGET_USERIMAGES_SPARSE_EXT_DISABLED := true
BOARD_SYSTEMIMAGE_PARTITION_SIZE := 536870912  # 512 MB (~360 MB used)
BOARD_USERDATAIMAGE_PARTITION_SIZE := 268435456  # 256 MB
BOARD_FLASH_BLOCK_SIZE := 512

# No GPU: SurfaceFlinger composes with the software libagl, apps draw with Skia.
USE_OPENGL_RENDERER := true
# Keep the HWC1 framebuffer fallback; the HWC2 path requires a composer HAL.
TARGET_USES_HWC2 := false
NUM_FRAMEBUFFER_SURFACE_BUFFERS := 2

BOARD_USES_GENERIC_AUDIO := true
USE_CAMERA_STUB := true

ifeq ($(HOST_OS),linux)
  ifeq ($(WITH_DEXPREOPT),)
    WITH_DEXPREOPT := true
  endif
endif
