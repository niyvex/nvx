# Minimal Android 10 Go product for Willow (1 GiB RAM: go_defaults.mk, not _512).
$(call inherit-product, $(SRC_TARGET_DIR)/product/core_minimal.mk)
$(call inherit-product, $(SRC_TARGET_DIR)/product/go_defaults.mk)
# Step 3: languages_default.mk removed; keep only PRODUCT_LOCALES := tr_TR en_US below.
# Fonts (zygote preload of android.graphics.Typeface needs them; core_minimal has none)
$(call inherit-product-if-exists, frameworks/base/data/fonts/fonts.mk)
$(call inherit-product-if-exists, external/roboto-fonts/fonts.mk)
# Step 3: Willow font list omits NotoSansCJK-Regular.ttc & NotoSerifCJK-Regular.ttc (~43 MiB)
$(call inherit-product, device/nvx/willow/fonts_willow.mk)

PRODUCT_NAME := fatihVE_mehmet
PRODUCT_DEVICE := willow
# P2-R7: stock identity strings (stock build.prop: GeneralMobile / e-tab4 / GENERAL MOBILE)
PRODUCT_BRAND := GeneralMobile
PRODUCT_MODEL := e-tab4
PRODUCT_MANUFACTURER := GENERAL MOBILE
# P2-R8: Turkish first (default locale tr-TR); own values come before inherited ones
PRODUCT_LOCALES := tr_TR en_US
PRODUCT_CHARACTERISTICS := tablet
PRODUCT_SHIPPING_API_LEVEL := 29
PRODUCT_AAPT_CONFIG := normal large xlarge mdpi
PRODUCT_AAPT_PREF_CONFIG := mdpi

PRODUCT_PROPERTY_OVERRIDES += \
    ro.sf.lcd_density=160 \
    ro.lmk.use_psi=true \
    ro.config.per_app_memcg=true \
    ro.logd.size=1M

# SEC-USER: release (user) build: ADB stays on (2026-12-10, risks in README) but
# asks for RSA approval and has no root (ro.debuggable=0 / ro.secure=1 from the build system).
ifeq ($(TARGET_BUILD_VARIANT),user)
PRODUCT_PROPERTY_OVERRIDES += \
    persist.sys.usb.config=adb \
    ro.adb.secure=1
else
PRODUCT_PROPERTY_OVERRIDES += \
    persist.sys.usb.config=adb \
    ro.adb.secure=0
endif

# SEC-USER: platform props that init.mehmet.rc used to set; vendor_init may not set them
# under enforcing SELinux. Build-time props are loaded by init itself.
PRODUCT_PROPERTY_OVERRIDES += \
    sys.usb.controller=12480000.usb \
    wifi.interface=wlan0 \
    wifi.direct.interface=p2p-dev-wlan0 \
    ro.surface_flinger.default_composition_pixel_format=5

# C5b: no sdcardfs in the 7.1 kernel; the sdcard service picks esdfs when the
# device says sdcardfs is off and /proc/filesystems lists esdfs (sdcard.cpp).
PRODUCT_PROPERTY_OVERRIDES += \
    ro.sys.sdcardfs=false

PRODUCT_PACKAGES += \
    android.hardware.keymaster@3.0-impl \
    android.hardware.keymaster@3.0-service \
    android.hardware.health@2.0-service \
    power.default \
    android.hardware.power@1.0-impl \
    android.hardware.power@1.0-service \
    android.hardware.configstore@1.1-service \
    android.hidl.allocator@1.0-service

# nvx0.9.8 (run9): SystemUI blurs media artwork with RenderScript; core_minimal
# does not ship the JNI part, so playing media crashed SystemUI.
PRODUCT_PACKAGES += librs_jni

# nvx0.9.13 (run14): Gallery/Camera ask for the camera count at boot; without
# cameraserver the call waits forever (ANR). With no camera HAL it reports 0.
PRODUCT_PACKAGES += cameraserver
# nvx0.9.19: AS0260 camera (V4L2 HAL patched for multi-planar FIMC + legacy provider)
PRODUCT_PACKAGES += camera.v4l2 \
    android.hardware.camera.provider@2.4-impl \
    android.hardware.camera.provider@2.4-service
PRODUCT_PROPERTY_OVERRIDES += ro.hardware.camera=v4l2
PRODUCT_COPY_FILES += \
    frameworks/native/data/etc/android.hardware.camera.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.hardware.camera.xml \
    device/nvx/willow/media_profiles_V1_0.xml:$(TARGET_COPY_OUT_VENDOR)/etc/media_profiles_V1_0.xml
