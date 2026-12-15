# nvx Willow (General Mobile E-Tab 4, Exynos4412) - Android 10 Go, ARMv7.
# Kernel is built outside AOSP (build/A10-KERNEL); no kernel or bootloader here.
TARGET_ARCH := arm
TARGET_ARCH_VARIANT := armv7-a-neon
TARGET_CPU_VARIANT := cortex-a9
TARGET_CPU_ABI := armeabi-v7a
TARGET_CPU_ABI2 := armeabi
TARGET_USES_64_BIT_BINDER := true
TARGET_BOARD_PLATFORM := exynos4
TARGET_BOOTLOADER_BOARD_NAME := willow

TARGET_NO_KERNEL := true
TARGET_NO_BOOTLOADER := true
TARGET_NO_RECOVERY := true
BOARD_KERNEL_PAGESIZE := 2048

# Layout: ramdisk + two-stage init, no vendor/product partition, no A/B,
# no dynamic partitions, no AVB/verity in the first phase.
TARGET_USERIMAGES_USE_EXT4 := true
TARGET_USERIMAGES_SPARSE_EXT_DISABLED := true
BOARD_SYSTEMIMAGE_FILE_SYSTEM_TYPE := ext4
# p9 on the board (knowledge/HARDWARE.md)
BOARD_SYSTEMIMAGE_PARTITION_SIZE := 733970432
# QEMU test value; the board p10 is 14453538816 B
BOARD_USERDATAIMAGE_PARTITION_SIZE := 1073741824
BOARD_FLASH_BLOCK_SIZE := 4096
TARGET_COPY_OUT_PRODUCT := system/product
TARGET_COPY_OUT_PRODUCT_SERVICES := system/product_services
TARGET_FLATTEN_APEX := true
BOARD_VNDK_VERSION := current

DEVICE_MANIFEST_FILE := device/nvx/willow/manifest.xml
BOARD_SEPOLICY_DIRS += device/nvx/willow/sepolicy

USE_XML_AUDIO_POLICY_CONF := 1
BOARD_USES_GENERIC_AUDIO := true
USE_CAMERA_STUB := true

# Workaround: r47 fs_config_generator gets an empty --all-partitions argument when no
# extra partition is defined (every build fails). "oem" only fills that list; no oem image
# is built (no BOARD_OEMIMAGE_PARTITION_SIZE) and nothing is installed under /oem.
BOARD_USES_OEMIMAGE := true

# C5 board HALs (host build only; board UNKNOWN until A10-BOOT).
# Wi-Fi: brcmfmac (nl80211) + wpa_supplicant + wificond; no vendor IWifi HAL (same as the
# r47 Cuttlefish reference). Bluetooth: kernel hci_uart BCM serdev -> btlinux HCI user channel.
BOARD_WLAN_DEVICE := wlan0
BOARD_WPA_SUPPLICANT_DRIVER := NL80211
# nvx0.9.14: hotspot (SoftAP) needs hostapd + its HIDL service
BOARD_HOSTAPD_DRIVER := NL80211
# No private driver-cmd lib: ANDROID_LIB_STUB (brcmfmac needs no vendor driver commands)
WPA_SUPPLICANT_VERSION := VER_0_8_X
WIFI_DRIVER_FW_PATH_PARAM := "/dev/null"
WIFI_DRIVER_FW_PATH_STA := "/dev/null"
WIFI_DRIVER_FW_PATH_AP := "/dev/null"
BOARD_HAVE_BLUETOOTH := true

# nvx0.9.19: AS0260 through the libhardware V4L2 camera HAL (patched for Exynos FIMC)
USE_CAMERA_V4L2_HAL := true

# Step 3 (1 GiB RAM): configure jemalloc for low-memory footprint (single arena, no tcache)
MALLOC_SVELTE := true

# SEC-USER: QEMU-only SELinux rules (SwiftShader JIT). Tablet builds leave this unset.
ifeq ($(WILLOW_QEMU_POLICY),true)
BOARD_SEPOLICY_DIRS += device/nvx/willow/sepolicy-qemu
endif
