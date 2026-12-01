include device/wereader/kindle/BoardConfig.mk

# Kindle Paperwhite 5 (M2L3EK / Malbec, 4.9.77-lab126) enables
# CONFIG_ANDROID_BINDER_IPC_32BIT=y and speaks the 32-bit Binder protocol (v7).
TARGET_USES_64_BIT_BINDER := false
