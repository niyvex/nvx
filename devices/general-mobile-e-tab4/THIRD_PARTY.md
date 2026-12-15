# General Mobile E-Tab 4: third-party components and sources

Release `e-tab4-nvx1`. "Asset" = file attached to that GitHub release; "repo" = this folder.

| Component | Licence | Binary | Exact source |
|---|---|---|---|
| Linux 7.1.1 + board changes (main kernel) | GPL-2.0 | `boot-7.1.1-nvx1.img` | asset `linux-7.1.1-nvx1-source.tar.xz`, repo `source/linux-7.1.1-nvx1.config`; the appended device tree is `arch/arm/boot/dts/samsung/exynos4412-gm-mehmet-nvx1.dts` in that tree |
| Linux 7.1.1 + board changes (TWRP kernel) | GPL-2.0 | kernel in `twrp-3.7.0_9-nvx1.img` | asset `linux-7.1.1-twrp-source.tar.xz`, repo `source/linux-7.1.1-twrp.config` (built-in initramfs = the TWRP ramdisk) |
| U-Boot 2026.10 + board changes (secondary boot loader) | GPL-2.0+ | `bl02-v3-nvx1.img`, `bl02-ram-nvx1.img` | asset `u-boot-bl02-source.tar.xz`, repo `source/u-boot-bl02.config` (`bl02-ram`: `source/u-boot-bl02-ram.config`, the same plus `CONFIG_NVJ_TEST_FASTBOOT=y`) |
| TWRP 3.7.0_9 (twrp-9.0 minimal manifest, android-9.0.0_r47 base) | Apache-2.0; GPL/LGPL parts in the image: e2fsprogs, dosfstools, libblkid (source in asset `gpl-third-party-source.tar.xz`) | ramdisk of `twrp-3.7.0_9-nvx1.img` | repo `source/twrp-userspace/`: `projects.tsv` (all 222 projects with commit and remote), `patches/` (our 4 changes), `device/general_mobile/mehmet/`, `build-scripts/` |
| AOSP Android 10 (android-10.0.0_r47) | Apache-2.0 and others (NOTICE in the image) | `system-10go-nvx1.img` | https://android.googlesource.com tag android-10.0.0_r47; our changes in repo `source/android/`: `aosp-changes.patch` (changed files), `new-files/` (added files), `device/nvx/willow/` (device tree) |
| Mesa 27.0.0-devel 4be9918e (Lima), libdrm 2.4.134 | MIT | prebuilt libraries in `system-10go-nvx1.img` | upstream, unmodified; build recipe in repo `source/android/mesa-build/` |
| drm_hwcomposer, minigbm | Apache-2.0 / BSD | `system-10go-nvx1.img` | AOSP r47 + `source/android/aosp-changes.patch` |
| FREE Browser 3.6, unmodified | GPL-3.0-only | `system-10go-nvx1.img` | https://github.com/woheller69/browser tag V3.6; copy in asset `gpl-third-party-source.tar.xz` |
| F-Droid client 2.0.3, unmodified | GPL-3.0-or-later | `system-10go-nvx1.img` | https://gitlab.com/fdroid/fdroidclient tag 2.0.3; copy in asset `gpl-third-party-source.tar.xz` |
| Unmodified GPL/LGPL AOSP parts: dnsmasq, iptables, iproute2, f2fs-tools, gptfdisk, e2fsprogs, libcap, libexif, libnl, libfec, libcore (OpenJDK) | GPL / LGPL | `system-10go-nvx1.img` | asset `gpl-third-party-source.tar.xz` (exact revisions in its `README.txt`) |
| `regulatory.db` | ISC (wireless-regdb) | main kernel | https://git.kernel.org/pub/scm/linux/kernel/git/wens/wireless-regdb.git |

How to build: [`BUILDING.md`](../../BUILDING.md).

Rebuild check (2026-12-11): the TWRP kernel and U-Boot sources above rebuild byte-identical
`zImage`/`u-boot.bin`; the device trees compile byte-identical to the ones in the images; the main
kernel rebuilds with the same code (all symbols and sizes equal; only the version stamp differs).

Not included and not redistributed: Broadcom Wi-Fi/Bluetooth firmware and NVRAM, stock images,
stock boot loader, TrustZone firmware. You take Wi-Fi/Bluetooth firmware from your own official
update zip (`nvx.sh firmware` / `nvx.cmd firmware`); `s5p-mfc.fw` is downloaded from linux-firmware and
checked by SHA-256.

"General Mobile" and "E-Tab 4" are used only to name the device. nvx is not affiliated with
General Mobile.
