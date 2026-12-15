#!/bin/bash
# R21: strip, repack ramdisk and rebuild both kernels. usage: rebuild.sh [emu|all]
set -euo pipefail
R=$(cd "$(dirname "$0")/../../.." && pwd); cd "$R/build/R21-TWRP"
C0=twrp/work/out/target/product/mehmet/ramdisk-recovery.cpio; C=ramdisk-r21-build.cpio
python3 -B src/strip_r21.py $C0 $C | cut -f2-
python3 -B src/pack_r20.py $C ramdisk-r21-emu.cpio init.recovery.mehmet.rc=emutest/init.recovery.mehmet.rc sbin/r20-probe.sh=emutest/r20-probe.sh | cut -f2-
scripts/kernel.sh emu build zImage > kernel-emu.log 2>&1
if [ "${1:-all}" = all ]; then
  python3 -B src/pack_r20.py $C ramdisk-r21.cpio | cut -f2-
  scripts/kernel.sh dev build samsung/exynos4412-gm-mehmet-power-v6.dtb zImage > kernel-dev.log 2>&1
fi
