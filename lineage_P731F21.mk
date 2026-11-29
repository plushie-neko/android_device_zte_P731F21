#
# Copyright (C) 2026 The LineageOS Project
#
# SPDX-License-Identifier: Apache-2.0
#

# Boot animation resolution matching native 480x960 panel
TARGET_SCREEN_WIDTH := 480
TARGET_SCREEN_HEIGHT := 960

# Use device custom offline charger resources with numeric battery percentage display
WITH_LINEAGE_CHARGER := false

# Inherit from those products. Most specific first.
$(call inherit-product, $(SRC_TARGET_DIR)/product/full_base_telephony.mk)
$(call inherit-product, $(SRC_TARGET_DIR)/product/go_defaults_common.mk)

# Inherit some common LineageOS Go stuff.
$(call inherit-product, vendor/lineage/config/common_mini_go_phone.mk)

# Include LineageOS Recorder alongside Go mini suite
PRODUCT_PACKAGES += \
    Recorder

# Inherit from P731F21 device
$(call inherit-product, device/zte/P731F21/device.mk)

# Device identifier. This must come after all inclusions.
PRODUCT_NAME := lineage_P731F21
PRODUCT_DEVICE := P731F21
PRODUCT_MANUFACTURER := ZTE
PRODUCT_BRAND := ZTE
PRODUCT_MODEL := ZTE Blade L9

PRODUCT_GMS_CLIENTID_BASE := android-zte

PRODUCT_BUILD_PROP_OVERRIDES += \
    PRIVATE_BUILD_DESC="P731F21_1-user 11 RP1A.201005.001 20230620.014329 release-keys" \
    PRODUCT_NAME=P731F21_1

BUILD_FINGERPRINT := ZTE/P731F21_1/P731F21:11/RP1A.201005.001/20230620.014329:user/release-keys