# nvx0.9.13: H.264 on the MFC (OMX.exynos.h264.decoder, loaded by SoftOMXPlugin)
PRODUCT_PACKAGES += libstagefright_soft_mfch264dec

# Graphics (C4). Same composition path as the r47 Cuttlefish reference:
# gralloc0 minigbm + drm_hwcomposer (minigbm platform) behind the HIDL passthrough HALs.
# GLES backend is chosen per hardware in init.<hw>.rc (QEMU: SwiftShader; board: Mesa Lima, C5).
PRODUCT_PACKAGES += \
    gralloc.minigbm \
    hwcomposer.drm_minigbm \
    android.hardware.graphics.mapper@2.0-impl-2.1 \
    android.hardware.graphics.allocator@2.0-impl \
    android.hardware.graphics.allocator@2.0-service \
    android.hardware.graphics.composer@2.1-impl \
    android.hardware.graphics.composer@2.1-service \
    libEGL_swiftshader \
    libGLESv1_CM_swiftshader \
    libGLESv2_swiftshader

# Audio (C4): audioserver aborts without a policy config. Stub-quality default HAL,
# same file set as the r47 Cuttlefish reference (no real sound device in QEMU).
PRODUCT_PACKAGES += \
    audio.primary.default \
    audio.r_submix.default \
    audio.a2dp.default \
    android.hardware.audio@5.0-impl \
    android.hardware.audio.effect@5.0-impl \
    android.hardware.audio@2.0-service
AUDIO_CFG := frameworks/av/services/audiopolicy/config
PRODUCT_COPY_FILES += \
    device/nvx/willow/audio/audio_policy_configuration.xml:$(TARGET_COPY_OUT_VENDOR)/etc/audio_policy_configuration.xml \
    $(AUDIO_CFG)/a2dp_audio_policy_configuration.xml:$(TARGET_COPY_OUT_VENDOR)/etc/a2dp_audio_policy_configuration.xml \
    device/nvx/willow/audio/primary_audio_policy_configuration.xml:$(TARGET_COPY_OUT_VENDOR)/etc/primary_audio_policy_configuration.xml \
    $(AUDIO_CFG)/r_submix_audio_policy_configuration.xml:$(TARGET_COPY_OUT_VENDOR)/etc/r_submix_audio_policy_configuration.xml \
    $(AUDIO_CFG)/audio_policy_volumes.xml:$(TARGET_COPY_OUT_VENDOR)/etc/audio_policy_volumes.xml \
    $(AUDIO_CFG)/default_volume_tables.xml:$(TARGET_COPY_OUT_VENDOR)/etc/default_volume_tables.xml \
    $(AUDIO_CFG)/surround_sound_configuration_5_0.xml:$(TARGET_COPY_OUT_VENDOR)/etc/surround_sound_configuration_5_0.xml
# Q default engine: explicit config (the legacy fallback leaves volume groups empty -> SIGSEGV)
AUDIO_ENG := frameworks/av/services/audiopolicy/enginedefault/config/example/phone
PRODUCT_COPY_FILES += \
    $(AUDIO_ENG)/audio_policy_engine_configuration.xml:$(TARGET_COPY_OUT_VENDOR)/etc/audio_policy_engine_configuration.xml \
    $(AUDIO_ENG)/audio_policy_engine_product_strategies.xml:$(TARGET_COPY_OUT_VENDOR)/etc/audio_policy_engine_product_strategies.xml \
    $(AUDIO_ENG)/audio_policy_engine_stream_volumes.xml:$(TARGET_COPY_OUT_VENDOR)/etc/audio_policy_engine_stream_volumes.xml \
    $(AUDIO_ENG)/audio_policy_engine_default_stream_volumes.xml:$(TARGET_COPY_OUT_VENDOR)/etc/audio_policy_engine_default_stream_volumes.xml

# UI (C4): Go launcher and SystemUI
# Settings: its direct-boot-aware FallbackHome is the only HOME before user 0 unlocks
# (without it the user stays BOOTING and sys.boot_completed never comes).
# Provision marks the device provisioned on first boot.
PRODUCT_PACKAGES += \
    SystemUI \
    Launcher3QuickStepGo \
    Settings \
    Provision

