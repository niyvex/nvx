# e-tab4-nvx1

First release for the General Mobile E-Tab 4: Android 10 Go (user build), Linux 7.1.1, TWRP 3.7.0_9,
secondary U-Boot v3. Only for the E-Tab 4 with side micro-USB charging (`mehmet`); not for the bottom
30-pin E-Tab 4/E-Tab 5 models.

**Guide (English + Türkçe):** https://github.com/niyvex/nvx/tree/main/devices/general-mobile-e-tab4
(full Turkish guide: [`kurulum.txt`](https://github.com/niyvex/nvx/blob/main/devices/general-mobile-e-tab4/kurulum.txt)).
Install, checks and the way back to stock Android 4.2.2 are there and in the package's `README.md`/`kurulum.txt`.
Release files and their SHA-256: see the list on this page.

**Before you install:** installing erases everything on the tablet. The Android image is signed with
AOSP's public test keys: install apps only from sources you trust. USB debugging is on after install.

**Source code:** the GPL/LGPL source of every binary is attached to this release
(`linux-7.1.1-nvx1-source.tar.xz`, `linux-7.1.1-twrp-source.tar.xz`, `u-boot-bl02-source.tar.xz`,
`android-and-twrp-userspace-source.tar.xz`, `gpl-third-party-source.tar.xz`); build steps in [`BUILDING.md`](https://github.com/niyvex/nvx/blob/main/BUILDING.md),
configs and our changes in `devices/general-mobile-e-tab4/source/` of the repository.

**No warranty.** Unofficial software, not affiliated with General Mobile or the Ministry of National
Education. You use it at your own risk.

VirusTotal scans (15 Dec 2026):
- `E-Tab4-nvx1.zip` (0/60): https://www.virustotal.com/gui/file/ce784c7658fb97c0a45476dab125466f638ca17009f797e70c0c43c61364fe17
- `E-Tab4-nvx1-scripts.zip` (0/64): https://www.virustotal.com/gui/file/02d3165e5cec66bc4acaa13cf668112172d4cfec28cc9b8419f168deb4d4791b
