#!/vendor/bin/sh
# Willow: arm brcmfmac and bind SDIO function 2 (same steps as MK07-V5).
echo 1 > /sys/module/brcmfmac/parameters/willow_start
for dev in /sys/bus/sdio/devices/*:2; do
    [ -e "$dev" ] || { echo "willow_wifi: SDIO function 2 absent" > /dev/kmsg; exit 1; }
    [ -e "$dev/driver" ] || echo "${dev##*/}" > /sys/bus/sdio/drivers/brcmfmac/bind ||
        echo "willow_wifi: bind returned an error" > /dev/kmsg
done
n=0
while [ ! -e /sys/class/net/wlan0 ] && [ "$n" -lt 15 ]; do n=$((n+1)); sleep 1; done
if [ -e /sys/class/net/wlan0 ]; then echo "willow_wifi: wlan0 after ${n}s" > /dev/kmsg; else echo "willow_wifi: wlan0 missing" > /dev/kmsg; fi
