TARGET_ARCH := arm
TARGET_ARCH_VARIANT := armv7-a-neon
TARGET_CPU_ABI := armeabi-v7a
TARGET_CPU_ABI2 := armeabi
TARGET_CPU_VARIANT := cortex-a7
TARGET_BOARD_PLATFORM := mt6592

include device/general_mobile/etab5/options.mk
include device/mainline/common/BoardConfigMainlineCommon.mk

# Cekirdek: etab5-kernel/cikti-android ciktisi (zImage + dtb)
TARGET_KERNEL_ARCH := arm
TARGET_FORCE_PREBUILT_KERNEL := true
ETAB5_MODULES := drm drm_shmem_helper gpu-sched drm_kms_helper drm_client_lib drm_dma_helper lima mt6592-lkdrm \
    snd-timer snd-pcm snd-mt6592-audio cfg80211 btif mtk_stp_wmt_soc wlan_gen2 mtk_stp_bt_soc \
    mc videodev videobuf2-common videobuf2-memops videobuf2-v4l2 videobuf2-dma-contig mt6592-cam
BOARD_VENDOR_KERNEL_MODULES := $(addprefix device/general_mobile/etab5/prebuilt/,$(addsuffix .ko,$(ETAB5_MODULES)))
BOARD_VENDOR_KERNEL_MODULES_LOAD := $(addsuffix .ko,$(ETAB5_MODULES))

# Mali-450
BOARD_MESA3D_GALLIUM_DRIVERS += lima

BOARD_KERNEL_CMDLINE := $(MAINLINE_COMMON_ANDROIDBOOT_PARAMS) $(MAINLINE_COMMON_KERNEL_PARAMS) \
    androidboot.hardware=etab5

# Bolumler: stok MBR/EBR duzeni (system=p5, cache=p6, userdata=p7). Dinamik bolum yok.
BOARD_BOOTIMAGE_PARTITION_SIZE := 33554432
BOARD_SYSTEMIMAGE_PARTITION_SIZE := 1073741824
BOARD_SYSTEMIMAGE_FILE_SYSTEM_TYPE := erofs
BOARD_VENDORIMAGE_PARTITION_SIZE := 536870912
BOARD_VENDORIMAGE_FILE_SYSTEM_TYPE := erofs
TARGET_COPY_OUT_VENDOR := vendor
TARGET_USERIMAGES_USE_EXT4 := true
TARGET_USERIMAGES_USE_F2FS := true
BOARD_RAMDISK_USE_LZ4 := true
TARGET_NO_RECOVERY := true
TARGET_RECOVERY_FSTAB := device/general_mobile/etab5/fstab/fstab.etab5

DEVICE_MANIFEST_FILE := device/general_mobile/etab5/manifest.xml

# meson + mako proje klasorundeki ayri Python ortaminda
MESA3D_EXTRA_PATH := $(HOME)/mesa-venv/bin:  # python venv: meson, mako, pyyaml, ninja

# SELinux
BOARD_VENDOR_SEPOLICY_DIRS += device/general_mobile/etab5/sepolicy
SYSTEM_EXT_PRIVATE_SEPOLICY_DIRS += device/general_mobile/etab5/sepolicy_private
