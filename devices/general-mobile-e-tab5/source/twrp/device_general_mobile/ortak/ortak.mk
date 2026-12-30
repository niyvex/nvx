# E-Tab 4 ve E-Tab 5 ortak TWRP 3.7.1 ayarlari (32 bit ARM, Android 12.1 tabani)
TARGET_ARCH := arm
TARGET_ARCH_VARIANT := armv7-a-neon
TARGET_CPU_ABI := armeabi-v7a
TARGET_CPU_ABI2 := armeabi
TARGET_NO_BOOTLOADER := true
# Kernel yalniz 64 bit binder arayuzunu (surum 8) destekler
TARGET_USES_64_BIT_BINDER := true
ALLOW_MISSING_DEPENDENCIES := true
BUILD_BROKEN_DUP_RULES := true
BUILD_BROKEN_ELF_PREBUILT_PRODUCT_COPY_FILES := true

# Yalniz ramdisk kullanilir: kernel ayri derlenir, ramdisk onun icine gomulur. Asil boyut siniri paketlemede denetlenir.
BOARD_RECOVERYIMAGE_PARTITION_SIZE := 67108864
BOARD_FLASH_BLOCK_SIZE := 131072
TARGET_USERIMAGES_USE_EXT4 := true
TARGET_COPY_OUT_VENDOR := vendor
BOARD_VENDORIMAGE_FILE_SYSTEM_TYPE := ext4
TARGET_USERIMAGES_USE_F2FS := true

TW_THEME := landscape_hdpi
RECOVERY_SDCARD_ON_DATA := true
BOARD_HAS_NO_REAL_SDCARD := true
TW_EXCLUDE_DEFAULT_USB_INIT := true
TW_USE_TOOLBOX := true
TW_NO_HAPTICS := true
# Pil dogrudan sysfs'ten okunur, saglik HAL servisi gerekmez
TW_USE_LEGACY_BATTERY_SERVICES := true
TW_NO_LEGACY_PROPS := true

# Boyut: kurtarma bolumleri ~10 MB
TW_EXCLUDE_TWRPAPP := true
# TW_EXCLUDE_ENCRYPTED_BACKUPS verilmez: 12.1 Android.mk dosyalarinda ters islenir, bosken sifreli yedek kapali
TW_EXCLUDE_PYTHON := true
TW_EXCLUDE_BASH := true
TW_EXCLUDE_NANO := true
TW_EXCLUDE_TZDATA := true
TW_EXCLUDE_APEX := true
TW_EXCLUDE_LPDUMP := true
TW_EXCLUDE_LPTOOLS := true
TW_EXCLUDE_LIBXML2 := true
TW_NO_EXFAT := true
TW_NO_EXFAT_FUSE := true
