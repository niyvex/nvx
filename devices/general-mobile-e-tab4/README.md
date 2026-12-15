# Android 10 Go for the General Mobile E-Tab 4 (Exynos 4412) — DRAFT

Unofficial Android 10 (Go) for the General Mobile E-Tab 4 (codename `mehmet`, board `willow`)
with a Linux 7.1 kernel, a TWRP 3.7 recovery and a small secondary U-Boot.
The stock boot loader in the eMMC boot area is **not** changed.

> Status: draft. Nothing here is released yet.

## Contents
- **Back to stock Android 4.2.2 at any time: see [Way back](#way-back)**
- [Downloads](#downloads) · [Where to put the files](#where-to-put-the-files) · [What is installed](#what-is-installed)
- [Steps](#steps) · [Manual commands](#manual-commands-without-the-scripts) · [Windows USB driver](#windows-usb-driver-once) · [Warning](#warning-no-adb-reboot-recovery-on-stock-android-4)
- [Security](#security-adb-is-on) · [Known issues](#known-issues-and-tips) · [Optional: Magisk, LiteGapps](#optional-root-magisk-and-google-apps-litegapps) · [Licences](#licences)

## Downloads
Required:
| What | Where | File |
|---|---|---|
| This release | GitHub release page of this project | `E-Tab4-nvx1.zip` (SHA-256 on the release page) |
| Android platform-tools (`adb`, `fastboot`) | https://developer.android.com/tools/releases/platform-tools | `platform-tools-latest-windows.zip` / `-linux.zip` |
| Official E-Tab 4 update zip (Wi-Fi/Bluetooth firmware is taken from it on your computer) | https://cdnvideo.eba.gov.tr/ETAB4/Yandan_sarjli_etab4.zip | `Yandan_sarjli_etab4.zip` |
| Windows only: USB driver tool | https://zadig.akeo.ie | `zadig-*.exe` |

Optional (root and Google apps, see "Optional" below):
| What | Where | File (tested) |
|---|---|---|
| Magisk | https://github.com/topjohnwu/Magisk/releases | `Magisk-v31.1.apk` |
| LiteGapps for Android 10 ARM | https://sourceforge.net/projects/litegapps/files/litegapps/arm/29/core/ | `LiteGapps-core-arm-10.0-*-official.zip` |

LiteGapps: Folders are named by date: open the newest one and download `LiteGapps-core-arm-10.0-*-official.zip` (do not unzip it). If the download does not start, go back to the same page and try again. Fallback: https://litegapps.github.io/download.html (LiteGapps, arm, Android 10).

## Where to put the files
| File | Do this |
|---|---|
| `E-Tab4-nvx1.zip` (Linux: `E-Tab4-nvx1.tar.xz`) | Right-click → "Extract here" or "Extract to folder", anywhere you like. Everything runs from that folder: double-click `nvx.cmd` (Linux: run `./nvx.sh` in a terminal). |
| platform-tools zip | Extract it anywhere and add that folder to the user `Path` (Linux: your distribution's `adb`/`fastboot` packages also work). |
| `Yandan_sarjli_etab4.zip`, Magisk APK, LiteGapps zip | Do **not** extract. Keep them anywhere (the package's `downloads` folder is handy). The menu asks for each file with a file dialog. |

Release files (pick one way, SHA-256 of each is on the release page):
| File | What |
|---|---|
| `E-Tab4-nvx1.zip` | full package: images, scripts, guides, `SHA256SUMS` |
| `E-Tab4-nvx1.tar.xz` | the same for Linux |
| `E-Tab4-nvx1-scripts.zip` + `E-Tab4-nvx1-images.zip` | the same split in two; extract both into the same place. Only the small scripts zip changes when a script is fixed. |

Contents of the package folder `E-Tab4-nvx1`:
| File | What it is |
|---|---|
| `twrp-3.7.0_9-nvx1.img` | TWRP 3.7.0_9 recovery (p6) |
| `bl02-v3-nvx1.img` | secondary U-Boot, version 3 (p5) |
| `bl02-ram-nvx1.img` | the same U-Boot built to stay in its fastboot; only started from RAM during install/restore, never written |
| `boot-7.1.1-nvx1.img` | Linux 7.1.1 kernel + ramdisk (p8) |
| `system-10go-nvx1.img` | Android 10 Go system (p9) |
| `nvx.cmd`, `nvx.ps1` | Windows menu and all Windows functions (install, RAM test, verify, USB fix, firmware, restore, Magisk) |
| `nvx.sh` | Linux menu and all Linux functions (same scope as `nvx.ps1`) |
| `device/willow-twrp.sh` | helper script that runs inside TWRP on the tablet |
| `README.md`, `kurulum.txt` | this guide (English, Turkish) |
| `SHA256SUMS` | checksums of all files above |

> The scripts are only there to make installation easier; you can inspect the commands inside them.

Checks (menu → Verify): the package files must match `SHA256SUMS` exactly (the install script checks
this too). Downloaded zip/apk files are only checked to open as an archive; the four firmware files
taken from the official zip are checked one by one. The video firmware `s5p-mfc.fw` is downloaded by
the firmware script from linux-firmware (kernel.org, GitLab mirror as fallback) and checked by SHA-256. If the
download fails, the script prints the address; download it in a browser and pick the file when asked
(offline: `--mfc FILE`, Windows `-Mfc FILE`). Files already extracted are kept; just run Step 1 again.

## What is installed
| Partition | Content |
|---|---|
| p5 | secondary U-Boot (boot menu, boot counter, "last good" fallback) |
| p6 | TWRP 3.7 recovery |
| p8 | kernel + ramdisk, plus a last-good copy at 64 MiB |
| p9 | Android 10 Go system |
| p10 | user data (erased) |

The stock boot loader in boot0 is not touched. Charged battery, charger plugged in.
**Everything on the tablet is erased.** The scripts ask once; answer `yes`, `y`, `evet` or `e`
(upper or lower case). Without `--apply` they only print what they would do.

## Steps
**Easiest: the menu.** Run `nvx.cmd` (Windows) or `./nvx.sh` (Linux), both in the package folder, and follow
Install → step 1 to 4, or "all in order". The menu also has Verify, Test, Optional (Magisk, LiteGapps)
and Way back. The same steps by hand:

1. Windows only, once: the USB driver, see "Windows USB driver" below.
2. Firmware from the official zip. All four lines must say `OK`:
   - Linux: `./nvx.sh firmware --zip <path to Yandan_sarjli_etab4.zip> --out fw`
   - Windows: `nvx.cmd firmware -Zip <path to Yandan_sarjli_etab4.zip> -Out fw`
   - Firmware checked once is reused: the menu's step 1 first looks in `fw`, in a `fw-ozel` folder next to
     the package, and in the private copy (`%LOCALAPPDATA%\nvx1\fw`, Linux `~/.local/share/nvx1/fw`)
     that every successful step 1 keeps. A copy is used only if all four SHA-256 match. Never publish it.
3. Fastboot mode. On stock Android 4.2.2 there is **no key combination** for fastboot
   (Volume Down + Power does not work there). Use USB:
   - Settings → About tablet → tap "Build number" 7 times; Settings → Developer options → USB debugging on.
   - Connect USB, accept the "Allow USB debugging?" prompt on the tablet, then run `adb reboot fastboot`
     (`adb reboot bootloader` only restarts Android). The tablet shows fastboot in about 3 seconds.
   - `fastboot devices` must list the tablet (`SMDKEXYNOS-`).
   - Only when nvx1 is already installed: switched off, hold Volume Down and press Power → the secondary
     U-Boot's BOOT MENU; choose "Fastboot" with the volume keys, confirm with Power. Or from nvx1's
     Android 10: `adb reboot bootloader`.
4. Dry run: `./nvx.sh install --firmware fw` (Windows: `nvx.cmd install --firmware fw`).
5. Install: the same with `--apply`. The old p5/p6/p8/p9 are saved to `backup-<date>/` first;
   keep it. The tablet restarts into Android at the end (about 10 minutes).

The stock fastboot cannot start Linux, so the script starts the secondary U-Boot from RAM, that starts
TWRP from RAM, and everything is written from TWRP with a read-back check. Nothing is written before
step 7 of 9.

## Manual commands (without the scripts)
The scripts are only there to make installation easier; you can inspect the commands inside them.
If `nvx.cmd`/`nvx.ps1`/`nvx.sh` fail or you prefer to run every step yourself, run the commands below
from the extracted `E-Tab4-nvx1` folder (replace `mmcblk1` with `mmcblk0` if your tablet enumerates the
eMMC as `mmcblk0`).

### 1. Enter fastboot mode
- On stock Android 4.2.2 (USB debugging enabled):
  ```sh
  adb reboot fastboot
  ```
  The keys do not open fastboot on stock 4.2.2. Only when nvx1 is already installed: `adb reboot bootloader`
  from its Android 10, or, powered off, hold Volume Down and press Power → BOOT MENU → "Fastboot".
- Check:
  ```sh
  fastboot devices
  ```
  Must show `SMDKEXYNOS-`.

### 2. Boot BL02 and TWRP from RAM (writes nothing)
```sh
fastboot boot bl02-ram-nvx1.img
# Wait a few seconds until the secondary U-Boot appears (Windows needs the WinUSB GUID on SMDKEXYNOS-01):
fastboot getvar nvj-version
# Must contain "BL02". Then start TWRP from RAM:
fastboot boot twrp-3.7.0_9-nvx1.img
# Wait ~15-30 s until ADB recovery is ready:
adb get-state
# Wait until TWRP finishes switching USB to MTP+ADB (or ~20 s) before pulling/pushing large files:
adb shell getprop sys.usb.state
```
`adb get-state` must print `recovery` and `sys.usb.state` should settle on `mtp,adb`.

### 3. Verify eMMC, back up, and write partitions (`adb` / `dd`)
Check the eMMC device (`p5` must start at sector `65600` and have size `20416`):
```sh
adb shell "cat /sys/block/mmcblk1/mmcblk1p5/start /sys/block/mmcblk1/mmcblk1p5/size"
```
Back up existing partitions before writing anything:
```sh
mkdir backup
adb pull /dev/block/mmcblk1p5 backup/p5.img
adb pull /dev/block/mmcblk1p6 backup/p6.img
adb pull /dev/block/mmcblk1p8 backup/p8.img
adb pull /dev/block/mmcblk1p9 backup/p9.img
```
Format `/data` (`p10`) **without discard** (unmount both `/sdcard` and `/data` first; TWRP's wipe hangs on this eMMC) and stage the images and firmware (`fw/brcm/*` and `fw/s5p-mfc.fw`):
```sh
adb shell "umount /sdcard 2>/dev/null; umount /data 2>/dev/null; mke2fs -t ext4 -E nodiscard -F /dev/block/mmcblk1p10"
adb shell "mount -t ext4 /dev/block/mmcblk1p10 /data && mkdir -p /data/stage/fw"
adb push twrp-3.7.0_9-nvx1.img /data/stage/twrp.img
adb push system-10go-nvx1.img  /data/stage/system.img
adb push boot-7.1.1-nvx1.img   /data/stage/boot.img
adb push bl02-v3-nvx1.img      /data/stage/bl02.img
adb push fw/brcm               /data/stage/fw/brcm
adb push fw/s5p-mfc.fw         /data/stage/fw/s5p-mfc.fw
```
Write partitions in order (**TWRP p6 first, system p9 + firmware, boot p8+64 MiB and p8, BL02 p5 last**):
```sh
adb shell "dd if=/data/stage/twrp.img of=/dev/block/mmcblk1p6 bs=1048576 && sync"
adb shell "dd if=/data/stage/system.img of=/dev/block/mmcblk1p9 bs=1048576 && sync"
adb shell "mkdir -p /tmp/p9 && mount -t ext4 -o rw /dev/block/mmcblk1p9 /tmp/p9 && mkdir -p /tmp/p9/system/vendor/firmware/brcm && cp /data/stage/fw/brcm/* /tmp/p9/system/vendor/firmware/brcm/ && cp /data/stage/fw/s5p-mfc.fw /tmp/p9/system/vendor/firmware/ && chmod 0755 /tmp/p9/system/vendor/firmware/brcm && chmod 0644 /tmp/p9/system/vendor/firmware/brcm/* /tmp/p9/system/vendor/firmware/s5p-mfc.fw && chcon u:object_r:vendor_file:s0 /tmp/p9/system/vendor/firmware/brcm /tmp/p9/system/vendor/firmware/brcm/* /tmp/p9/system/vendor/firmware/s5p-mfc.fw && sync && umount /tmp/p9"
adb shell "dd if=/data/stage/boot.img of=/dev/block/mmcblk1p8 bs=1048576 seek=64 && sync"
adb shell "dd if=/data/stage/boot.img of=/dev/block/mmcblk1p8 bs=1048576 && sync"
adb shell "dd if=/data/stage/bl02.img of=/dev/block/mmcblk1p5 bs=1048576 && sync"
```
Verify each written partition by dropping caches and comparing SHA-256 (example for `p5`; repeat for `p6`, `p8`, `p8` with `skip=64`, and `p9` before copying firmware):
```sh
adb shell "echo 3 > /proc/sys/vm/drop_caches; n=\$(stat -c %s /data/stage/bl02.img); sha256sum /data/stage/bl02.img; dd if=/dev/block/mmcblk1p5 bs=1048576 2>/dev/null | head -c \$n | sha256sum"
```
Clean `/data` again without discard and reboot:
```sh
adb shell "umount /sdcard 2>/dev/null; umount /data 2>/dev/null; mke2fs -t ext4 -E nodiscard -F /dev/block/mmcblk1p10"
adb shell reboot
```

### 4. Manual return to backup or stock Android 4.2.2
First boot BL02 and TWRP from RAM using step 1 and step 2 above.
- **From a backup folder** (stage on `/data/nvx-restore` because `/tmp` is ~499 MB while `p9.img` is 700 MB; write in order `p9`, `p8`, `p6`, `p5`):
  ```sh
  adb shell "mount -t ext4 /dev/block/mmcblk1p10 /data 2>/dev/null; mkdir -p /data/nvx-restore"
  adb push backup/p9.img /data/nvx-restore/r.img && adb shell "dd if=/data/nvx-restore/r.img of=/dev/block/mmcblk1p9 bs=1048576 && sync && rm -f /data/nvx-restore/r.img"
  adb push backup/p8.img /data/nvx-restore/r.img && adb shell "dd if=/data/nvx-restore/r.img of=/dev/block/mmcblk1p8 bs=1048576 && sync && rm -f /data/nvx-restore/r.img"
  adb push backup/p6.img /data/nvx-restore/r.img && adb shell "dd if=/data/nvx-restore/r.img of=/dev/block/mmcblk1p6 bs=1048576 && sync && rm -f /data/nvx-restore/r.img"
  adb push backup/p5.img /data/nvx-restore/r.img && adb shell "dd if=/data/nvx-restore/r.img of=/dev/block/mmcblk1p5 bs=1048576 && sync && rm -f /data/nvx-restore/r.img"
  adb shell "rmdir /data/nvx-restore 2>/dev/null; reboot"
  ```
- **To stock Android 4.2.2** from the official inner OTA (`fatihVE_mehmet-ota-GMM04.UDC27-signed.zip`):
  Prepare a copy (`stock.zip`) where `META-INF/com/google/android/updater-script` has `assert(...)`, `format(...)`, `ifelse(...)`, `unmount("/cache")`, `delete(...)`, `run_program(...)` and `secured_*` lines removed, `bootlogo.bmp` targeted at `/dev/block/mmcblk1p7`, `"/system` replaced by `"/stock`, `mmcblk0` replaced by `mmcblk1`, and old `META-INF/*` signature files removed (only `updater-script` and `update-binary` kept). Then in TWRP:
  ```sh
  adb shell "for m in /sdcard /data /cache /system /system_root /vendor; do umount \$m 2>/dev/null; done"
  adb shell "F='-t ext4 -b 4096 -I 256 -O has_journal,extent,huge_file,flex_bg,uninit_bg,dir_nlink,extra_isize,^metadata_csum,^64bit -E nodiscard,lazy_itable_init=1'; mke2fs -F -q \$F -L system /dev/block/mmcblk1p9 && mke2fs -F -q \$F -L cache /dev/block/mmcblk1p8 && mke2fs -F -q \$F -L userdata /dev/block/mmcblk1p10"
  adb push stock.zip /tmp/stock.zip
  adb shell "rm -rf /tmp/sx && mkdir -p /tmp/sx && unzip -o -q /tmp/stock.zip META-INF/com/google/android/update-binary -d /tmp/sx && chmod 755 /tmp/sx/META-INF/com/google/android/update-binary && /tmp/sx/META-INF/com/google/android/update-binary 3 1 /tmp/stock.zip > /tmp/stock-install.log 2>&1"
  adb shell "mkdir -p /tmp/s4 && mount -t ext4 -o ro /dev/block/mmcblk1p9 /tmp/s4 && grep '^ro.build.version.release=' /tmp/s4/build.prop && umount /tmp/s4"
  adb shell "dd if=/dev/zero of=/dev/block/mmcblk1p2 bs=4096 count=256 && sync && rm -f /tmp/stock.zip"
  adb shell reboot
  ```
  `ro.build.version.release` must print `4.2.2`. On its first start, stock Android replaces TWRP on `p6` with the stock recovery.

## Windows USB driver (once)
With the tablet in fastboot mode, "Android 1.0" (`USB\VID_18D1&PID_0002`) appears in Device Manager.
The stock fastboot and the secondary U-Boot's fastboot use the same ID, so the driver is installed once.
Windows keeps a separate entry per serial (stock `SMDKEXYNOS-`, secondary U-Boot `SMDKEXYNOS-01`).
1. Zadig: Options → List All Devices → "Android 1.0" → WinUSB → Install.
2. Menu: Install → 6 "USB driver fix" (it asks for administrator rights). It sets the interface GUID that
   `fastboot.exe` looks for on every "Android 1.0" entry Windows knows. `fastboot devices` must now list
   the tablet. The install and restore scripts run it again by themselves when the secondary U-Boot appears
   as a new entry that fastboot does not see, and the menu runs it before step 4 if it is missing
   (Windows asks for administrator rights: answer Yes). By hand:
   `nvx.cmd usb-fix`.
   Old values are kept in `%LOCALAPPDATA%\nvx1\usb-fix-backup.txt`; menu Way back → 3 (or `nvx.cmd usb-fix -Undo`) puts them back.

## Warning: no `adb reboot recovery` on stock Android 4
On stock Android 4 that command leaves a request in MISC that the stock recovery never clears: the tablet
then shows "No command" at every start (leaving that loop needs the UART console). Enter the stock
recovery only with the keys: switched off, Power + Volume Up until the logo appears.

## Way back
- To what you had before: menu → Way back → 1 (you pick the backup folder), or
  `./nvx.sh restore --from-backup backup-<date> --apply` (Windows: `nvx.cmd restore --from-backup backup-<date> --apply`)
  This writes p9/p8/p6/p5 back from the folder and then erases /data (new ext4 the stock kernel can mount)
  and clears MISC; app data is not restored.
- To stock Android 4.2.2 (erases /data, about 10 minutes): menu → Way back, or
  `./nvx.sh restore --stock-zip fatihVE_mehmet-ota-GMM04.UDC27-signed.zip --apply`
  (Windows: `nvx.cmd restore --stock-zip ... --apply`). Start in fastboot or TWRP. The script starts
  TWRP from RAM, formats p9/p8/p10 without discard (TWRP's own wipe hangs on this eMMC), installs the
  official zip from TWRP and clears MISC. The stock recovery cannot do this: it has no `adb sideload`.
  At its first start stock Android replaces TWRP on p6 with the stock recovery.

## Security: ADB is ON
This build is a `user` build: no root, SELinux enforcing. **USB debugging (ADB) is enabled
by default.** A computer can only use it after someone taps "Allow" on the tablet's RSA prompt,
but anyone who gets that approval (or the tablet unlocked) can install apps, read shared
storage and take backups over USB. If the tablet is used by students or shared, turn it off:
Settings → System → Developer options → USB debugging. You use this software at your own risk.

## Known issues and tips

- **Installing an APK you downloaded:** in the Files app, do not open it from the "Downloads" view. Some sites send the file with a generic type, and that view then says "Can't open file". Open the device's internal storage instead, go to the `Download` folder and tap the APK there. Allow "install unknown apps" for Files when asked. Apps that are on F-Droid are easier to install from F-Droid.
- **Renaming in the Files app (landscape):** with the keyboard open, the name box is squeezed and the text you type is not visible. This is an Android 10 Files app issue on short landscape screens.
- **Sensors:** auto-rotate (accelerometer) and adaptive brightness (light sensor) work. The compass (HSCDTD008) has no driver yet. The light sensor sits behind a dark window, so readings are approximate.

## Optional: root (Magisk) and Google apps (LiteGapps)
Not part of this project. With the tablet in this project's Android and USB debugging allowed:
menu → Optional (it asks for the Magisk APK and the LiteGapps zip), or by hand:
- Linux: `./nvx.sh magisk Magisk-v31.1.apk --litegapps LiteGapps-core-....zip`
- Windows: `nvx.cmd magisk Magisk-v31.1.apk --litegapps LiteGapps-core-....zip`

The script installs the Magisk app and copies the boot image to Download as `boot.img`. On the tablet you tap: Magisk →
Install → "Select and Patch a File" → Download → `boot.img` → Let's go. The script takes the patched
image, writes it to p8 from TWRP (read-back check), restarts, and installs LiteGapps as a Magisk module
Magisk 31 no longer asks: while the script waits, grant Shell on the tablet
(Magisk → Superuser → + → Shell); the script goes on by itself (waits up to 5 minutes). Leave out `--litegapps` for root only. The patching itself
has to happen in the Magisk app: Magisk supports no unattended patching for a phone with a stock
recovery like this one. Never use `fastboot flash boot` in the stock fastboot: it writes p5.

**Register for Google Play** (the tablet is not Play-certified, so Google may block sign-in):
1. After LiteGapps is installed and the tablet has been online for a few minutes, read the GSF ID
   (menu → Optional → 3, or):
   `adb shell "su -c 'strings /data/data/com.google.android.gsf/databases/gservices.db | grep android_id'"`
   (Shell must be granted in Magisk → Superuser first). The digits right after `android_id` are the ID.
2. Open https://www.google.com/android/uncertified , sign in with the same Google account, enter the
   number, submit. Wait 10–30 minutes, restart the tablet, then sign in to the Play Store.

## Licences
Kernel: GPL-2.0. Android: Apache-2.0 and others. Firmware: Broadcom, extracted by you, not redistributed.
