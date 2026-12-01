# Kindle Colorsoft product definition (1272x1696 32-bpp RGBX, 1 GiB RAM, 64-bit Binder v8).

$(call inherit-product, device/wereader/kindle/kindle-base.mk)

PRODUCT_NAME := kindle
PRODUCT_DEVICE := kindle
PRODUCT_BRAND := wereader
PRODUCT_MODEL := Kindle Android
PRODUCT_MANUFACTURER := wereader

PRODUCT_PROPERTY_OVERRIDES += \
    dalvik.vm.heapsize=256m \
    dalvik.vm.heapgrowthlimit=128m
