# Kindle Paperwhite 5 (M2L3EK / Malbec) product definition:
# 1236x1648 8-bpp Y8 grayscale panel, ~512 MiB RAM, 32-bit Binder v7.

$(call inherit-product, device/wereader/kindle/kindle-base.mk)

PRODUCT_NAME := kindle_pw5
PRODUCT_DEVICE := kindle_pw5
PRODUCT_BRAND := wereader
PRODUCT_MODEL := Kindle Paperwhite 5 Android
PRODUCT_MANUFACTURER := wereader

DEVICE_PACKAGE_OVERLAYS := device/wereader/kindle_pw5/overlay

# Tighten Dalvik and dex2oat heaps for 512 MiB RAM (~474 MiB usable) under
# Linux heuristic overcommit (overcommit_memory=0), and map boot.art in place
# without spawning patchoat (which defaults to a 256 MiB heap reservation).
# The dex2oat -Xms values must also drop below -Xmx: the AOSP defaults in
# default.prop are 64m, and an initial heap above the 48m maximum aborts
# dex2oat (rosalloc "new_capacity <= max_capacity_") on every dexopt.
PRODUCT_PROPERTY_OVERRIDES += \
    dalvik.vm.dex2oat-Xms=16m \
    dalvik.vm.image-dex2oat-Xms=16m \
    dalvik.vm.heapstartsize=4m \
    dalvik.vm.heapgrowthlimit=48m \
    dalvik.vm.heapsize=64m \
    dalvik.vm.heapminfree=512k \
    dalvik.vm.heapmaxfree=2m \
    dalvik.vm.dex2oat-Xmx=48m \
    dalvik.vm.image-dex2oat-Xmx=48m \
    dalvik.vm.dex2oat-threads=1 \
    dalvik.vm.image-dex2oat-threads=1 \
    dalvik.vm.extra-opts=-Xnorelocate
