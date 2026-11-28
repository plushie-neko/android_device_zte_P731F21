#
# Copyright (C) 2026 The LineageOS Project
#
# SPDX-License-Identifier: Apache-2.0
#

DEVICE_PATH := device/zte/P731F21

# Architecture (Unisoc SC7731E / pike2 — 32-bit ARMv7-A Cortex-A7)
TARGET_ARCH := arm
TARGET_ARCH_VARIANT := armv7-a-neon
TARGET_CPU_ABI := armeabi-v7a
TARGET_CPU_ABI2 := armeabi
TARGET_CPU_VARIANT := cortex-a7
TARGET_USES_64_BIT_BINDER := true

# Platform / Bootloader
TARGET_BOARD_PLATFORM := sp7731e
TARGET_BOOTLOADER_BOARD_NAME := sp7731e_1h10
TARGET_NO_BOOTLOADER := true
TARGET_NO_RADIOIMAGE := true

# Assert
TARGET_OTA_ASSERT_DEVICE := P731F21,P731F21_1

# Build compatibility (stock Android 11 VNDK 30 vendor blobs)
BUILD_BROKEN_DUP_RULES := true
BUILD_BROKEN_ELF_PREBUILT_PRODUCT_COPY_FILES := true

# Inline strictly-monolithic (=y only, CONFIG_MODULES=n) 4.14.193+ BakaSU Kernel
TARGET_KERNEL_SOURCE := kernel/zte/P731F21
TARGET_KERNEL_CONFIG := zte_p731f21_bakasu_defconfig
TARGET_KERNEL_ARCH := arm
BOARD_KERNEL_IMAGE_NAME := Image
TARGET_KERNEL_CLANG_COMPILE := true
TARGET_KERNEL_CLANG_VERSION := r383902b
KERNEL_CLANG_TRIPLE := CLANG_TRIPLE=arm-linux-gnueabi-
KERNEL_LD := LD=ld.lld AR=llvm-ar NM=llvm-nm OBJCOPY=llvm-objcopy OBJDUMP=llvm-objdump STRIP=llvm-strip

# Boot Image Header v2 & Prebuilt 0xd7b7ab1e DTB Table (exact stock boot_a offsets)
BOARD_BOOT_HEADER_VERSION := 2
BOARD_KERNEL_PAGESIZE := 2048
BOARD_KERNEL_BASE := 0x00000000
BOARD_KERNEL_OFFSET := 0x00008000
BOARD_RAMDISK_OFFSET := 0x05400000
BOARD_KERNEL_TAGS_OFFSET := 0x00000100
BOARD_DTB_OFFSET := 0x01f00000
BOARD_PREBUILT_DTBIMAGE_DIR := $(DEVICE_PATH)/prebuilt/dtbs
BOARD_INCLUDE_DTB_IN_BOOTIMG := true

BOARD_KERNEL_CMDLINE := console=ttyS1,115200n8 buildvariant=user
# Initial bring-up permissive stage; removed in Task 8 after AVC audit
BOARD_KERNEL_CMDLINE += androidboot.selinux=permissive

BOARD_MKBOOTIMG_ARGS += \
    --kernel_offset $(BOARD_KERNEL_OFFSET) \
    --ramdisk_offset $(BOARD_RAMDISK_OFFSET) \
    --tags_offset $(BOARD_KERNEL_TAGS_OFFSET) \
    --dtb_offset $(BOARD_DTB_OFFSET) \
    --header_version $(BOARD_BOOT_HEADER_VERSION)

# A/B Recovery-as-Boot + XZ ramdisk (kernel has CONFIG_RD_XZ=y)
AB_OTA_UPDATER := true
BOARD_USES_RECOVERY_AS_BOOT := true
TARGET_NO_RECOVERY := true
BOARD_BUILD_SYSTEM_ROOT_IMAGE := false
BOARD_RAMDISK_USE_XZ := true
TARGET_RECOVERY_FSTAB := $(DEVICE_PATH)/rootdir/etc/fstab.sp7731e_1h10
TARGET_RECOVERY_PIXEL_FORMAT := RGBX_8888

# Partitions & Virtual A/B Dynamic Partitions (exact GPT & LP geometry)
BOARD_FLASH_BLOCK_SIZE := 131072
BOARD_BOOTIMAGE_PARTITION_SIZE := 36700160
BOARD_DTBOIMG_PARTITION_SIZE := 8388608
BOARD_CACHEIMAGE_PARTITION_SIZE := 104857600
BOARD_CACHEIMAGE_FILE_SYSTEM_TYPE := ext4
BOARD_USERDATAIMAGE_FILE_SYSTEM_TYPE := f2fs
BOARD_USES_METADATA_PARTITION := true

BOARD_SUPER_PARTITION_SIZE := 2595225600
BOARD_SUPER_PARTITION_GROUPS := group_unisoc
BOARD_GROUP_UNISOC_SIZE := 2591031296
BOARD_GROUP_UNISOC_PARTITION_LIST := system system_ext vendor product

