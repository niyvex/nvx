# General Mobile E-Tab 5: third-party components and sources

Release `e-tab5-nvx1`. "Asset" = file attached to that GitHub release.

| Component | Licence | Where the exact source is |
|---|---|---|
| Linux 7.3.10 + E-Tab 5 changes (Android kernel and modules) | GPL-2.0 | asset `E-Tab5-linux-7.3.10-nvx1-source.tar.xz`, config in `source/kernel/` |
| Linux 7.3.10 + E-Tab 5 changes (TWRP kernel) | GPL-2.0 | asset `E-Tab5-linux-7.3.10-twrp-nvx0.11-source.tar.xz`, config in `source/kernel/` |
| MT6592 / E-Tab 5 mainline port by **Furkan Sonkaya** (`sepkov`), 24 commits: clocks, pinctrl, 8-core SMP, USB PHY, PMIC wrapper, thermal, device trees | GPL-2.0 | https://github.com/sepkov/linux-etab5 ; list in `source/kernel/commits.txt` |
| MediaTek CONSYS Wi-Fi/Bluetooth driver (`drivers/misc/mediatek`), from **Frank Wunderlich**'s BPI-Router-Linux | GPL-2.0 | https://github.com/frank-w/BPI-Router-Linux (branch `7.4-mt6625l`) |
| MT6592 vendor kernel 3.4, used as hardware reference | GPL-2.0 | https://github.com/sepkov/mt6592-hulkbuster |
| Android USB gadget uevent code | GPL-2.0 | Android Common Kernel, `android-mainline` |
| LineageOS 22.2 (Android 15) | Apache-2.0 and others (NOTICE in the image) | `source/android/projects.tsv` (every project with commit), `patches/`, device tree |
| Mesa 24.3.4 (Lima), with our patches | MIT | `source/android/projects.tsv`, `patches/0002`, `patches/0004`, `patches/0022` |
| TWRP 3.7.1 (twrp-12.1) | Apache-2.0 / GPL parts | `source/twrp/` |
| Unmodified GPL/LGPL parts of LineageOS and TWRP (bash, nano, rsync, htop, vim, ntfs-3g, strace, ethtool, erofs-utils, iputils, libfuse, libcups, selinux, dnsmasq, e2fsprogs, exfatprogs, f2fs-tools, gptfdisk, iproute2, iptables, libcap, libexif, libnl, elfutils, fec, libcore, oj-libjdwp, the OpenJDK-derived parts of art, dosfstools, libblkid, ...) | GPL / LGPL | asset `E-Tab5-gpl-third-party-source.tar.xz` (commits in its `README.txt`) |

`ilk-twrp.py` (writes TWRP over USB for the first time) is this project's own code under GPL-3.0; the MediaTek download-agent protocol was worked out
with the help of [mtkclient](https://github.com/bkerler/mtkclient) by B. Kerler (GPL-3.0).

Not included and not redistributed: the four MediaTek Wi-Fi/Bluetooth firmware files (zeroed in the package; the
installer takes them from your own tablet or the official EBA package), stock images, Magisk, LiteGapps, the MediaTek
download agent `MTK_AllInOne_DA_mt6590.bin` and portable Python. The script downloads the last four from their own sites and checks their SHA-256.

"General Mobile" and "E-Tab 5" are used only to name the device. nvx is not affiliated with General Mobile.
