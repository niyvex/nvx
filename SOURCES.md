# Sources and attribution

Everything nvx builds on, with licence and where it came from. Binaries and their exact GPL
sources are listed per device in [`devices/general-mobile-e-tab4/THIRD_PARTY.md`](devices/general-mobile-e-tab4/THIRD_PARTY.md).
"Used" = code or data from it is in a release file. "Reference" = read for research only; nothing copied.

## Used in release files

| Project | Licence | Upstream | What nvx uses |
|---|---|---|---|
| Linux, Exynos 4 mainline tree `v7.1.1-exynos4` (exynos4-mainline, packaged by postmarketOS as `linux-postmarketos-exynos4` 7.1.1-r1) | GPL-2.0 | https://gitlab.com/exynos4-mainline/linux (commit `3b51b9a62678`) | Base of both kernels; nvx board changes on top |
| postmarketOS pmaports (`linux-postmarketos-exynos4` APKBUILD and config) | MIT (pmaports), config under GPL-2.0 with the kernel | https://gitlab.nura.eco/nura/pmaports (commit `94b3859217f4`) | Starting kernel `.config`, then changed by nvx |
| gm-mehmet-pmos, E-Tab 4 postmarketOS port (19atlas, V6lhost, Ege Öz and contributors) | repo GPL-3.0; device tree `(GPL-2.0+ OR BSD-3-Clause)`, © 2026 V6lhost | https://github.com/19atlas/gm-mehmet-pmos (commit `9a4ac5ca7317`) | `exynos4412-gm-mehmet.dts` is the base of every nvx Linux device tree (kept unchanged with its notice in the kernel source assets; the `-power-v6` and `-nvx1` trees are derived from it, GPL-2.0 option); compatible strings and memory node in the U-Boot tree |
| Vendor kernel 3.0 for the device (General Mobile / Samsung GPL release) | GPL-2.0 | vendor GPL source package | AS0260 camera init and mode tables in `drivers/media/i2c/as0260_regs.h` |
| Das U-Boot v2026.10 | GPL-2.0+ | https://github.com/u-boot/u-boot (commit `5508406582f6`) | Secondary boot loader (BL02); board files follow the TRATS2 layout |
| AOSP `android-10.0.0_r47` | Apache-2.0 and others (NOTICE in image) | https://android.googlesource.com | System image, AOSP apps, LatinIME (nvx adds Turkish Q/F layouts, Apache-2.0) |
| TWRP 3.7.0_9 (twrp-9.0 minimal manifest) | Apache-2.0 / GPL parts | https://github.com/TeamWin , OmniROM (https://github.com/omnirom), AOSP 9.0.0_r47; full list in `source/twrp-userspace/projects.tsv` | Recovery userspace |
| Mesa (Lima) `4be9918e60b7`, libdrm 2.4.134 | MIT | https://gitlab.freedesktop.org/mesa/mesa , https://gitlab.freedesktop.org/mesa/drm | GPU driver, unmodified |
| drm_hwcomposer, minigbm | Apache-2.0 / BSD-3-Clause | https://android.googlesource.com/platform/external/drm_hwcomposer , .../minigbm | Display composition, buffer allocation |
| linux-firmware (`s5p-mfc.fw`) | redistributable, see its `LICENCE.*` | https://gitlab.com/kernel-firmware/linux-firmware | Downloaded at install time, SHA-256 checked |
| wireless-regdb (`regulatory.db`) | ISC | https://git.kernel.org/pub/scm/linux/kernel/git/wens/wireless-regdb.git | Built into the kernel |
| FREE Browser 3.6 | GPL-3.0-only | https://github.com/woheller69/browser | Shipped unmodified |
| F-Droid client 2.0.3 | GPL-3.0-or-later | https://gitlab.com/fdroid/fdroidclient | Shipped unmodified |
| Busybox, Dropbear, Buildroot | GPL-2.0 / MIT | https://busybox.net , https://github.com/mkj/dropbear , https://buildroot.org | Test ramdisks only; not in the release images |

## Used in release files: E-Tab 5

| Project | Licence | Upstream | What nvx uses |
|---|---|---|---|
| linux-etab5, MT6592 / E-Tab 5 mainline port by Furkan Sonkaya (`sepkov`) | GPL-2.0 | https://github.com/sepkov/linux-etab5 | 24 commits under our E-Tab 5 kernel: clocks, pinctrl, SMP, USB PHY, PMIC wrapper, thermal, device trees |
| BPI-Router-Linux by Frank Wunderlich (`frank-w`) | GPL-2.0 | https://github.com/frank-w/BPI-Router-Linux (branch `7.4-mt6625l`) | MediaTek CONSYS Wi-Fi/Bluetooth driver, adapted to MT6592 |
| mt6592-hulkbuster (vendor kernel 3.4) | GPL-2.0 | https://github.com/sepkov/mt6592-hulkbuster | Hardware reference: registers, voltages, display and audio settings |
| LineageOS 22.2 | Apache-2.0 and others | https://github.com/LineageOS | Android system; full project list in the device's `source/android/projects.tsv` |
| TWRP 3.7.1 (twrp-12.1) | Apache-2.0 / GPL parts | https://github.com/TeamWin | Recovery |
| mtkclient by B. Kerler | GPL-3.0 | https://github.com/bkerler/mtkclient | Protocol reference for `ilk-twrp.py` (GPL-3.0), which writes TWRP over USB for the first time |

## Not shipped, downloaded by the user

| Project | Licence | Where |
|---|---|---|
| Android platform-tools (adb, fastboot) | Apache-2.0 / Google terms | https://developer.android.com/tools/releases/platform-tools |
| Zadig / libwdi (Windows USB driver) | GPL-3.0 / LGPL | https://zadig.akeo.ie |
| Magisk | GPL-3.0 | https://github.com/topjohnwu/Magisk |
| LiteGapps | own terms; Google apps are proprietary | https://litegapps.github.io |
| Official E-Tab 4 update zip (Wi-Fi/BT firmware is extracted from it on your computer) | proprietary | publisher's official address, see the device README |

## Reference only (read, nothing copied)

- LineageOS device and hardware trees: `android_device_samsung_{i9300,n5110,n7100,kona-common}`,
  `android_hardware_samsung`, `android_hardware_samsung_slsi-cm_exynos` (https://github.com/LineageOS),
  and the LineageOS 17.1 n8010 / smdk4412-common trees by html6405
  (https://github.com/html6405/android_device_samsung_n8010, `..._smdk4412-common`). The vendor
  firmware extraction approach follows LineageOS.
- U-Boot for Exynos 4 "midas" boards by fourkbomb (https://github.com/fourkbomb/u-boot, 2020.01).
- 19atlas E-Tab 4 U-Boot port (2026.07): compared only; no file or value copied.
- postmarketOS pmbootstrap and documentation (https://gitlab.postmarketos.org).
- Replicant: Exynos 4 graphics work.
- Linux and U-Boot mailing list threads cited in the build notes.

Thanks to all of these people. If you are an author listed here and something is missing or wrong,
please open an issue.

## Trademarks

"General Mobile" and "E-Tab 4" are used only to name the device. nvx is not affiliated with
General Mobile, Samsung, Google or the Ministry of National Education (MEB/FATİH).