# C5 board (mehmet) stack. Built on the host; Lima and the board HALs are UNKNOWN until A10-BOOT.
# Graphics: Mesa 27 Lima prebuilts (NDK r27d) + minigbm exynos gralloc; drm_hwcomposer as above.
PRODUCT_PACKAGES += \
    libEGL_mesa \
    libGLESv1_CM_mesa \
    libGLESv2_mesa \
    libgallium_dri \
    gralloc.minigbm_exynos
# Audio: WM8985 primary HAL (tinyalsa, 48 kHz)
PRODUCT_PACKAGES += \
    audio.primary.mehmet \
    tinymix \
    tinyplay
# Wi-Fi (brcmfmac) and Bluetooth (BCM4334 over hci_uart, btlinux)
PRODUCT_PACKAGES += \
    wpa_supplicant \
    hostapd \
    android.hardware.bluetooth@1.0-service.btlinux \
    Bluetooth
PRODUCT_PROPERTY_OVERRIDES += \
    wifi.interface=wlan0

DEVICE_PACKAGE_OVERLAYS += device/nvx/willow/overlay
LOCAL_DEV := device/nvx/willow
PRODUCT_COPY_FILES += \
    $(LOCAL_DEV)/init.willow.wifi.sh:$(TARGET_COPY_OUT_VENDOR)/bin/init.willow.wifi.sh \
    $(LOCAL_DEV)/init.willow.bt.sh:$(TARGET_COPY_OUT_VENDOR)/bin/init.willow.bt.sh \
    $(LOCAL_DEV)/wifi/wpa_supplicant.conf:$(TARGET_COPY_OUT_VENDOR)/etc/wifi/wpa_supplicant.conf \
    $(LOCAL_DEV)/wifi/wpa_supplicant_overlay.conf:$(TARGET_COPY_OUT_VENDOR)/etc/wifi/wpa_supplicant_overlay.conf \
    $(LOCAL_DEV)/idc/Atmel_maXTouch_Touchscreen.idc:$(TARGET_COPY_OUT_VENDOR)/usr/idc/Atmel_maXTouch_Touchscreen.idc \
    frameworks/native/data/etc/android.hardware.wifi.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.hardware.wifi.xml \
    frameworks/native/data/etc/android.hardware.bluetooth.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.hardware.bluetooth.xml \
    frameworks/native/data/etc/android.hardware.bluetooth_le.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.hardware.bluetooth_le.xml \
    frameworks/native/data/etc/android.hardware.usb.host.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.hardware.usb.host.xml \
    frameworks/native/data/etc/android.hardware.touchscreen.multitouch.jazzhand.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.hardware.touchscreen.multitouch.jazzhand.xml
PRODUCT_COPY_FILES += \
    $(LOCAL_DEV)/fstab.mehmet:$(TARGET_COPY_OUT_RAMDISK)/fstab.mehmet \
    $(LOCAL_DEV)/fstab.mehmet:$(TARGET_COPY_OUT_VENDOR)/etc/fstab.mehmet \
    $(LOCAL_DEV)/init.mehmet.rc:$(TARGET_COPY_OUT_VENDOR)/etc/init/hw/init.mehmet.rc \
    $(LOCAL_DEV)/fstab.navqemu:$(TARGET_COPY_OUT_RAMDISK)/fstab.navqemu \
    $(LOCAL_DEV)/fstab.navqemu:$(TARGET_COPY_OUT_VENDOR)/etc/fstab.navqemu \
    $(LOCAL_DEV)/init.navqemu.rc:$(TARGET_COPY_OUT_VENDOR)/etc/init/hw/init.navqemu.rc \
    $(LOCAL_DEV)/init.willow.common.rc:$(TARGET_COPY_OUT_VENDOR)/etc/init/hw/init.willow.common.rc \
    $(LOCAL_DEV)/ueventd.rc:$(TARGET_COPY_OUT_VENDOR)/ueventd.rc

# P2-R8: on-screen keyboard (AOSP LatinIME with Turkish Q and F layouts, overlay patch 0009)
PRODUCT_PACKAGES += \
    LatinIME

# P2-R4: FCM level 4 requires gatekeeper@1.0 (missing HAL -> "Vendor interface is incompatible").
# Software gatekeeper (goldfish SoftGateKeeper copy, in-memory, not hardware-backed).
PRODUCT_PACKAGES += \
    gatekeeper.default \
    android.hardware.gatekeeper@1.0-impl \
    android.hardware.gatekeeper@1.0-service

# nvx2: built-in light apps (2026-12-05). AOSP sources (Apache-2.0); ExactCalculator from
# platform/packages/apps/ExactCalculator android-9.0.0_r61 in the overlay. Camera2 has no camera driver yet.
PRODUCT_PACKAGES += \
    DocumentsUI \
    DeskClock \
    ExactCalculator \
    Camera2 \
    Music \
    Gallery2 \
    FreeBrowser \
    FDroid

