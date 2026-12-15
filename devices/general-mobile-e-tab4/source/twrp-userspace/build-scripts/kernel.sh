#!/bin/bash
# R21 kernel (copy of R20) make wrapper (MK08 build.sh method). usage: kernel.sh dev|emu config|build
# The R21 trees are bound over the MK07-V5 paths inside the sandbox, so the copied objects stay valid.
set -euo pipefail
R=$(cd "$(dirname "$0")/../../.." && pwd); cd "$R"
B=$R/build/R21-TWRP
V=$R/build/MK07-V5
variant=${1:?}; case $variant in dev|emu) ;; *) exit 2 ;; esac
exec 9<build/MK01/kernel-build.lock
flock -n 9
test "$(df -B1 --output=avail "$B"|tail -1)" -gt 53687091200
test "$(du -sB1 "$B"|cut -f1)" -lt 10737418240
SRC=$V/linux
out=$V/dev
runmake(){
  bwrap --unshare-net --die-with-parent --ro-bind / / --dev /dev --proc /proc --tmpfs /tmp --bind "$B/linux" "$SRC" --bind "$B/$variant" "$out" env -i HOME=/tmp PATH=/usr/lib/llvm-21/bin:/usr/bin:/bin LC_ALL=C TZ=UTC KBUILD_BUILD_TIMESTAMP='Sun Jun 21 19:03:05 UTC 2026' KBUILD_BUILD_HOST=localhost KBUILD_BUILD_USER=builder KBUILD_BUILD_VERSION=1 SOURCE_DATE_EPOCH=1782068585 make -C "$SRC" O="$out" ARCH=arm LLVM=1 "KCFLAGS=-ffile-prefix-map=$out=/mk04/out -ffile-prefix-map=$SRC=/mk04/src" "KAFLAGS=-ffile-prefix-map=$out=/mk04/out -ffile-prefix-map=$SRC=/mk04/src" -j20 "$@"
}
base='rdinit=/init init=/init maxcpus=1 clk_ignore_unused pd_ignore_unused regulator_ignore_unused androidboot.selinux=permissive androidboot.hardware=mehmet androidboot.serialno=nvx-0.9.5-rec'
if [ "$variant" = dev ]; then
  cmdline="console=ttynull $base androidboot.usbcontroller=12480000.usb"; ramdisk=$B/ramdisk-r21.cpio
else
  cmdline="console=ttySAC0,115200 ignore_loglevel printk.devkmsg=on panic=5 $base androidboot.usbcontroller=dummy_udc.0"; ramdisk=$B/ramdisk-r21-emu.cpio
fi
case ${2:?} in
config)
  cfg=("$B/linux/scripts/config" --file "$B/$variant/.config")
  "${cfg[@]}" -e AUDIT -e SECURITY_SELINUX -e SECURITY_SELINUX_DEVELOP -e DEFAULT_SECURITY_SELINUX \
    -e EXT4_FS -e EXT4_FS_POSIX_ACL -e EXT4_FS_SECURITY -e FUSE_FS -e VFAT_FS -e NLS_CODEPAGE_437 -e NLS_ISO8859_1 \
    -e ANDROID_BINDER_IPC --set-str ANDROID_BINDER_DEVICES binder,hwbinder,vndbinder \
    --set-str INITRAMFS_SOURCE "$ramdisk" --set-str CMDLINE "$cmdline" --set-str LOCALVERSION -nvx0.9.5
  # R21 size: no gzip inside the XZ kernel (one compression layer), and recovery-unused drivers off.
  "${cfg[@]}" -d INITRAMFS_COMPRESSION_GZIP -e INITRAMFS_COMPRESSION_NONE \
    -d BT -d CFG80211 -d WLAN -d BRCMFMAC -d SOUND -d SND -d DRM_LIMA -d MEDIA_SUPPORT -d FTRACE \
    --set-str EXTRA_FIRMWARE "" --set-str EXTRA_FIRMWARE_DIR ""
  if [ "$variant" = emu ]; then
    # Emulation only: virtual KMS for the TWRP DRM backend and a loopback UDC plus host for USB enumeration.
    "${cfg[@]}" -e SERIAL_SAMSUNG_CONSOLE -e DRM_VKMS -e USB -e USB_GADGET -e USB_DUMMY_HCD --set-str LOCALVERSION -nvx0.9.5-emu
  fi
  runmake olddefconfig ;;
build) shift 2; runmake "$@" ;;
*) exit 2 ;;
esac
