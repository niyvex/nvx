LOCAL_PATH := $(call my-dir)
include $(CLEAR_VARS)
LOCAL_MODULE := sensors.mehmet
LOCAL_MODULE_RELATIVE_PATH := hw
LOCAL_VENDOR_MODULE := true
LOCAL_SRC_FILES := sensors.c
LOCAL_SHARED_LIBRARIES := liblog
LOCAL_HEADER_LIBRARIES := libhardware_headers
LOCAL_CFLAGS := -Wall -Werror
include $(BUILD_SHARED_LIBRARY)

# QEMU only: the VM has no sensors, but the sensors HAL must still register or system_server
# blocks forever waiting for it (hwservicemanager keeps retrying the declared service).
# Same code as the tablet library; it finds no IIO devices and reports zero sensors.
ifeq ($(WILLOW_QEMU_POLICY),true)
include $(CLEAR_VARS)
LOCAL_MODULE := sensors.navqemu
LOCAL_MODULE_RELATIVE_PATH := hw
LOCAL_VENDOR_MODULE := true
LOCAL_SRC_FILES := sensors.c
LOCAL_SHARED_LIBRARIES := liblog
LOCAL_HEADER_LIBRARIES := libhardware_headers
LOCAL_CFLAGS := -Wall -Werror
include $(BUILD_SHARED_LIBRARY)
endif
