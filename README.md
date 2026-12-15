# nvx: Android 10 for the General Mobile E-Tab 4

**[Türkçe](#türkçe)** · **[English](#english)**

Unofficial Android 10 (Go) for the General Mobile E-Tab 4 (Exynos 4412, codename `mehmet`,
board `willow`): Linux 7.1.1 kernel, TWRP 3.7.0_9 recovery and a small secondary U-Boot.
Maintained by **NIYVEX**. Not affiliated with General Mobile or the Ministry of National Education.

| | |
|---|---|
| Android | 10 Go, build number `nvx1` (base `QP1A.190711.019.nvx1`) |
| Kernel | `7.1.1-nvx1` |
| Recovery | TWRP `3.7.0_9-nvx1` |
| Works | display 60 Hz, touch, Wi-Fi, hotspot, Bluetooth (A2DP), sound, camera, mic, 720p hardware video, sleep, auto-rotate, light sensor |
| Not yet | compass, smooth 1080p video |
| Way back | stock Android 4.2.2, any time, from the official update zip |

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
| `E-Tab4-nvx1.zip` | bu deponun [Releases](../../releases) sayfası (SHA-256 ve VirusTotal bağlantısı orada) |
| platform-tools (adb, fastboot) | https://developer.android.com/tools/releases/platform-tools |
| Resmî E-Tab 4 güncelleme paketi | https://cdnvideo.eba.gov.tr/ETAB4/Yandan_sarjli_etab4.zip (topluluk paketi değil, yalnız bu) |
| Yalnız Windows: Zadig | https://zadig.akeo.ie |

Wi-Fi/Bluetooth firmware'i bu depoda **yoktur**; kurulum betiği onu sizin bilgisayarınızda resmî
paketten çıkarır.

### Kurulum
Adım adım Türkçe rehber: [`devices/general-mobile-e-tab4/kurulum.txt`](devices/general-mobile-e-tab4/kurulum.txt).
Kısaca: paketi açın → `nvx.cmd` (Linux: `./nvx.sh`) → **1 Kurulum** → **5 Hepsini sırayla** →
resmî zip'i seçin → onay sorusuna `evet` yazın → "Devam için Enter" görünce bitti.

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

**İmza anahtarı:** nvx1, AOSP'nin herkese açık **test anahtarlarıyla** (test-keys) imzalıdır. Bu anahtarı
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

### Downloads
| What | Where |
|---|---|
| `E-Tab4-nvx1.zip` | [Releases](../../releases) of this repository (SHA-256 and VirusTotal link there) |
| platform-tools (adb, fastboot) | https://developer.android.com/tools/releases/platform-tools |
| Official E-Tab 4 update zip | https://cdnvideo.eba.gov.tr/ETAB4/Yandan_sarjli_etab4.zip (only this one, not community packages) |
| Windows only: Zadig | https://zadig.akeo.ie |

Wi-Fi/Bluetooth firmware is **not** in this repository; the script extracts it on your computer
from the official zip.

### Install
Full guide: [`devices/general-mobile-e-tab4/README.md`](devices/general-mobile-e-tab4/README.md).
Short: extract → `nvx.cmd` (Linux `./nvx.sh`) → **1 Install** → **5 All in order** → pick the
official zip → type `yes` → done when you see "press Enter".

> **If you get a driver error** (fastboot does not see the tablet): Zadig → Options → List All
> Devices → "Android 1.0" → WinUSB → Install Driver. Then menu **1 → 6** (USB driver fix), then **1 → 5**.

> **Entering fastboot:** stock Android 4.2.2 has **no key combination** for fastboot (Volume Down + Power
> does not work there). On the tablet: Settings → About tablet → tap "Build number" 7 times, then
> Developer options → **USB debugging** on; plug in USB and accept the prompt. The menu then runs
> `adb reboot fastboot` itself (you can also run it by hand). Volume Down + Power only works once nvx1
> is installed: it opens the secondary U-Boot's BOOT MENU, choose "Fastboot" there.

### Way back
- **Stock Android 4.2.2:** menu → 5 Way back → official zip (erases everything, ~10 min).
- **What you had before:** menu → 5 → 1 → your `backup-<date>` folder. This also erases and re-formats
  `/data` (app data in the backup does not come back). If stock Android still fails to start, power off,
  hold **Power + Volume Up** → stock recovery → *wipe data/factory reset*.
- Never run `adb reboot recovery` on stock Android 4 (the tablet loops on "No command").
- Keep `backup-<date>`, but **never share it** (stock software and device-specific data).

### Optional: root and Google apps
Not part of this project and **not redistributed** here; links to the official pages only.
- Magisk: https://github.com/topjohnwu/Magisk/releases (tested 31.1)
- LiteGapps (Android 10, arm, core): https://sourceforge.net/projects/litegapps/files/litegapps/arm/29/core/
  (fallback https://litegapps.github.io/download.html). **Cost:** ~100-160 MB less free RAM, more battery use.
- Google Play "uncertified device": read the GSF ID (menu → 4 → 3) and register it at
  https://www.google.com/android/uncertified . **Do not share your GSF ID, screenshots of it or the `logs/` folder.**
- Revoke Magisk's permanent root grant to Shell once registration is done: while it is on,
  anyone with a USB cable has root.

### Security
USB debugging (ADB) is **on** by default. If the tablet is shared or used by students, turn it off:
Settings → System → Developer options → USB debugging.

**Signing keys:** nvx1 is signed with AOSP's public **test keys** (test-keys). Everybody has these keys;
an app signed with them can get system privileges. Install apps only from sources you trust (F-Droid,
Google Play, the developer's own page) and no unknown APKs. The next release (nvx2) will be signed with
the project's own private keys.

No warranty. Use at your own risk.

---

## Licences and sources
| Component | Licence | Source |
|---|---|---|
| Scripts and documentation in this repository | GPL-2.0 ([LICENSE](LICENSE)) | this repository |
| Android-side files in `devices/*/source/android/` (HALs, overlays, keyboard layouts) | Apache-2.0 ([text](devices/general-mobile-e-tab4/source/android/LICENSE)), like the AOSP tree they extend | this repository |
| Linux 7.1.1 + board changes (main and TWRP kernels) | GPL-2.0 | release assets `linux-7.1.1-*-source.tar.xz` + `.config` in `devices/general-mobile-e-tab4/source/` |
| U-Boot 2026.10 + board changes (secondary boot loader) | GPL-2.0+ | release asset `u-boot-bl02-source.tar.xz` |
| TWRP 3.7.0_9 | Apache-2.0 / GPL parts | project list with commits and our patches: `source/twrp-userspace/` |
| AOSP Android 10 (`android-10.0.0_r47`) | Apache-2.0 and others (NOTICE inside the image) | https://android.googlesource.com + our changes in `source/android/` |
| Mesa (Lima), libdrm | MIT | upstream, unmodified; recipe in `source/android/mesa-build/` |
| FREE Browser 3.6 (unmodified) | GPL-3.0-only | https://github.com/woheller69/browser |
| F-Droid 2.0.3 (unmodified) | GPL-3.0-or-later | https://gitlab.com/fdroid/fdroidclient |
| Unmodified GPL/LGPL parts of TWRP and AOSP (e2fsprogs, dosfstools, libblkid, iptables, iproute2, dnsmasq, f2fs-tools, gptfdisk, libcore/OpenJDK, …), FREE Browser, F-Droid | GPL / LGPL | release asset `gpl-third-party-source.tar.xz` (exact revisions listed in its `README.txt`) |
| `s5p-mfc.fw`, `regulatory.db` | linux-firmware / ISC | downloaded from kernel.org, checked by SHA-256 |
| Broadcom Wi-Fi/BT firmware, NVRAM, stock images | proprietary | **not included**; extracted by you from the official zip |

The GPL source of every binary is attached to the **same release** as the binary. How to build: [BUILDING.md](BUILDING.md).
Security issues: [SECURITY.md](SECURITY.md).
Licence scope: everything in this repository is GPL-2.0 ([LICENSE](LICENSE)) except `devices/*/source/android/`, which is Apache-2.0. A file with its own licence header keeps that licence; `aosp-changes.patch` changes AOSP files under their original licences.
Details: [`devices/general-mobile-e-tab4/THIRD_PARTY.md`](devices/general-mobile-e-tab4/THIRD_PARTY.md).

## Credits
This work stands on: the Linux kernel and its Exynos 4 maintainers, Das U-Boot, TeamWin (TWRP),
AOSP, Mesa/Lima, Replicant (Exynos 4 graphics work), LineageOS (device-firmware extraction approach),
FREE Browser, F-Droid, Magisk, LiteGapps, Zadig/libwdi, postmarketOS and the exynos4-mainline kernel tree,
and the E-Tab 4 postmarketOS port (19atlas, V6lhost and contributors), whose device tree is the base of ours.
Full list with licences and links: [SOURCES.md](SOURCES.md).

## Disclaimer
"General Mobile" and "E-Tab 4" are used only to name the device. This project is not affiliated with,
endorsed by or supported by General Mobile, the device's other makers or the Ministry of National
Education (MEB/FATİH). No warranty. You use it at your own risk.
