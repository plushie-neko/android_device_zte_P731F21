#
# Copyright (C) 2026 The LineageOS Project
#
# SPDX-License-Identifier: Apache-2.0
#

# Register Soong namespaces (device rootdir, Pixel thermal/libperfmgr, hardware/sprd OSS HALs, Mesa3D)
PRODUCT_SOONG_NAMESPACES += \
    $(LOCAL_PATH) \
    external/mesa3d \
    hardware/google/interfaces \
    hardware/google/pixel \
    hardware/sprd

# Virtual A/B & Dynamic Partitions (matches stock super VIRTUAL_AB=0x1, group_unisoc=2591031296 B)
$(call inherit-product, $(SRC_TARGET_DIR)/product/virtual_ab_ota.mk)
PRODUCT_USE_DYNAMIC_PARTITIONS := true
PRODUCT_SHIPPING_API_LEVEL := 30

# Overlays
DEVICE_PACKAGE_OVERLAYS += \
    $(LOCAL_PATH)/overlay \
    $(LOCAL_PATH)/overlay-lineage

# Screen density (480x960 @ 200dpi)
PRODUCT_AAPT_CONFIG := normal hdpi
PRODUCT_AAPT_PREF_CONFIG := hdpi
PRODUCT_CHARACTERISTICS := default

# A/B OTA partitions (vbmeta intentionally excluded to preserve factory modem/GDSP chain)
AB_OTA_UPDATER := true
AB_OTA_PARTITIONS += \
    boot \
    product \
    system \
    system_ext \
    vendor

# A/B Update Engine & Boot Control (recovery passthrough HAL for fastbootd/recovery)
PRODUCT_PACKAGES += \
    android.hardware.boot@1.1-impl.recovery \
    update_engine \
    update_engine_sideload \
    update_verifier \
    otapreopt_script \
    cppreopts.sh

# Fastbootd
PRODUCT_PACKAGES += \
    fastbootd \
    android.hardware.fastboot@1.0-impl-mock \
    android.hardware.fastboot@1.0-impl-mock.recovery

# Recovery & Storage tools
PRODUCT_PACKAGES += \
    e2fsck \
    mke2fs \
    resize2fs \
    tune2fs \
    fsck.f2fs \
    mkfs.f2fs

# Vendor shell / basic tools (replaces stripped stock toybox/sh/vndservicemanager)
PRODUCT_PACKAGES += \
    sh_vendor \
    toybox_vendor \
    vndservicemanager

# Rootdir (cleaned fstabs, ueventd, and init scripts with zero insmod calls)
PRODUCT_PACKAGES += \
    fstab.sp7731e_1h10 \
    fstab.enableswap \
    init.sp7731e_1h10.rc \
    init.sp7731e_1h10.usb.rc \
    init.ram.rc \
    init.storage.rc \
    init.vendor.rc \
    init.md.rc \
    init.P731F21.perf.rc \
    P731F21_vendor_init_rc \
    P731F21_vbc_eq_symlink \
    P731F21_charger_animation

# Ensure first-stage mount fstab and recovery USB ConfigFS init are in ramdisk/recovery
PRODUCT_COPY_FILES += \
    $(LOCAL_PATH)/rootdir/etc/fstab.sp7731e_1h10:$(TARGET_COPY_OUT_RAMDISK)/fstab.sp7731e_1h10 \
    $(LOCAL_PATH)/rootdir/etc/fstab.sp7731e_1h10:$(TARGET_COPY_OUT_RECOVERY)/root/first_stage_ramdisk/fstab.sp7731e_1h10 \
    $(LOCAL_PATH)/recovery/root/init.recovery.sp7731e_1h10.rc:$(TARGET_COPY_OUT_RECOVERY)/root/init.recovery.sp7731e_1h10.rc \
    $(LOCAL_PATH)/rootdir/etc/ueventd.sp7731e_1h10.rc:$(TARGET_COPY_OUT_VENDOR)/ueventd.rc

# Standard Android 11 Hardware Feature Permissions
PRODUCT_COPY_FILES += \
    frameworks/native/data/etc/android.hardware.bluetooth.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.hardware.bluetooth.xml \
    frameworks/native/data/etc/android.hardware.bluetooth_le.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.hardware.bluetooth_le.xml \
    frameworks/native/data/etc/android.hardware.broadcastradio.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.hardware.broadcastradio.xml \
    frameworks/native/data/etc/android.hardware.camera.flash-autofocus.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.hardware.camera.flash-autofocus.xml \
    frameworks/native/data/etc/android.hardware.camera.front.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.hardware.camera.front.xml \
    frameworks/native/data/etc/android.hardware.location.gps.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.hardware.location.gps.xml \
    frameworks/native/data/etc/android.hardware.opengles.aep.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.hardware.opengles.aep.xml \
    frameworks/native/data/etc/android.hardware.se.omapi.uicc.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.hardware.se.omapi.uicc.xml \
    frameworks/native/data/etc/android.hardware.sensor.accelerometer.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.hardware.sensor.accelerometer.xml \
    frameworks/native/data/etc/android.hardware.sensor.proximity.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.hardware.sensor.proximity.xml \
    frameworks/native/data/etc/android.hardware.telephony.gsm.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.hardware.telephony.gsm.xml \
    frameworks/native/data/etc/android.hardware.touchscreen.multitouch.distinct.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.hardware.touchscreen.multitouch.distinct.xml \
    frameworks/native/data/etc/android.hardware.touchscreen.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.hardware.touchscreen.xml \
    frameworks/native/data/etc/android.hardware.usb.accessory.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.hardware.usb.accessory.xml \
    frameworks/native/data/etc/android.hardware.wifi.direct.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.hardware.wifi.direct.xml \
    frameworks/native/data/etc/android.hardware.wifi.passpoint.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.hardware.wifi.passpoint.xml \
    frameworks/native/data/etc/android.hardware.wifi.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.hardware.wifi.xml \
    frameworks/native/data/etc/android.software.controls.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.software.controls.xml \
    frameworks/native/data/etc/android.software.ipsec_tunnels.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.software.ipsec_tunnels.xml \
    frameworks/native/data/etc/android.software.midi.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.software.midi.xml \
    frameworks/native/data/etc/android.software.verified_boot.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.software.verified_boot.xml \
    frameworks/native/data/etc/handheld_core_hardware.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/handheld_core_hardware.xml