# run4 (nvx3): key layouts and character maps (Generic.kl volume keys, Virtual.kcm for IME digit key events),
# software codec list (WebView crash), navigation bar overlay (config.xml).
$(call inherit-product-if-exists, frameworks/base/data/keyboards/keyboards.mk)
PRODUCT_COPY_FILES += \
    device/nvx/willow/media/media_codecs.xml:$(TARGET_COPY_OUT_VENDOR)/etc/media_codecs.xml \
    frameworks/av/media/libstagefright/data/media_codecs_google_audio.xml:$(TARGET_COPY_OUT_VENDOR)/etc/media_codecs_google_audio.xml \
    frameworks/av/media/libstagefright/data/media_codecs_google_telephony.xml:$(TARGET_COPY_OUT_VENDOR)/etc/media_codecs_google_telephony.xml \
    frameworks/av/media/libstagefright/data/media_codecs_google_video.xml:$(TARGET_COPY_OUT_VENDOR)/etc/media_codecs_google_video.xml

# run5 (nvx0.9.4): Go sound set and defaults (alarms had no sound); Launcher3QuickStepGo above gives the
# recents screen that config_recentsComponentName expects.
$(call inherit-product-if-exists, frameworks/base/data/sounds/AudioPackageGo.mk)
PRODUCT_PRODUCT_PROPERTIES += \
    ro.config.ringtone=Themos.ogg \
    ro.config.notification_sound=pixiedust.ogg \
    ro.config.alarm_alert=Alarm_Classic.ogg

# run5 (): extra AOSP sounds on top of the Go set, ~1.4 MB
PRODUCT_COPY_FILES += \
    frameworks/base/data/sounds/alarms/ogg/Cesium.ogg:$(TARGET_COPY_OUT_PRODUCT)/media/audio/alarms/Cesium.ogg \
    frameworks/base/data/sounds/alarms/ogg/Departure.ogg:$(TARGET_COPY_OUT_PRODUCT)/media/audio/alarms/Departure.ogg \
    frameworks/base/data/sounds/alarms/ogg/Osmium.ogg:$(TARGET_COPY_OUT_PRODUCT)/media/audio/alarms/Osmium.ogg \
    frameworks/base/data/sounds/alarms/ogg/Scandium.ogg:$(TARGET_COPY_OUT_PRODUCT)/media/audio/alarms/Scandium.ogg \
    frameworks/base/data/sounds/alarms/ogg/Timing.ogg:$(TARGET_COPY_OUT_PRODUCT)/media/audio/alarms/Timing.ogg \
    frameworks/base/data/sounds/alarms/ogg/Analysis.ogg:$(TARGET_COPY_OUT_PRODUCT)/media/audio/alarms/Analysis.ogg \
    frameworks/base/data/sounds/alarms/ogg/Barium.ogg:$(TARGET_COPY_OUT_PRODUCT)/media/audio/alarms/Barium.ogg \
    frameworks/base/data/sounds/alarms/ogg/Copernicium.ogg:$(TARGET_COPY_OUT_PRODUCT)/media/audio/alarms/Copernicium.ogg \
    frameworks/base/data/sounds/alarms/ogg/Carbon.ogg:$(TARGET_COPY_OUT_PRODUCT)/media/audio/alarms/Carbon.ogg \
    frameworks/base/data/sounds/alarms/ogg/Krypton.ogg:$(TARGET_COPY_OUT_PRODUCT)/media/audio/alarms/Krypton.ogg \
    frameworks/base/data/sounds/alarms/ogg/FireDrill.ogg:$(TARGET_COPY_OUT_PRODUCT)/media/audio/alarms/FireDrill.ogg \
    frameworks/base/data/sounds/alarms/ogg/Neon.ogg:$(TARGET_COPY_OUT_PRODUCT)/media/audio/alarms/Neon.ogg \
    frameworks/base/data/sounds/ringtones/ogg/Carina.ogg:$(TARGET_COPY_OUT_PRODUCT)/media/audio/ringtones/Carina.ogg \
    frameworks/base/data/sounds/ringtones/ogg/Pyxis.ogg:$(TARGET_COPY_OUT_PRODUCT)/media/audio/ringtones/Pyxis.ogg \
    frameworks/base/data/sounds/ringtones/ogg/Aquila.ogg:$(TARGET_COPY_OUT_PRODUCT)/media/audio/ringtones/Aquila.ogg \
    frameworks/base/data/sounds/ringtones/ogg/Andromeda.ogg:$(TARGET_COPY_OUT_PRODUCT)/media/audio/ringtones/Andromeda.ogg \
    frameworks/base/data/sounds/ringtones/ogg/Orion.ogg:$(TARGET_COPY_OUT_PRODUCT)/media/audio/ringtones/Orion.ogg \
    frameworks/base/data/sounds/ringtones/ogg/Rigel.ogg:$(TARGET_COPY_OUT_PRODUCT)/media/audio/ringtones/Rigel.ogg \
    frameworks/base/data/sounds/ringtones/ogg/Pegasus.ogg:$(TARGET_COPY_OUT_PRODUCT)/media/audio/ringtones/Pegasus.ogg \
    frameworks/base/data/sounds/ringtones/ogg/Luna.ogg:$(TARGET_COPY_OUT_PRODUCT)/media/audio/ringtones/Luna.ogg \
    frameworks/base/data/sounds/notifications/ogg/Arcturus.ogg:$(TARGET_COPY_OUT_PRODUCT)/media/audio/notifications/Arcturus.ogg \
    frameworks/base/data/sounds/notifications/ogg/Adara.ogg:$(TARGET_COPY_OUT_PRODUCT)/media/audio/notifications/Adara.ogg \
    frameworks/base/data/sounds/notifications/ogg/Capella.ogg:$(TARGET_COPY_OUT_PRODUCT)/media/audio/notifications/Capella.ogg \
    frameworks/base/data/sounds/notifications/ogg/Polaris.ogg:$(TARGET_COPY_OUT_PRODUCT)/media/audio/notifications/Polaris.ogg \
    frameworks/base/data/sounds/notifications/ogg/Europa.ogg:$(TARGET_COPY_OUT_PRODUCT)/media/audio/notifications/Europa.ogg \
    frameworks/base/data/sounds/notifications/ogg/Ceres.ogg:$(TARGET_COPY_OUT_PRODUCT)/media/audio/notifications/Ceres.ogg

