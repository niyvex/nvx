#!/system/bin/sh
# willow-twrp.sh - runs INSIDE TWRP on the tablet (pushed to /tmp by install/restore).
# Every write is read back and compared by SHA-256. DRYRUN=1 prints instead of writing.
#   detect                      print the eMMC block device (mmcblk0 or mmcblk1)
#   write  IMG PART [SEEK_MIB]  dd IMG to partition PART (5,6,8,9) and verify
#   verify IMG PART [SEEK_MIB]  only compare
#   backup PART FILE            copy a whole partition to FILE (+ FILE.sha256)
#   fw     DIR                  copy user firmware DIR/brcm/* into the system partition (p9)
#   fw-save DIR                 copy the firmware now in p9 (brcm, s5p-mfc.fw) to DIR (p9 read only)
#   stage-keep MIB              like stage, without formatting; fail if /data has less than MIB free
#   unstage                     remove /data/stage (system update: user data stays)
#   format-data                 make a fresh ext4 on p10 WITHOUT discard
#   stage                       mount p10 on /data and create /data/stage (+ /data/stage/fw)
#   restore-stage               mount p10 on /data (if needed) and create /data/nvx-restore
#   stock  ZIP                  stock Android 4.2.2: format p9/p8/p10 WITHOUT discard, run the
#                               updater of ZIP (made by prepare-stock-zip), check, clear MISC (p2)
#   clean-after-restore         after a backup restore: fresh p10 the stock 3.0 kernel can mount
#                               (no metadata_csum/64bit, no discard) and clear MISC (p2)
set -eu
# partition: start sector, size in 512-byte sectors (knowledge/HARDWARE.md)
layout() { case "$1" in
  2) echo "22528 2048";; 5) echo "65600 20416";; 6) echo "86080 20416";; 8) echo "116800 911296";;
  9) echo "1028160 1433536";; 10) echo "2461760 28229568";; *) return 1;; esac; }
run() { if [ "${DRYRUN:-0}" = 1 ]; then echo "DRYRUN: $*"; else sh -c "$*"; fi; }
die() { echo "FAIL: $*"; exit 1; }