# VINTF HAL manifest fragments are merged via DEVICE_MANIFEST_FILE in BoardConfig.mk.

# Source-built AOSP HALs (Wave 1)
PRODUCT_PACKAGES += \
    android.hardware.audio.service \
    android.hardware.audio@6.0-impl \
    android.hardware.audio.effect@6.0-impl \
    audio.primary.default \
    audio.r_submix.default \
    audio.usb.default \
    audio.bluetooth.default \
    android.hardware.bluetooth.audio@2.0-impl \
    android.hardware.cas@1.2-service-lazy \
    android.hardware.drm@1.3-service-lazy.clearkey \
    android.hardware.graphics.allocator@2.0-service \
    android.hardware.graphics.allocator@2.0-impl \
    android.hardware.graphics.composer@2.1-service \
    android.hardware.graphics.mapper@2.0-impl-2.1 \
    android.hardware.health@2.1-service \
    android.hardware.health@2.1-impl \
    android.hardware.health@2.1-impl.recovery \
    android.hardware.media.omx@1.0-service \
    android.hardware.power.stats@1.0-service.mock \
    android.hardware.rebootescrow-service.default \
    android.hardware.renderscript@1.0-impl \
    android.hardware.sensors@1.0-service \
    android.hardware.sensors@1.0-impl

# Experimental Panfrost + kmsro + minigbm + drm_hwcomposer graphics stack
PRODUCT_PACKAGES += \
    libGLES_mesa \
    gralloc.minigbm \
    hwcomposer.drm_minigbm \
    libdrm.vendor

# Source-built SPRD & Pixel OSS HALs (Wave 2: replaces combined@1.0 & Unisoc power)
PRODUCT_PACKAGES += \
    android.hardware.light-service.sprd \
    android.hardware.vibrator-service.sprd \
    android.hardware.memtrack@1.0-service \
    android.hardware.memtrack@1.0-impl \
    memtrack.sp7731e \
    android.hardware.power-service.sprd-libperfmgr \
    android.hardware.thermal@2.0-service.pixel

PRODUCT_COPY_FILES += \
    $(LOCAL_PATH)/configs/powerhint.json:$(TARGET_COPY_OUT_VENDOR)/etc/powerhint.json \
    $(LOCAL_PATH)/configs/thermal_info_config.json:$(TARGET_COPY_OUT_VENDOR)/etc/thermal_info_config.json

# Additional VNDK-30 / AOSP HIDL libraries required by stock vendor HALs
PRODUCT_PACKAGES += \
    android.frameworks.cameraservice.service@2.1.vendor \
    android.hardware.audio@5.0.vendor \
    android.hardware.audio.effect@5.0.vendor \
    android.hardware.audio@6.0.vendor \
    android.hardware.audio.effect@6.0.vendor \
    android.hardware.bluetooth@1.1.vendor \
    android.hardware.bluetooth.audio@2.0.vendor \
    android.hardware.boot@1.1.vendor \
    android.hardware.broadcastradio@1.0.vendor \
    android.hardware.broadcastradio@2.0.vendor \
    android.hardware.camera.device@3.6.vendor \
    android.hardware.camera.provider@2.4.vendor \
    android.hardware.cas@1.2.vendor \
    android.hardware.drm@1.3.vendor \
    android.hardware.gatekeeper@1.0.vendor \
    android.hardware.gnss@2.1.vendor \
    android.hardware.graphics.allocator@2.0.vendor \
    android.hardware.graphics.composer@2.1.vendor \
    android.hardware.graphics.mapper@2.1.vendor \
    android.hardware.health@2.1.vendor \
    android.hardware.keymaster@4.1.vendor \
    android.hardware.light-V1-ndk_platform.vendor \
    android.hardware.media.omx@1.0.vendor \
    android.hardware.memtrack@1.0.vendor \
    android.hardware.power-V1-ndk_platform.vendor \
    android.hardware.power.stats@1.0.vendor \
    android.hardware.radio@1.5.vendor \
    android.hardware.radio.config@1.1.vendor \
    android.hardware.radio.config@1.2.vendor \
    android.hardware.radio.deprecated@1.0.vendor \
    android.hardware.audio.common@5.0-util.vendor \
    libaudiofoundation.vendor \
    libeffects \
    libeffectsconfig.vendor \
    libnbaio_mono \
    android.hardware.rebootescrow-V1-ndk_platform.vendor \
    android.hardware.renderscript@1.0.vendor \
    android.hardware.secure_element@1.0.vendor \
    android.hardware.sensors@1.0.vendor \
    android.hardware.thermal@2.0.vendor \
    android.hardware.vibrator-V1-ndk_platform.vendor \
    android.hardware.wifi@1.4.vendor \
    android.hardware.wifi.hostapd@1.2.vendor \
    android.hardware.wifi.supplicant@1.3.vendor \
    libmediandk.vendor \
    libradio_metadata.vendor

# Inherit proprietary vendor blobs
$(call inherit-product-if-exists, vendor/zte/P731F21/P731F21-vendor.mk)
