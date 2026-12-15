#!/vendor/bin/sh
# Willow: the Bluetooth UART driver registers the controller while the kernel boots, before the
# system partition (and /vendor/firmware/brcm/BCM4334B0.hcd) can be read. Re-probe it once the
# firmware is there, so the patch RAM is loaded and the fixed board address from the device
# tree is applied. Runs before the Bluetooth HAL starts.
D=/sys/bus/serial/drivers/hci_uart_bcm
for d in $D/serial*; do
    [ -e "$d" ] || continue
    n=${d##*/}
    echo "$n" > $D/unbind 2>/dev/null
    sleep 1
    echo "$n" > $D/bind || echo "willow_bt: bind returned an error" > /dev/kmsg
    echo "willow_bt: re-probed $n" > /dev/kmsg
done
