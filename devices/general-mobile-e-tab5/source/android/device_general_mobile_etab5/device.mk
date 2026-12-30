ETAB5_PATH := device/general_mobile/etab5

include device/general_mobile/etab5/options.mk
TARGET_PREBUILT_KERNEL := $(ETAB5_PATH)/prebuilt/kernel
TARGET_KERNEL_MIXED_MODE := false
# Lineage cekirdegi kendisi kopyalar (cift kural olmasin)
SUPPORTS_INLINE_KERNEL_BUILDING := true

$(call inherit-product, device/mainline/common/mainline_common.mk)
$(call inherit-product, $(SRC_TARGET_DIR)/product/emulated_storage.mk)
$(call inherit-product, frameworks/native/build/phone-xhdpi-2048-dalvik-heap.mk)

PRODUCT_SHIPPING_API_LEVEL := 33
PRODUCT_OTA_ENFORCE_VINTF_KERNEL_REQUIREMENTS := false
PRODUCT_USE_DYNAMIC_PARTITIONS := false

PRODUCT_CHARACTERISTICS := tablet
PRODUCT_AAPT_CONFIG := xlarge
PRODUCT_AAPT_PREF_CONFIG := hdpi
TARGET_SCREEN_WIDTH := 1200
TARGET_SCREEN_HEIGHT := 1920
DEVICE_PACKAGE_OVERLAYS += $(ETAB5_PATH)/overlay

PRODUCT_VENDOR_PROPERTIES += ro.sf.lcd_density=280
# Bos kalirsa Play Store cihazi "OpenGL yok" sayar; Chrome, YouTube, Haritalar "uyumlu degil" gorunur. lima gercekte GLES 2.0
PRODUCT_VENDOR_PROPERTIES += ro.opengles.version=131072
# Acilista 8 cekirdekli Cortex-A7 icin dex2oat is parcacigi sayisi
PRODUCT_SYSTEM_DEFAULT_PROPERTIES += dalvik.vm.boot-dex2oat-threads=8

# LiteGapps'in izin listesinde eksik satir; yoksa Google uygulamalari kurulunca acilis dongusu olur
PRODUCT_COPY_FILES += $(ETAB5_PATH)/permissions/privapp-gms-ek.xml:$(TARGET_COPY_OUT_PRODUCT)/etc/permissions/privapp-gms-ek.xml

PRODUCT_PACKAGES += \
    vndservicemanager \
    fstab.etab5 \
    fstab.etab5.ramdisk \
    fstab.nbd \
    fstab.nbd.ramdisk \
    init.etab5.rc \
    etab5_log \
    etab5_memfd.rc

PRODUCT_COPY_FILES += \
    $(call find-copy-subdir-files,*,$(ETAB5_PATH)/firmware,$(TARGET_COPY_OUT_VENDOR)/firmware) \
    $(ETAB5_PATH)/wifi/wpa_supplicant.conf:$(TARGET_COPY_OUT_VENDOR)/etc/wifi/wpa_supplicant.conf \
    $(ETAB5_PATH)/wifi/wpa_supplicant_overlay.conf:$(TARGET_COPY_OUT_VENDOR)/etc/wifi/wpa_supplicant_overlay.conf \
    $(ETAB5_PATH)/firmware/mediatek/mt6592/WMT_SOC.cfg:$(TARGET_COPY_OUT_VENDOR)/firmware/WMT_SOC.cfg \
    frameworks/native/data/etc/android.hardware.touchscreen.multitouch.jazzhand.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.hardware.touchscreen.multitouch.jazzhand.xml

PRODUCT_SOONG_NAMESPACES += $(ETAB5_PATH) kernel/mainline/configs

# Goruntu denetleyicisi yalniz bitisik bellek okur: tamponlar ekran dugumunden (kmsro) ayrilir
PRODUCT_VENDOR_PROPERTIES += \
    vendor.gralloc.gbm.device=/dev/dri/card1 \
    ro.surface_flinger.max_frame_buffer_acquired_buffers=3

# Sarj ekrani: bicim yazilmazsa minui 16 bitlik tampon acip 32 bitlik yazar ve coker (XRGB8888)
PRODUCT_VENDOR_PROPERTIES += \
    ro.minui.pixel_format=BGRX_8888

PRODUCT_PRODUCT_PROPERTIES += \
    persist.sys.timezone=Europe/Istanbul

# Bluetooth: tanimlanmayan profil kapali kalir. Telefon (SMS/arama kaydi) profilleri yok
PRODUCT_PRODUCT_PROPERTIES += \
    bluetooth.profile.a2dp.source.enabled=true \
    bluetooth.profile.avrcp.target.enabled=true \
    bluetooth.profile.gatt.enabled=true \
    bluetooth.profile.hfp.ag.enabled=true \
    bluetooth.profile.hid.device.enabled=true \
    bluetooth.profile.hid.host.enabled=true \
    bluetooth.profile.opp.enabled=true \
    bluetooth.profile.pan.nap.enabled=true \
    bluetooth.profile.pan.panu.enabled=true \
    persist.bluetooth.no_controller_flush=true \
    persist.bluetooth.a2dp_sbc.busy_frames=13