# nvx0.9.4 QEMU: once the codec list worked, system_server crashed in C2AllocatorIon (this kernel has no ION).
# Use the OMX software codecs only.
PRODUCT_PROPERTY_OVERRIDES += \
    debug.stagefright.ccodec=0 \
    debug.stagefright.omx_default_rank=0

# run6 (): volumes start at about 80 %
# 2026-12-08 PARLAKLIK: audio policy gives music 25 steps (not 15), so 12 was 48 %.
# Pin 25 steps, first-boot default 20 = 80 %. Saved user volume is never overridden.
PRODUCT_PROPERTY_OVERRIDES += \
    ro.config.media_vol_steps=25 \
    ro.config.media_vol_default=20 \
    ro.config.alarm_vol_steps=10 \
    ro.config.alarm_vol_default=8 \
    ro.config.system_vol_default=6

# 2026-12-08 PARLAKLIK: brightness slider had no effect (no light HAL).
# Legacy lights.mehmet (0-255 -> pwm-backlight 0..max_brightness) + default light@2.0.
PRODUCT_PACKAGES += \
    lights.mehmet \
    android.hardware.light@2.0-impl \
    android.hardware.light@2.0-service

# nvx0.9.27: sensors (accelerometer + light, IIO sysfs) -> auto-rotate, auto-brightness
PRODUCT_PACKAGES += \
    sensors.mehmet \
    android.hardware.sensors@1.0-impl \
    android.hardware.sensors@1.0-service
ifeq ($(WILLOW_QEMU_POLICY),true)
PRODUCT_PACKAGES += sensors.navqemu
endif
PRODUCT_COPY_FILES += \
    frameworks/native/data/etc/android.hardware.sensor.accelerometer.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.hardware.sensor.accelerometer.xml \
    frameworks/native/data/etc/android.hardware.sensor.light.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.hardware.sensor.light.xml

# nvx0.9.23: Files app shows "Internal storage" (DocumentsUI needs this provider)
PRODUCT_PACKAGES += ExternalStorageProvider


# nvx1.1: go_handheld_core_hardware.xml has no android.software.app_widgets, so SystemServer never
# starts AppWidgetService and apps that use AppWidgetManager without a null check crash (Facebook Lite).
PRODUCT_COPY_FILES += \
    frameworks/native/data/etc/android.software.app_widgets.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.software.app_widgets.xml
