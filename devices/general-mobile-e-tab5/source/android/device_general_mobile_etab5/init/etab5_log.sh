#!/system/bin/sh
# Yalniz USB'den acilis (fstab_suffix=nbd): hatalar kmsg'ye, tam gunluk /data'ya
# cekirdek satirlarini ekrana cizmek acilisi yavaslatiyor; /dev/kmsg okuyucusu yine hepsini alir
echo 1 > /proc/sys/kernel/printk
for d in 0 1 2; do echo 1024 > /sys/block/nbd$d/queue/read_ahead_kb; done
# yalniz bu test acilisinda "adb root" acik (adb anahtar onayi yine gerekir)
mkdir -p /data/adbroot && chmod 700 /data/adbroot && echo 1 > /data/adbroot/enabled && setprop ctl.restart adb_root
# kati modda ilk asamadaki kabuk ttyGS0'a erisemez: USB gunlugu ve uzaktan yeniden baslatma buradan
cat /dev/kmsg > /dev/ttyGS0 2>/dev/null &
( while read -r x; do [ "$x" = etab5-yenile ] && echo b > /proc/sysrq-trigger; done ) < /dev/ttyGS0 &
logcat -b all -v threadtime -f /data/etab5_log.txt &
logcat -b crash,system,main -v brief '*:E' | while read -r l; do echo "LC ${l:0:800}" > /dev/kmsg; done
