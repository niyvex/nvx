/* nvx: vendor build of camera.v4l2. libcamera_client is system-only, so the
 * vendor-available camera helper library provides the same CameraMetadata. */
#pragma once
#include <CameraMetadata.h>
namespace android {
using CameraMetadata = ::android::hardware::camera::common::V1_0::helper::CameraMetadata;
}