detect() {
  for b in /sys/block/mmcblk0 /sys/block/mmcblk1; do
    n=${b##*/}; ok=1
    for p in 2 5 6 8 9 10; do
      set -- $(layout $p)
      [ "$(cat $b/${n}p$p/start 2>/dev/null)" = "$1" ] && [ "$(cat $b/${n}p$p/size 2>/dev/null)" = "$2" ] || ok=0
    done
    [ $ok = 1 ] && { echo "$n"; return 0; }
  done
  return 1
}
MMC=$(detect) || die "eMMC layout does not match the E-Tab 4 table; nothing written"
dev() { echo "/dev/block/${MMC}p$1"; }
# ext4 features the stock 3.0 kernel can mount; no discard (TWRP's format/wipe hangs on this eMMC)
F="-t ext4 -b 4096 -I 256 -O has_journal,extent,huge_file,flex_bg,uninit_bg,dir_nlink,extra_isize,^metadata_csum,^64bit -E nodiscard,lazy_itable_init=1"
not_mounted() { ! grep -q "^$(dev $1) " /proc/mounts || die "$(dev $1) is mounted"; }
umount_p10() {
  for m in /sdcard /data; do
    if grep -q " $m " /proc/mounts; then run "umount $m"; fi
  done
  n_try=0
  while grep -q "^$(dev 10) " /proc/mounts; do
    n_try=$((n_try + 1))
    [ "$n_try" -le 5 ] || die "$(dev 10) is still mounted"
    run "umount $(dev 10)"
  done
}

cmp_img() { # IMG PART SEEK
  n=$(stat -c %s "$1"); want=$(sha256sum "$1" | cut -d' ' -f1)
  echo 3 > /proc/sys/vm/drop_caches
  got=$(dd if=$(dev $2) bs=1048576 skip=${3:-0} 2>/dev/null | head -c "$n" | sha256sum | cut -d' ' -f1)
  [ "$got" = "$want" ] || die "p$2 read-back $got != $want"
  echo "PASS p$2 = $(basename "$1") ${want%${want#????????????????}}"
}

case "${1:-}" in
  detect) echo "$MMC";;
  write) [ $# -ge 3 ] || die "usage: write IMG PART [SEEK_MIB]"
    case "$3" in 5|6|8|9) ;; *) die "partition p$3 not allowed";; esac;;
  verify) cmp_img "$2" "$3" "${4:-0}";;
  backup)
    [ $# -eq 3 ] || die "usage: backup PART FILE"
    run "dd if=$(dev $2) of=$3 bs=1048576 && sha256sum $3 > $3.sha256"; echo "backup p$2 -> $3";;
  fw)
    [ -d "$2/brcm" ] || die "no $2/brcm"
    not_mounted 9; M=/tmp/p9
    run "mkdir -p $M && mount -t ext4 -o rw $(dev 9) $M"
    T=$M/system/vendor/firmware/brcm; [ -d $M/system ] || T=$M/vendor/firmware/brcm
    run "mkdir -p $T && cp $2/brcm/* $T/ && chmod 0755 $T && chmod 0644 $T/* && chcon u:object_r:vendor_file:s0 $T $T/*"
    [ ! -f "$2/s5p-mfc.fw" ] || run "F=$(dirname $T); cp $2/s5p-mfc.fw \$F/ && chmod 0644 \$F/s5p-mfc.fw && chcon u:object_r:vendor_file:s0 \$F/s5p-mfc.fw"
    run "sync && umount $M"
    echo "firmware copied into p9 (p9 checksum changes from here on)";;
  fw-save)
    [ $# -eq 2 ] || die "usage: fw-save DIR"
    not_mounted 9; M=/tmp/p9s
    run "mkdir -p $M && mount -t ext4 -o ro $(dev 9) $M"
    T=$M/system/vendor/firmware; [ -d $M/system ] || T=$M/vendor/firmware
    if [ -d $T/brcm ] && [ -n "$(ls $T/brcm 2>/dev/null)" ]; then
      run "mkdir -p $2/brcm && cp $T/brcm/* $2/brcm/"
      [ ! -f $T/s5p-mfc.fw ] || run "cp $T/s5p-mfc.fw $2/"
      n=$(ls $2/brcm 2>/dev/null | wc -l); run "umount $M"; echo "firmware saved from p9: $n brcm files -> $2"
    else
      run "umount $M"; die "no firmware in p9 ($T/brcm)"
    fi;;
  stage-keep)
    [ $# -eq 2 ] || die "usage: stage-keep MIB"
    grep -q "^$(dev 10) " /proc/mounts || run "mount -t ext4 $(dev 10) /data"
    free=$(df -k /data | awk 'NR==2{print int($4/1024)}')
    [ "${DRYRUN:-0}" = 1 ] || [ "$free" -ge "$2" ] || die "/data has ${free} MiB free, need $2 MiB"
    run "rm -rf /data/stage && mkdir -p /data/stage /data/stage/fw"; echo "stage ready (data kept): /data/stage, ${free} MiB free";;
  unstage)
    grep -q "^$(dev 10) " /proc/mounts || run "mount -t ext4 $(dev 10) /data"
    run "rm -rf /data/stage && sync"; echo "/data/stage removed, user data kept";;
  format-data)
    umount_p10
    run "mke2fs -t ext4 -E nodiscard -F $(dev 10)"; echo "p10 formatted (no discard)";;
  stage)
    grep -q "^$(dev 10) " /proc/mounts || run "mount -t ext4 $(dev 10) /data"
    run "mkdir -p /data/stage /data/stage/fw"; echo "stage ready: /data/stage";;
  restore-stage)
    grep -q " /data " /proc/mounts || run "mount -t ext4 $(dev 10) /data"
    run "mkdir -p /data/nvx-restore"; echo "restore stage ready: /data/nvx-restore";;
  part-size)
    [ $# -eq 2 ] || die "usage: part-size PART"
    set -- $(layout "$2") || die "unknown part p$2"
    echo $(( $2 * 512 ));;
  stock)
    [ -f "${2:-}" ] || die "usage: stock ZIP"
    for m in /sdcard /data /cache /system /system_root /vendor; do if grep -q " $m " /proc/mounts; then run "umount $m"; fi; done
    for p in 8 9 10; do not_mounted $p; done
    # features the stock 3.0 kernel can mount; no discard (TWRP's format/wipe hangs on this eMMC)
    run "mke2fs -F -q $F -L system $(dev 9) && mke2fs -F -q $F -L cache $(dev 8) && mke2fs -F -q $F -L userdata $(dev 10)"
    echo "p9, p8, p10 formatted (no discard)"
    run "rm -rf /tmp/sx && mkdir -p /tmp/sx && unzip -o -q $2 META-INF/com/google/android/update-binary -d /tmp/sx && chmod 755 /tmp/sx/META-INF/com/google/android/update-binary"
    echo "installing stock Android 4.2.2 (about 5 minutes, no output meanwhile)..."
    run "/tmp/sx/META-INF/com/google/android/update-binary 3 1 $2 > /tmp/stock-install.log 2>&1" || die "updater failed, see adb shell cat /tmp/stock-install.log"
    [ "${DRYRUN:-0}" = 1 ] || grep -q 'script result was' /tmp/stock-install.log || die "updater did not finish, see /tmp/stock-install.log"
    if [ "${DRYRUN:-0}" != 1 ]; then
      mkdir -p /tmp/s4 && mount -t ext4 -o ro $(dev 9) /tmp/s4 || die "p9 does not mount"
      v=$(grep '^ro.build.version.release=' /tmp/s4/build.prop | cut -d= -f2); umount /tmp/s4
      [ "$v" = 4.2.2 ] || die "p9 build.prop says '$v', not 4.2.2"
    fi
    run "dd if=/dev/zero of=$(dev 2) bs=4096 count=256 && sync"
    echo "PASS stock Android 4.2.2 installed, MISC cleared";;
  clean-after-restore)
    for m in /sdcard /data; do if grep -q " $m " /proc/mounts; then run "umount $m"; fi; done
    umount_p10
    run "mke2fs -F -q $F -L userdata $(dev 10)"
    run "dd if=/dev/zero of=$(dev 2) bs=4096 count=256 && sync"
    echo "PASS p10 formatted for stock (no discard), MISC cleared";;
  *) sed -n '2,19p' "$0"; exit 2;;
