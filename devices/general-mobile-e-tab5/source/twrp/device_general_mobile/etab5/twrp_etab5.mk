$(call inherit-product, $(SRC_TARGET_DIR)/product/base.mk)
$(call inherit-product, vendor/twrp/config/common.mk)
PRODUCT_NAME := twrp_etab5
PRODUCT_DEVICE := etab5
PRODUCT_BRAND := GeneralMobile
PRODUCT_MODEL := E-Tab 5
PRODUCT_MANUFACTURER := General Mobile
PRODUCT_CHARACTERISTICS := tablet

# Kapanirken servislerin kendiliginden bitmesini bekleme (TWRP SIGTERM dinlemiyor)
PRODUCT_SYSTEM_PROPERTIES += ro.build.shutdown_timeout=0
