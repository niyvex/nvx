# nvx R02-02 device tree v0 -- SOURCE ONLY. NOT BUILT, NOT FLASH-READY, NOT BOOT-TESTED. Do not package or flash.
# Origin: backup zip project/device/general_mobile/mehmet/BoardConfig.mk (sha256 f77e65f6...). v0 changes are marked with 'R02-02'.
# UNKNOWN (not invented): kernel cmdline/androidboot.hardware handling, load address/ATAG behaviour, 1,024,000 B p6 tail, ueventd Exynos lines,
#   encryption (DEFER), LZMA decoder + boot (K07), SELinux kernel (K01b/K02 chain), prebuilt/zImage (Hat A output, not packaging input).
DEVICE_PATH := device/general_mobile/mehmet

TARGET_ARCH := arm
TARGET_ARCH_VARIANT := armv7-a-neon
TARGET_CPU_ABI := armeabi-v7a
TARGET_CPU_ABI2 := armeabi
TARGET_CPU_VARIANT := cortex-a9
TARGET_BOARD_PLATFORM := exynos4
TARGET_BOOTLOADER_BOARD_NAME := mehmet
TARGET_NO_BOOTLOADER := true

# R02-02: prebuilt/zImage is ABSENT in v0; must come from a Hat A SELinux-enabled build (not K01c-01 packaging input).
TARGET_PREBUILT_KERNEL := $(DEVICE_PATH)/prebuilt/zImage
BOARD_KERNEL_BASE := 0x10000000
BOARD_KERNEL_PAGESIZE := 4096
# R02-02: offsets reproduce the p6 header (kernel 0x10008000, ramdisk 0x11000000, tags 0x10000100). second_offset is irrelevant (second=0).
# Load address / ATAG behaviour is OPEN (K00e2): do not change.
BOARD_MKBOOTIMG_ARGS := --kernel_offset 0x8000 --ramdisk_offset 0x01000000 \
    --second_offset 0x00f00000 --tags_offset 0x100
BOARD_FLASH_BLOCK_SIZE := 4096
BOARD_BOOTIMAGE_PARTITION_SIZE := 10452992
# R02-02: 10452992 = physical p6. The 9 MiB (9437184) figure is an ENGINEERING TARGET, not a partition size; which one gates the build is a coordinator decision.
# p6 images carry a 1,024,000 B tail of unknown purpose (not modelled here).
BOARD_RECOVERYIMAGE_PARTITION_SIZE := 10452992
BOARD_SYSTEMIMAGE_PARTITION_SIZE := 733970432
BOARD_CACHEIMAGE_PARTITION_SIZE := 466583552
BOARD_USERDATAIMAGE_PARTITION_SIZE := 14453538816
BOARD_CACHEIMAGE_FILE_SYSTEM_TYPE := ext4
TARGET_USERIMAGES_USE_EXT4 := true
TARGET_RECOVERY_FSTAB := $(DEVICE_PATH)/recovery.fstab

RECOVERY_SDCARD_ON_DATA := true
BOARD_HAS_NO_REAL_SDCARD := true
# R02-02: fbdev only; BGRA_8888 per 3.3.1 log (K00e2). Flag name validated in pinned bootable/recovery.
TARGET_RECOVERY_PIXEL_FORMAT := "BGRA_8888"
TW_THEME := landscape_hdpi
# R20: Linux 7.1.1 MK08 sysfs. pwm-backlight levels are indices 0..7; MAX17040 registers as "battery".
TW_BRIGHTNESS_PATH := /sys/class/backlight/backlight/brightness
TW_MAX_BRIGHTNESS := 7
TW_DEFAULT_BRIGHTNESS := 5
TW_CUSTOM_BATTERY_PATH := /sys/class/power_supply/battery
# R20: no TW_NO_SCREEN_TIMEOUT/BLANK. A static menu left on this panel for long caused image
# retention; TWRP's default 60 s timeout powers the display down.
TW_DEVICE_VERSION := nvx1
# R02-03: no reference to this flag exists in the pinned source (no known effect); kept as in the historical tree.
# An inline comment leaves trailing spaces in the variable value ('true   '), so comments sit on their own line.
TW_EXCLUDE_TWRPAPP := true
TW_EXCLUDE_ENCRYPTED_BACKUPS := true
# R02-02: empty TW_EXCLUDE_MTP = MTP included (3.3.1 runs an MTP worker).
TW_EXCLUDE_MTP :=
TW_EXCLUDE_PYTHON := true
TW_EXCLUDE_BASH := true
TW_EXCLUDE_NANO := true
# R02-06 proposal: do not copy the unused standalone UBSan runtime into the recovery ramdisk (static evidence R02-05; runtime UNKNOWN).
TW_EXCLUDE_UBSAN_RUNTIME := true
TW_EXCLUDE_TZDATA := true
TW_NO_EXFAT := true

# R02-02: no TW_INCLUDE_CRYPTO / vold_decrypt (DEFER: Android 10 Go encryption decision, footer unread). Security features are not removed for capacity.
# R02-02: e2fsck/mke2fs/resize2fs must be present in the ramdisk (p6 has them, st37 lacks them): target inventory in R02-02 evidence; no binary built.
