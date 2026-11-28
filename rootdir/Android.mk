#
# Copyright (C) 2026 The LineageOS Project
#
# SPDX-License-Identifier: Apache-2.0
#

LOCAL_PATH := $(call my-dir)

include $(CLEAR_VARS)
LOCAL_MODULE := P731F21_vbc_eq_symlink
LOCAL_MODULE_CLASS := FAKE
LOCAL_MODULE_TAGS := optional
LOCAL_VENDOR_MODULE := true
LOCAL_POST_INSTALL_CMD := mkdir -p $(TARGET_OUT_VENDOR)/firmware && ln -sf /data/vendor/local/media/vbc_eq $(TARGET_OUT_VENDOR)/firmware/vbc_eq
include $(BUILD_SYSTEM)/base_rules.mk
