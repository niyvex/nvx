include device/general_mobile/ortak/ortak.mk
DEVICE_PATH := device/general_mobile/etab5
TARGET_CPU_VARIANT := cortex-a7
TARGET_BOARD_PLATFORM := mt6592
TARGET_BOOTLOADER_BOARD_NAME := etab5
TARGET_PREBUILT_KERNEL := $(DEVICE_PATH)/prebuilt/zImage
BOARD_KERNEL_BASE := 0x10000000
BOARD_KERNEL_PAGESIZE := 2048
TARGET_RECOVERY_FSTAB := $(DEVICE_PATH)/recovery.fstab
TARGET_RECOVERY_DEVICE_DIRS := $(DEVICE_PATH)
TARGET_RECOVERY_PIXEL_FORMAT := "BGRA_8888"
TW_BRIGHTNESS_PATH := "/sys/class/backlight/mt6592-bls/brightness"
TW_MAX_BRIGHTNESS := 1023
TW_DEFAULT_BRIGHTNESS := 400
TW_CUSTOM_BATTERY_PATH := "/sys/class/power_supply/adc-battery"
# Kurulu Android vendor/etc/fstab dosyasini okuma: oradaki son /data satiri (ext4) bicimlendirmeyi F2FS yerine ext4 yapiyordu
TW_SKIP_ADDITIONAL_FSTAB := true
# Deneme nvx0.N, nihai nvx1
TW_DEVICE_VERSION := nvx0.11
