# nvx for the General Mobile E-Tab 4

**[Türkçe](#türkçe)** · **[English](#english)** · [Detailed guide (English)](#detailed-guide-english) · [Tam Türkçe rehber: kurulum.txt](kurulum.txt) · [nvx project home](https://github.com/niyvex/nvx/blob/main/README.md)

Unofficial Android 10 (Go) for the General Mobile E-Tab 4 (Exynos 4412, codename `mehmet`, board `willow`):
Linux 7.1.1 kernel, TWRP 3.7.0_9 recovery and a small secondary U-Boot.
Not affiliated with General Mobile or the Ministry of National Education.

| | |
|---|---|
| Release | [`e-tab4-nvx1.3`](https://github.com/niyvex/nvx/releases/tag/e-tab4-nvx1.3) (Android open MTP + `drm_crtc` + 3 upstream `brcmfmac` fixes) |
| Android | 10 Go, build number `nvx1.3` (base `QP1A.190711.019`) |
| Kernel | `7.1.1-nvx1.3` (`CONFIG_USB_CONFIGFS_UEVENT=y`, `drm_crtc`, 3 `brcmfmac` fixes) |
| Recovery | TWRP `3.7.0_9-nvx1` (unchanged) |
| Works | display 60 Hz, touch, Wi-Fi, hotspot, Bluetooth (A2DP), sound, camera, mic, 720p hardware video, sleep, auto-rotate, light sensor, **Android MTP (file transfer)** |
| Not yet | compass, smooth 1080p video |
| Way back | stock Android 4.2.2, any time, from the official update zip |

> **Which tablet? / Hangi tablet?** Only the E-Tab 4 that charges through a **micro-USB port on the side**
> (codename `mehmet`). Do **not** install on E-Tab 4 or E-Tab 5 models with a **30-pin connector at the bottom**.
> Yalnız **yandan micro-USB ile şarj olan** E-Tab 4 (`mehmet`) içindir. **Alttan 30 pinli** E-Tab 4 ve
> E-Tab 5 modellerine **kurmayın**.

---

## Türkçe

### Bu nedir?
2014'ten kalan E-Tab 4 tabletler için resmî olmayan Android 10 (Go). Tabletin eMMC boot
alanındaki stok önyükleyiciye dokunulmaz; stok Android 4.2.2'ye her zaman dönülebilir.

### Başlamadan önce (5 kural)
1. Tablet **en az %50 şarjlı**. Orijinal ya da sağlam kısa kablo, **USB hub yok**, doğrudan bilgisayara.
2. Kurulum tabletteki **her şeyi siler**. Önce fotoğraf, video, belge ne varsa yedekleyin.
3. Kurulum sürerken kabloya dokunmayın, bilgisayarı uykuya sokmayın.
4. Sistem (p9) yazılırken ilerleme **~16 dakika %0'da** görünebilir. Donma değildir;
   kabloyu çekmeyin, **en fazla 20 dakika** bekleyin.
5. Paket klasörünün yolu kısa ve Türkçe karakter/boşluk içermeyen bir yer olsun (ör. `C:\etab4`).

### İndirilecekler
| Ne | Nereden |
|---|---|
| `E-Tab4-nvx1.3.zip` | [Sürüm sayfası `e-tab4-nvx1.3`](https://github.com/niyvex/nvx/releases/tag/e-tab4-nvx1.3) |
| platform-tools (adb, fastboot) | https://developer.android.com/tools/releases/platform-tools |
| Resmî E-Tab 4 güncelleme paketi | https://cdnvideo.eba.gov.tr/ETAB4/Yandan_sarjli_etab4.zip (topluluk paketi değil, yalnız bu) |
| Yalnız Windows: Zadig | https://zadig.akeo.ie |

`E-Tab4-nvx1.3.zip` ve diğer dosyaların SHA-256 değerleri sürüm sayfasındadır.

Wi-Fi/Bluetooth firmware'i bu depoda **yoktur**; kurulum betiği onu sizin bilgisayarınızda resmî
paketten çıkarır.

### Kurulum
Adım adım Türkçe rehber: [`kurulum.txt`](kurulum.txt) (aynı dosya indirilen paketin içinde de var).
Kısaca: paketi açın → `nvx.cmd` (Linux: `./nvx.sh`) → **1 Kurulum** → **5 Hepsini sırayla** →
resmî zip'i seçin → onay sorusuna `evet` yazın → "Devam için Enter" görünce bitti.

### nvx1 / nvx1.1 / nvx1.2'den güncelleme (veriler korunur)
Önceki bir nvx sürümü kuruluysa her şeyi baştan kurmanız gerekmez. Menü → **1 Kurulum** → **6 Yalnız sistemi güncelle**
(Windows'ta **1 → 7**). Hem Linux hem Windows 10/11'de doğrulandı. Sistem bölümü (p9: `system-10go-nvx1.3.img`) ve çekirdek (p8: `boot-7.1.1-nvx1.3.img`) güncellenir; uygulamalar, ayarlar ve fotoğraflar **korunur**. Betik önce eski p9 ve p8'in ilk 16 MiB'ını `backup-update-<tarih>` klasörüne yedekler. **Magisk / LiteGapps kuruluysa** açılış sonrası Magisk'i yeniden yükleyin (menü 4 → Magisk). **MTP için:** kabloyu takıp bildirim çubuğundan **"Dosya Aktarımı"** seçin.

> **Fastboot'a geçiş:** stok Android 4.2.2'de fastboot'a giren **tuş yolu yoktur** (Ses Kısma + Güç
> orada çalışmaz). Önce tablette Ayarlar → Tablet hakkında → "Derleme numarası"na 7 kez dokunun,
> Geliştirici seçenekleri → **USB hata ayıklama**'yı açın, USB'yi takıp izin sorusunu onaylayın.
> Menü tableti kendisi `adb reboot fastboot` ile fastboot'a alır (elle de çalıştırabilirsiniz).
> Ses Kısma + Güç yalnız nvx1 kuruluyken işe yarar: ikinci U-Boot'un BOOT MENU'sünü açar, oradan "Fastboot".

> **Sürücü hatası alırsanız** (fastboot tableti görmüyor): Zadig → Options → List All Devices →
> "Android 1.0" → WinUSB → Install Driver. Sonra menüde **1 → 6** (USB sürücü düzeltmesi), sonra **1 → 5**.

### Geri dönüş
- **Stok Android 4.2.2:** menü → 5 Geri dönüş → resmî zip (her şey silinir, ~10 dk).
- **Kurulumdan önceki hâl:** menü → 5 → 1 → `backup-<tarih>` klasörü. Bu yol da `/data`'yı siler ve
  yeniden biçimlendirir (yedekteki uygulama verisi geri gelmez). Stok açılışta yine takılırsa tablet
  kapalıyken **Güç + Ses Açma** → stok kurtarma → *wipe data/factory reset*.
- Stok Android 4'te **`adb reboot recovery` kullanmayın** (tablet "Komut yok" döngüsüne girer).
- `backup-<tarih>` klasörünü saklayın ama **kimseyle paylaşmayın** (stok yazılım + cihaza özel bilgi).

### İsteğe bağlı: root ve Google uygulamaları
Bu projenin parçası değildir; dosyaları burada **dağıtılmaz**, yalnız resmî sayfalarına bağlantı verilir.
- Magisk: https://github.com/topjohnwu/Magisk/releases (denenen 31.1)
- LiteGapps (Android 10, arm, core): https://sourceforge.net/projects/litegapps/files/litegapps/arm/29/core/
  (yedek: https://litegapps.github.io/download.html). **Bedeli:** ~100-160 MB daha az boş RAM ve daha çok pil.
- Google Play "sertifikasız cihaz": GSF kimliğini menü → 4 → 3 ile okuyun ve
  https://www.google.com/android/uncertified adresine kaydedin.
  **GSF kimliğinizi, ekran görüntülerini ve `logs/` klasörünü paylaşmayın.**
- Kayıt için Magisk'te "Kabuk/Shell"e verilen kalıcı root iznini **kayıt bitince geri alın**:
  o izin açıkken USB'ye takan herkes root olur.

### Güvenlik
USB hata ayıklama (ADB) varsayılan **açık**. Tablet paylaşılıyorsa veya öğrenciler kullanıyorsa:
Ayarlar → Sistem → Geliştirici seçenekleri → USB hata ayıklama → kapat.

**İmza anahtarı:** nvx1 ve nvx1.1, AOSP'nin herkese açık **test anahtarlarıyla** (test-keys) imzalıdır. Bu anahtarı
herkes bilir; onunla imzalanmış bir uygulama sistem yetkisi alabilir. Bu yüzden yalnız güvendiğiniz
kaynaklardan (F-Droid, Google Play, geliştiricinin kendi sayfası) uygulama kurun; bilinmeyen APK kurmayın.
Sonraki sürüm (nvx2) projenin kendi gizli anahtarlarıyla imzalanacak.

Garanti yoktur. Kullanım sizin sorumluluğunuzdadır.

---

## English

### What is this?
Unofficial Android 10 (Go) for the 2014-era E-Tab 4. The stock boot loader in the eMMC boot area is
not changed; you can go back to stock Android 4.2.2 at any time.

### Before you start
1. Battery **at least 50 %**. Original or a good short cable, **no USB hub**.
2. Installing **erases everything** on the tablet. Back up your files first.
3. Do not touch the cable and do not let the computer sleep during the install.
4. While the system partition (p9) is written, progress may stay at **0 % for about 16 minutes**.
   It is not frozen: do not unplug, wait **up to 20 minutes**.
5. Extract the package to a short path without spaces or non-ASCII letters (e.g. `C:\etab4`).

### Quick install
Download `E-Tab4-nvx1.3.zip` from the [release page](https://github.com/niyvex/nvx/releases/tag/e-tab4-nvx1.3)
(SHA-256 on the release page), platform-tools and the official update zip (links in [Downloads](#downloads)). Then: extract → `nvx.cmd`
(Linux `./nvx.sh`) → **1 Install** → **5 All in order** → pick the official zip → type `yes` → done when you
see "press Enter". Everything else (fastboot entry, Windows driver, way back, security, test-keys) is in the
detailed guide below.

### Updating from nvx1 / nvx1.1 / nvx1.2 (data kept)
If an earlier nvx build is installed you do not need a full install. Menu → **1 Install** → **6 Update the system
only** (Windows: **1 → 7**, **experimental**: tested on a tablet from Linux, not yet tried on Windows). Both `p9` (`system-10go-nvx1.3.img`) and `p8` (`boot-7.1.1-nvx1.3.img`) are updated; apps, settings and photos are **kept**. The script first backs up the old `p9` and the first 16 MiB of `p8` to `backup-update-<date>`. **If Magisk / LiteGapps are installed**, reinstall Magisk after reboot (menu 4 → Magisk). **For MTP:** plug in the USB cable and choose **"File Transfer"** from the USB notification.

---

## Detailed guide (English)

## Downloads
Required:
| What | Where | File |
|---|---|---|
| This release | [release page `e-tab4-nvx1.3`](https://github.com/niyvex/nvx/releases/tag/e-tab4-nvx1.3) | `E-Tab4-nvx1.3.zip` (SHA-256 on the release page) |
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
| `E-Tab4-nvx1.1.zip` (Linux: `E-Tab4-nvx1.1.tar.xz`) | Right-click → "Extract here" or "Extract to folder", anywhere you like. Everything runs from that folder: double-click `nvx.cmd` (Linux: run `./nvx.sh` in a terminal). |
| platform-tools zip | Extract it anywhere and add that folder to the user `Path` (Linux: your distribution's `adb`/`fastboot` packages also work). |
| `Yandan_sarjli_etab4.zip`, Magisk APK, LiteGapps zip | Do **not** extract. Keep them anywhere (the package's `downloads` folder is handy). The menu asks for each file with a file dialog. |

Release files (pick one way, SHA-256 of each is on the release page):
| File | What |
|---|---|
| `E-Tab4-nvx1.1.zip` | full package: images, scripts, guides, `SHA256SUMS` |
| `E-Tab4-nvx1.1.tar.xz` | the same for Linux |

Contents of the package folder `E-Tab4-nvx1.1` (images whose name ends in `-nvx1` did not change in nvx1.1):
| File | What it is |
|---|---|
| `twrp-3.7.0_9-nvx1.img` | TWRP 3.7.0_9 recovery (p6) |
| `bl02-v3-nvx1.img` | secondary U-Boot, version 3 (p5) |
| `bl02-ram-nvx1.img` | the same U-Boot built to stay in its fastboot; only started from RAM during install/restore, never written |
| `boot-7.1.1-nvx1.3.img` | Linux 7.1.1-nvx1.3 kernel + ramdisk (p8) |
| `system-10go-nvx1.3.img` | Android 10 Go system with FunctionFS MTP (p9) |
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
from the extracted `E-Tab4-nvx1.1` folder (replace `mmcblk1` with `mmcblk0` if your tablet enumerates the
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
adb push system-10go-nvx1.1.img  /data/stage/system.img
adb push boot-7.1.1-nvx1.3.img /data/stage/boot.img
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

**Signing keys:** nvx1 and nvx1.1 are signed with AOSP's public **test keys** (test-keys). Everybody has these keys;
an app signed with them can get system privileges. Install apps only from sources you trust (F-Droid,
Google Play, the developer's own page) and no unknown APKs. The next release (nvx2) will be signed with
the project's own private keys.

## Known issues and tips

- **Fixed in nvx1.1:** Facebook Lite (and other apps that use home-screen widgets) crashed at start because Android Go leaves out the app widget service; the Files app now shows "Internal storage" without the menu option; apps that have no launcher icon (for example Google's package verifier from LiteGapps) no longer get an automatic icon.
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
Full table, source archives and build steps: [project README](https://github.com/niyvex/nvx/blob/main/README.md#licences-and-sources),
[THIRD_PARTY.md](https://github.com/niyvex/nvx/blob/main/devices/general-mobile-e-tab4/THIRD_PARTY.md), [BUILDING.md](https://github.com/niyvex/nvx/blob/main/BUILDING.md), [SOURCES.md](https://github.com/niyvex/nvx/blob/main/SOURCES.md).
Security issues: [SECURITY.md](https://github.com/niyvex/nvx/blob/main/SECURITY.md).