esac

if [ "${1:-}" = write ]; then
  IMG=$2; PART=$3; SEEK=${4:-0}
  [ -f "$IMG" ] || die "$IMG missing"
  set -- $(layout $PART); psz=$(( $2 * 512 ))
  n=$(stat -c %s "$IMG"); [ $(( SEEK * 1048576 + n )) -le $psz ] || die "$IMG does not fit p$PART"
  not_mounted $PART
  if [ "${DRYRUN:-0}" = 1 ]; then
    run "dd if=$IMG of=$(dev $PART) bs=1048576 seek=$SEEK && sync"
  else
    # stdin of a background job in a non-interactive sh is /dev/null and toybox dd opens if= on
    # another fd, so look up the fd that points at IMG instead of reading fdinfo/0
    IMG_ABS=$(readlink -f "$IMG")
    dd if="$IMG" of="$(dev $PART)" bs=1048576 seek="$SEEK" &
    dd_pid=$!
    in_fd=""; last=-1; still=0
    while kill -0 "$dd_pid" 2>/dev/null; do
      if [ -z "$in_fd" ]; then
        for f in /proc/$dd_pid/fd/*; do
          [ "$(readlink "$f" 2>/dev/null)" = "$IMG_ABS" ] && { in_fd=${f##*/}; break; }
        done
      fi
      pos=""
      [ -n "$in_fd" ] && pos=$(awk '/^pos:/{print $2}' "/proc/$dd_pid/fdinfo/$in_fd" 2>/dev/null || true)
      if [ -n "$pos" ]; then
        echo "PROGRESS $pos $n"
        if [ "$pos" = "$last" ]; then still=$((still + 2)); else still=0; last=$pos; fi
        # no progress for 2 min: say so every minute (never kill dd while it writes)
        [ "$still" -ge 120 ] && [ $((still % 60)) -eq 0 ] && echo "STALL $still"
      fi
      sleep 2
    done
    wait "$dd_pid" || die "dd failed on p$PART"
    echo "SYNC p$PART"
    sync
    cmp_img "$IMG" "$PART" "$SEEK"
  fi
fi