BOARD_SYSTEMIMAGE_FILE_SYSTEM_TYPE := ext4
BOARD_SYSTEM_EXTIMAGE_FILE_SYSTEM_TYPE := ext4
BOARD_VENDORIMAGE_FILE_SYSTEM_TYPE := ext4
BOARD_PRODUCTIMAGE_FILE_SYSTEM_TYPE := ext4

TARGET_USERIMAGES_USE_EXT4 := true
TARGET_USERIMAGES_USE_F2FS := true
BOARD_HAS_LARGE_FILESYSTEM := true

TARGET_COPY_OUT_VENDOR := vendor
TARGET_COPY_OUT_PRODUCT := product
TARGET_COPY_OUT_SYSTEM_EXT := system_ext

BOARD_ROOT_EXTRA_FOLDERS := \
    metadata \
    mnt/vendor \
    mnt/vendor/persist \
    mnt/vendor/socko \
    mnt/vendor/odmko

# Android Verified Boot (Unisoc unlocked boot_a requires SHA256_RSA4096 + rollback_index 1)
BOARD_AVB_ENABLE := true
BOARD_AVB_MAKE_VBMETA_IMAGE_ARGS += --flags 3
BOARD_AVB_BOOT_KEY_PATH := $(DEVICE_PATH)/avb/testkey_rsa4096.pem
BOARD_AVB_BOOT_ALGORITHM := SHA256_RSA4096
BOARD_AVB_BOOT_ROLLBACK_INDEX := 1
BOARD_AVB_BOOT_ROLLBACK_INDEX_LOCATION := 1

# Display / Graphics
NUM_FRAMEBUFFER_SURFACE_BUFFERS := 3
TARGET_SCREEN_DENSITY := 240

# Properties
TARGET_SYSTEM_PROP += $(DEVICE_PATH)/system.prop
TARGET_VENDOR_PROP += $(DEVICE_PATH)/vendor.prop

# Security patch level matching stock vendor blobs (avoids Keymaster rollback warnings)
VENDOR_SECURITY_PATCH := 2023-06-05

# Treble / VNDK / VINTF
BOARD_VNDK_VERSION := current
PRODUCT_FULL_TREBLE_OVERRIDE := true
DEVICE_MANIFEST_FILE := \
    $(DEVICE_PATH)/vintf/manifest.xml \
    $(DEVICE_PATH)/vintf/manifest/android.hardware.gatekeeper@1.0-service.trusty.xml \
    $(DEVICE_PATH)/vintf/manifest/android.hardware.health@2.1.xml \
    $(DEVICE_PATH)/vintf/manifest/android.hardware.keymaster@4.1-unisoc.service.xml \
    $(DEVICE_PATH)/vintf/manifest/android.hardware.power.stats@1.0-service-mock.xml \
    $(DEVICE_PATH)/vintf/manifest/android.hardware.wifi.hostapd.xml \
    $(DEVICE_PATH)/vintf/manifest/android.hardware.wifi@1.0-service.xml \
    $(DEVICE_PATH)/vintf/manifest/combinedservice.xml \
    $(DEVICE_PATH)/vintf/manifest/manifest.xml \
    $(DEVICE_PATH)/vintf/manifest/manifest_android.hardware.drm@1.3-service.clearkey.xml \
    $(DEVICE_PATH)/vintf/manifest/manifest_android.hardware.drm@1.3-service.widevine.xml \
    $(DEVICE_PATH)/vintf/manifest/manifest_dualsim.xml \
    $(DEVICE_PATH)/vintf/manifest/rebootescrow-default.xml \
    $(DEVICE_PATH)/vintf/manifest/vendor-power-default.xml \
    $(DEVICE_PATH)/vintf/manifest/vendor.sprd.hardware.boot@1.1.xml \
    $(DEVICE_PATH)/vintf/manifest/vendor.sprd.hardware.gnss@2.1-service.xml
DEVICE_MATRIX_FILE := $(DEVICE_PATH)/vintf/compatibility_matrix.xml
DEVICE_FRAMEWORK_COMPATIBILITY_MATRIX_FILE := $(DEVICE_PATH)/vintf/device_framework_matrix.xml

# SELinux (Android 11 / 30.0 vendor policy)
BOARD_VENDOR_SEPOLICY_DIRS += $(DEVICE_PATH)/sepolicy/vendor

# Wi-Fi (stock vendor libwifi-hal + built-in sprdwl_ng kernel bridge)
BOARD_WPA_SUPPLICANT_DRIVER := NL80211
WPA_SUPPLICANT_VERSION := VER_0_8_X
BOARD_HOSTAPD_DRIVER := NL80211

# Include proprietary vendor BoardConfig
-include vendor/zte/P731F21/BoardConfigVendor.mk
