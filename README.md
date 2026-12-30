# nvx

Unofficial, open source Android builds for old tablets that no longer get updates: a current Linux
kernel, TWRP recovery and, where the stock boot loader needs it, a small secondary U-Boot.
The stock boot loader is never changed, and every device guide includes the way back to stock software.
Maintained by **NIYVEX**.

**Türkçe:** Güncelleme almayan eski tabletler için resmî olmayan, açık kaynak Android sürümleri.
Kurulum rehberi, indirme bağlantıları ve uyarılar her cihazın kendi sayfasındadır (aşağıdaki tablo).

## Supported devices / Desteklenen cihazlar

| Device / Cihaz | Android | Latest release / Son sürüm | Guide / Rehber |
|---|---|---|---|
| General Mobile E-Tab 4 (side micro-USB charging, `mehmet`) / yandan micro-USB şarjlı | 10 Go | [`e-tab4-nvx1.1`](https://github.com/niyvex/nvx/releases/tag/e-tab4-nvx1.1) | **[devices/general-mobile-e-tab4](devices/general-mobile-e-tab4/)** (EN + TR) |
| General Mobile E-Tab 5 (MediaTek MT6592, 2 GB RAM) | 15 (LineageOS 22.2) | [`e-tab5-nvx1`](https://github.com/niyvex/nvx/releases/tag/e-tab5-nvx1) | **[devices/general-mobile-e-tab5](devices/general-mobile-e-tab5/)** (EN + TR) |

Install only the build made for your exact model. Read the device guide before you start; it lists
model checks, downloads, SHA-256 values and how to go back.
Yalnız kendi modelinize ait sürümü kurun; başlamadan önce cihaz rehberini okuyun.

## Repository layout
| Path | What |
|---|---|
| [`devices/<brand-model>/`](devices/) | per-device guide (`README.md`), install scripts, sources/configs, release notes |
| [`docs/`](docs/README.md) | how an nvx install works in general |
| [`tools/`](tools/README.md) | release helper scripts |
| [BUILDING.md](BUILDING.md) | how to build kernels, U-Boot, TWRP and Android from source |
| [SOURCES.md](SOURCES.md) | upstream projects this work uses, with licences and links |
| [SECURITY.md](SECURITY.md) | how to report a security issue |

Binaries (images, install packages, source archives) are published only as GitHub release assets.

## General warnings
- Installing erases everything on the device. Back up first.
- Builds are unofficial and come with **no warranty**; you use them at your own risk.
- Current builds may be signed with AOSP's public test keys; each device guide says so where it applies.
  Install apps only from sources you trust.
- USB debugging (ADB) may be on after install; turn it off on shared or school devices.
- Proprietary firmware is never redistributed here; the scripts extract it on your computer from the
  device's official update file.

## Licences and sources

### This repository
| Component | Licence | Source |
|---|---|---|
| Scripts and documentation in this repository | GPL-2.0 ([LICENSE](LICENSE)) | this repository |
| Android-side files in `devices/*/source/android/` (HALs, overlays, keyboard layouts) | Apache-2.0 ([text](devices/general-mobile-e-tab4/source/android/LICENSE)), like the AOSP tree they extend | this repository |
| `devices/general-mobile-e-tab5/ilk-twrp.py` (writes TWRP over USB for the first time) | GPL-3.0 | this repository |

### E-Tab 4
| Component | Licence | Source |
|---|---|---|
| Linux 7.1.1 + board changes (main and TWRP kernels) | GPL-2.0 | release assets `linux-7.1.1-*-source.tar.xz` + `.config` in `devices/general-mobile-e-tab4/source/` |
| U-Boot 2026.10 + board changes (secondary boot loader) | GPL-2.0+ | release asset `u-boot-bl02-source.tar.xz` |
| TWRP 3.7.0_9 | Apache-2.0 / GPL parts | project list with commits and my patches: `source/twrp-userspace/` |
| AOSP Android 10 (`android-10.0.0_r47`) | Apache-2.0 and others (NOTICE inside the image) | https://android.googlesource.com + my changes in `source/android/` |
| Mesa (Lima), libdrm | MIT | upstream, unmodified; recipe in `source/android/mesa-build/` |
| FREE Browser 3.6 (unmodified) | GPL-3.0-only | https://github.com/woheller69/browser |
| F-Droid 2.0.3 (unmodified) | GPL-3.0-or-later | https://gitlab.com/fdroid/fdroidclient |
| Unmodified GPL/LGPL parts of TWRP and AOSP (e2fsprogs, dosfstools, libblkid, iptables, iproute2, dnsmasq, f2fs-tools, gptfdisk, libcore/OpenJDK, …), FREE Browser, F-Droid | GPL / LGPL | release asset `gpl-third-party-source.tar.xz` (exact revisions listed in its `README.txt`) |
| `s5p-mfc.fw`, `regulatory.db` | linux-firmware / ISC | downloaded from kernel.org, checked by SHA-256 |
| Broadcom Wi-Fi/BT firmware, NVRAM, stock images | proprietary | **not included**; extracted by you from the official zip |

### E-Tab 5
| Component | Licence | Source |
|---|---|---|
| Linux 7.3.10 + board changes (Android and TWRP kernels), based on [linux-etab5](https://github.com/sepkov/linux-etab5) by Furkan Sonkaya | GPL-2.0 | release assets `E-Tab5-linux-7.3.10-*-source.tar.xz` + `.config` in `devices/general-mobile-e-tab5/source/kernel/` |
| MediaTek Wi-Fi/Bluetooth driver, from [BPI-Router-Linux](https://github.com/frank-w/BPI-Router-Linux) by Frank Wunderlich | GPL-2.0 | in the kernel source above |
| LineageOS 22.2 (Android 15) | Apache-2.0 and others (NOTICE inside the image) | https://github.com/LineageOS + commits, patches and device tree in `source/android/` |
| Mesa 24.3.4 (Lima), with my patches | MIT | `source/android/projects.tsv` and `patches/` |
| TWRP 3.7.1 | Apache-2.0 / GPL parts | commits, patches and device tree in `source/twrp/` |
| Unmodified GPL/LGPL parts of LineageOS and TWRP | GPL / LGPL | release asset `E-Tab5-gpl-third-party-source.tar.xz` (exact revisions listed in its `README.txt`) |
| MediaTek Wi-Fi/Bluetooth firmware, stock images | proprietary | **not included**; the script takes the firmware from your tablet or the official EBA package |


The GPL source of every binary is attached to the **same release** as the binary. How to build: [BUILDING.md](BUILDING.md).
Security issues: [SECURITY.md](SECURITY.md).
Licence scope: everything in this repository is GPL-2.0 ([LICENSE](LICENSE)) except `devices/*/source/android/`, which is Apache-2.0. A file with its own licence header keeps that licence; `aosp-changes.patch` changes AOSP files under their original licences.
Details: [E-Tab 4](devices/general-mobile-e-tab4/THIRD_PARTY.md), [E-Tab 5](devices/general-mobile-e-tab5/THIRD_PARTY.md).

## Credits
This work stands on: the Linux kernel and its Exynos 4 maintainers, Das U-Boot, TeamWin (TWRP),
AOSP, Mesa/Lima, Replicant (Exynos 4 graphics work), LineageOS (device-firmware extraction approach),
FREE Browser, F-Droid, Magisk, LiteGapps, Zadig/libwdi, postmarketOS and the exynos4-mainline kernel tree,
and the E-Tab 4 postmarketOS port (19atlas, V6lhost and contributors), whose device tree is the base of mine;
for the E-Tab 5, Furkan Sonkaya's MT6592 mainline port (https://github.com/sepkov/linux-etab5) and
Frank Wunderlich's MediaTek Wi-Fi/Bluetooth work (https://github.com/frank-w/BPI-Router-Linux).
Full list with licences and links: [SOURCES.md](SOURCES.md).

## Disclaimer
"General Mobile", "E-Tab 4" and "E-Tab 5" are used only to name the device. This project is not affiliated with,
endorsed by or supported by General Mobile, the device's other makers or the Ministry of National
Education (MEB/FATİH). No warranty. You use it at your own risk.
