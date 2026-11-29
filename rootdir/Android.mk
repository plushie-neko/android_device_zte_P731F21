#
# Copyright (C) 2026 The LineageOS Project
#
# SPDX-License-Identifier: Apache-2.0
#

LOCAL_PATH := $(call my-dir)

ifeq ($(TARGET_DEVICE),P731F21)

include $(CLEAR_VARS)
LOCAL_MODULE := P731F21_vendor_init_rc
LOCAL_MODULE_TAGS := optional
LOCAL_REQUIRED_MODULES := \
    P731F21_android.hardware.audio.service.rc \
    P731F21_android.hardware.bluetooth@1.1-service.unisoc.rc \
    P731F21_android.hardware.camera.provider@2.4-service.rc \
    P731F21_android.hardware.drm@1.3-service-lazy.clearkey.rc \
    P731F21_android.hardware.drm@1.3-service-lazy.widevine.rc \
    P731F21_android.hardware.gatekeeper@1.0-service.trusty.rc \
    P731F21_android.hardware.graphics.allocator@2.0-service.rc \
    P731F21_android.hardware.graphics.composer@2.1-service.rc \
    P731F21_android.hardware.health@2.1-service.rc \
    P731F21_android.hardware.keymaster@4.1-unisoc.service.rc \
    P731F21_android.hardware.media.omx@1.0-service.rc \
    P731F21_android.hardware.power.stats@1.0-service.rc \
    P731F21_android.hardware.sensors@1.0-service.rc \
    P731F21_android.hardware.wifi.supplicant-service.rc \
    P731F21_android.hardware.wifi@1.0-service-lazy.rc \
    P731F21_connmgr.rc \
    P731F21_cp_diskserver.rc \
    P731F21_hostapd.android.rc \
    P731F21_init.leddrv.rc \
    P731F21_init.nfc.rc \
    P731F21_init.sensor.rc \
    P731F21_modem_control.rc \
    P731F21_rebootescrow-default.rc \
    P731F21_refnotify.rc \
    P731F21_rpmbserver_androidr.rc \
    P731F21_srtd.rc \
    P731F21_storageproxyd_androidr.rc \
    P731F21_thermald.rc \
    P731F21_touchscreen_zte.rc \
    P731F21_tsupplicant.rc \
    P731F21_unisoc.rild.rc \
    P731F21_vendor-power-default.rc \
    P731F21_vendor.sprd.hardware.boot@1.1-service.rc \
    P731F21_vendor.sprd.hardware.broadcastradio@2.0-service-lazy.rc \
    P731F21_vendor.sprd.hardware.combined@1.0-service.rc \
    P731F21_vendor.sprd.hardware.connmgr@1.0-service.rc \
    P731F21_vendor.sprd.hardware.gnss@2.1-service.rc \
    P731F21_vendor.sprd.hardware.network@1.0-service.rc \
    P731F21_vendor.sprd.hardware.wcn@1.0-service.rc \
    P731F21_wcn.rc
include $(BUILD_PHONY_PACKAGE)

VBC_EQ_SYMLINK := $(TARGET_OUT_VENDOR)/firmware/vbc_eq
$(VBC_EQ_SYMLINK):
	@echo "Creating vbc_eq symlink: $@ -> /data/vendor/local/media/vbc_eq"
	@mkdir -p $(dir $@)
	@rm -rf $@
	$(hide) ln -sf /data/vendor/local/media/vbc_eq $@

ALL_DEFAULT_INSTALLED_MODULES += $(VBC_EQ_SYMLINK)

include $(CLEAR_VARS)
LOCAL_MODULE := P731F21_vbc_eq_symlink
LOCAL_MODULE_TAGS := optional
LOCAL_ADDITIONAL_DEPENDENCIES := $(VBC_EQ_SYMLINK)
include $(BUILD_PHONY_PACKAGE)

endif
