#!/usr/bin/env bash
# R21 (copy of R20): incremental TWRP ramdisk build in a copy of the R07 output. Isolation as in R07 run_build.sh.
set -euo pipefail
R=$(cd "$(dirname "$0")/../../.." && pwd)
S=$R/build/R21-TWRP
E=$R/raporlar/nvx_R07_EVIDENCE
K=$R/raporlar/nvx_K09_EVIDENCE/k08_acceptance/handoff_recovery
test "$(df -B1 --output=avail "$S" | tail -1)" -gt 53687091200
test "$(du -sB1 "$S" | cut -f1)" -lt 10737418240
if ps -C make,ninja,soong_ui -o pid= | grep -q '[0-9]'; then echo "Another build is running" >&2; exit 76; fi
exec "$R/recovery/_buildenv/r02-03/pm.sh" run --rm --name nvx-r21-build \
    --network=none --userns=keep-id --cap-drop=all --security-opt no-new-privileges \
    --memory=10g --memory-swap=10g --cpus=8 --pids-limit=8192 --read-only \
    --tmpfs /tmp:rw,size=4g,exec --tmpfs /home/builder:rw,size=1g,exec \
    -v "$R/recovery/twrp-9.0:/src:ro" \
    -v "$S/inbox/Makefile.ramdisk-only:/src/build/make/core/Makefile:ro" \
    -v "$S/staging/bootable/recovery/prebuilt/Android.mk:/src/bootable/recovery/prebuilt/Android.mk:ro" \
    -v "$S/staging/graphics_drm.cpp:/src/bootable/recovery/minuitwrp/graphics_drm.cpp:ro" \
    -v "$S/staging/CodeCache.cpp:/src/system/core/libpixelflinger/codeflinger/CodeCache.cpp:ro" \
    -v "$S/staging/twrp.cpp:/src/bootable/recovery/twrp.cpp:ro" \
    -v "$S/staging/device/general_mobile/mehmet/BoardConfig.mk:/src/device/general_mobile/mehmet/BoardConfig.mk:ro" \
    -v "$S/staging/device/general_mobile/mehmet/recovery.fstab:/src/device/general_mobile/mehmet/recovery.fstab:ro" \
    -v "$K/zImage:/src/device/general_mobile/mehmet/prebuilt/zImage:ro" \
    -v "$E/scripts:/scripts:ro" -v "$S/twrp/work:/work:rw" \
    -e OUT_DIR=/work/out -e ALLOW_MISSING_DEPENDENCIES=true -e HOME=/work/build-home \
    -e BUILD_DATETIME=1796166000 -e BUILD_NUMBER=nvx0.9.5 -e TZ=UTC \
    -w /src localhost/nvj-twrp9-build:r02-03 bash /scripts/build_ramdisk.sh