# Muzikte yalniz SBC ("HD ses" hep kapali): busy_frames yalniz SBC'de calisir, AAC tek antende kesiliyor.
# Oncelik yetmez: kulaklik kendisi baglaninca bicimi o secer, bu yuzden digerleri hic sunulmaz (-1).
PRODUCT_PRODUCT_PROPERTIES += \
    bluetooth.a2dp.source.aac_priority.config=-1 \
    bluetooth.a2dp.source.aptx_priority.config=-1 \
    bluetooth.a2dp.source.aptx_hd_priority.config=-1 \
    bluetooth.a2dp.source.ldac_priority.config=-1

# Ses: cuttlefish ayarlarinin aynisi, yalniz kayit hizlari bu donanima gore (TARGET_AUDIO_POLICY := etab5)
PRODUCT_COPY_FILES += \
    device/google/cuttlefish/shared/config/audio/policy/audio_policy_configuration.xml:$(TARGET_COPY_OUT_VENDOR)/etc/audio_policy_configuration.xml \
    $(ETAB5_PATH)/audio/primary_audio_policy_configuration.xml:$(TARGET_COPY_OUT_VENDOR)/etc/primary_audio_policy_configuration.xml \
    frameworks/av/services/audiopolicy/config/audio_policy_volumes.xml:$(TARGET_COPY_OUT_VENDOR)/etc/audio_policy_volumes.xml \
    frameworks/av/services/audiopolicy/config/bluetooth_audio_policy_configuration_7_0.xml:$(TARGET_COPY_OUT_VENDOR)/etc/bluetooth_audio_policy_configuration_7_0.xml \
    frameworks/av/services/audiopolicy/config/bluetooth_with_le_audio_policy_configuration_7_0.xml:$(TARGET_COPY_OUT_VENDOR)/etc/bluetooth_with_le_audio_policy_configuration_7_0.xml \
    frameworks/av/services/audiopolicy/config/default_volume_tables.xml:$(TARGET_COPY_OUT_VENDOR)/etc/default_volume_tables.xml \
    frameworks/av/services/audiopolicy/config/r_submix_audio_policy_configuration.xml:$(TARGET_COPY_OUT_VENDOR)/etc/r_submix_audio_policy_configuration.xml

# Ses HAL: emulatore ozgu parca atlamayi kapat (yama 0006)
PRODUCT_VENDOR_PROPERTIES += \
    persist.vendor.audio.primary.latency_ms=20 \
    ro.vendor.audio.tinyalsa.capture_gain_db=34 \
    ro.vendor.audio.tinyalsa.real_device=true

# media.extractor: memfd icin ek seccomp izni (media.swcodec icin: yama 0010)
PRODUCT_COPY_FILES += \
    $(ETAB5_PATH)/seccomp/mediaextractor.policy:$(TARGET_COPY_OUT_VENDOR)/etc/seccomp_policy/mediaextractor.policy \
    $(ETAB5_PATH)/media/media_codecs_c2.xml:$(TARGET_COPY_OUT_VENDOR)/etc/media_codecs_c2.xml

# Ivmeolcer (BMA255); pusula yok, donanim listesinden cikar
PRODUCT_PACKAGES += android.hardware.sensors-service.etab5
PRODUCT_COPY_FILES += $(ETAB5_PATH)/permissions/olmayan-donanim.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/olmayan-donanim.xml

# LineageOS ses kaydedici ve muzik calar (tam uygulama takimi alinmiyor)
PRODUCT_PACKAGES += Recorder Twelve

# Kamera HAL ve Aperture
PRODUCT_PACKAGES += \
    android.hardware.camera.provider-service.etab5 \
    Aperture
PRODUCT_COPY_FILES += \
    $(ETAB5_PATH)/kamera/android.hardware.camera.autofocus.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.hardware.camera.autofocus.xml \
    $(ETAB5_PATH)/kamera/android.hardware.camera.front.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.hardware.camera.front.xml \
    $(ETAB5_PATH)/kamera/media_profiles_V1_0.xml:$(TARGET_COPY_OUT_VENDOR)/etc/media_profiles_V1_0.xml

# MT6592 MUSB UVC web kamerasi desteklemez; bosuna uyanip ANR vermesini onle
PRODUCT_COPY_FILES += $(ETAB5_PATH)/permissions/etab5-component-overrides.xml:$(TARGET_COPY_OUT_PRODUCT)/etc/sysconfig/etab5-component-overrides.xml

# Son kullanici icin ekran kilidi acikken varsayilan USB dosya aktarimi (MTP)
PRODUCT_PRODUCT_PROPERTIES += \
    persist.sys.usb.default_unlocked_functions=mtp

# 5 GHz Wi-Fi destegi (BT tek anten cakismasini azaltmak icin Android 5 GHz'i tercih etsin)
PRODUCT_PACKAGES += Etab5WifiOverlay
