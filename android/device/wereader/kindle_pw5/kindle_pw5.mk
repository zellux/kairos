# Kindle Paperwhite 5 (M2L3EK / Malbec) product definition:
# 1236x1648 8-bpp Y8 grayscale panel, ~512 MiB RAM, 32-bit Binder v7.

$(call inherit-product, device/wereader/kindle/kindle-base.mk)

PRODUCT_NAME := kindle_pw5
PRODUCT_DEVICE := kindle_pw5
PRODUCT_BRAND := wereader
PRODUCT_MODEL := Kindle Paperwhite 5 Android
PRODUCT_MANUFACTURER := wereader

# Tighten Dalvik heap limits for 512 MiB RAM (~474 MiB usable).
PRODUCT_PROPERTY_OVERRIDES += \
    dalvik.vm.heapsize=128m \
    dalvik.vm.heapgrowthlimit=64m
