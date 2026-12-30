# General Mobile E-Tab 5 (MT6592), mainline 7.3 cekirdegi
PRODUCT_IS_GO := true
$(call inherit-product, $(SRC_TARGET_DIR)/product/full_base.mk)
$(call inherit-product, vendor/lineage/config/common_mini_tablet_wifionly.mk)
$(call inherit-product, device/general_mobile/etab5/device.mk)

PRODUCT_NAME := lineage_etab5
PRODUCT_DEVICE := etab5
PRODUCT_BRAND := GeneralMobile
PRODUCT_MANUFACTURER := General Mobile
PRODUCT_MODEL := E-Tab 5
