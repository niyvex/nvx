# nvx2 built-in apps from f-droid.org (2026-12-05). Unmodified, PGP-verified against the F-Droid
# release key 37D2C98789D8311948394E3E41E7044E1DBA2E89; kept with their original signatures.
#   F-Droid 2.0.3 (2000053)      GPL-3.0-or-later  https://gitlab.com/fdroid/fdroidclient
#   FREE Browser 3.6 (3600)      GPL-3.0-only      https://github.com/woheller69/browser
LOCAL_PATH := $(call my-dir)

include $(CLEAR_VARS)
LOCAL_MODULE := FDroid
LOCAL_MODULE_CLASS := APPS
LOCAL_SRC_FILES := org.fdroid.fdroid_2000053.apk
LOCAL_CERTIFICATE := PRESIGNED
LOCAL_PRODUCT_MODULE := true
LOCAL_MULTILIB := 32
LOCAL_PREBUILT_JNI_LIBS := @lib/armeabi-v7a/libandroidx.graphics.path.so
LOCAL_DEX_PREOPT := false
include $(BUILD_PREBUILT)

include $(CLEAR_VARS)
LOCAL_MODULE := FreeBrowser
LOCAL_MODULE_CLASS := APPS
LOCAL_SRC_FILES := org.woheller69.browser_3600.apk
LOCAL_CERTIFICATE := PRESIGNED
LOCAL_PRODUCT_MODULE := true
LOCAL_DEX_PREOPT := false
include $(BUILD_PREBUILT)
