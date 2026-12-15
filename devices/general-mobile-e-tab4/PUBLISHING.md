# Publishing checklist: e-tab4-nvx1 (prepared 2026-12-11, repackaged 2026-12-14 with the 4-file scripts; nothing uploaded)

Repository (commit these): everything in `nvx/` except `devices/*/assets/` (see `.gitignore`).
Release `e-tab4-nvx1` (attach every file of `devices/general-mobile-e-tab4/assets/`):
  E-Tab4-nvx1.zip            full package (images, nvx.cmd, nvx.ps1, nvx.sh, device/willow-twrp.sh, README.md, kurulum.txt, SHA256SUMS)
  E-Tab4-nvx1.tar.xz         the same for Linux
  E-Tab4-nvx1-scripts.zip    scripts and guides only
  E-Tab4-nvx1-images.zip     the five images only (unpack with the scripts zip to the same place)
  *-source.tar.xz            GPL sources: kernels, U-Boot, Android and TWRP changes, unmodified third-party GPL parts

Release page text: the list below (from assets/SHA256SUMS-release.txt), and the link to the way back
(README "Way back").
ce784c7658fb97c0a45476dab125466f638ca17009f797e70c0c43c61364fe17  E-Tab4-nvx1.zip
a9f940e372acb6a7cec645f3220525910f95dedb98dad9728c71de6ee5825927  E-Tab4-nvx1.tar.xz
02d3165e5cec66bc4acaa13cf668112172d4cfec28cc9b8419f168deb4d4791b  E-Tab4-nvx1-scripts.zip
27ae32f63ceeb44af92c0a26121d75a5ce97663cac0d716c8642dc1a7ed0dd1f  E-Tab4-nvx1-images.zip
7221c03706ed033ff7211cb9927c3f5fd6d0d48abcd0d622ed49df4f40110bc0  android-and-twrp-userspace-source.tar.xz
49b88a6522fb5a57e498e87fc1ac0d8ba9e4300756673b782b319dd0e9afa9d6  gpl-third-party-source.tar.xz
abb83906b006256e3c3c3b3b104b166055cbc84da52863edb83e94d57598bb15  linux-7.1.1-nvx1-source.tar.xz
116b0f0d7e5f7328d237170262e5252d6e22d035868b6b144887c90ecc5d1114  linux-7.1.1-twrp-source.tar.xz
22b35b69be1f0f8dc95c01dabc3479525d4039a242c24af4631b1e08c967e70a  u-boot-bl02-source.tar.xz

Rebuild after any change: build/rebuild-release-assets.sh (sums, Windows copy, assets, this list).

Done:
- The internal project name does not appear in any published file, file name or image.
- Kernels, U-Boot and device trees: sources rebuild to the binaries (see THIRD_PARTY.md).
- Privacy scan of sources, scripts and docs: no home paths, owner name or e-mail, device serials,
  MAC, Wi-Fi names or private IPs. Kernel banner is builder@localhost.
- No Broadcom firmware/NVRAM in any image or source.

Open:
- Windows test of this repackaged nvx.cmd/nvx.ps1 (2026-12-14 changes: fastboot hint, 10 % progress lines in the log).
- Linux: G3 live test 2026-12-13 PASS (restore from backup, install, Magisk); the 2026-12-14 log fixes are host-tested only.
- Main kernel: same code, but the original build's version stamp is not reproduced byte for byte.
- Android device tree is the user-build tree of 2026-12-10; the Android image was not rebuilt from
  the published copy (an AOSP build takes hours).
- Names kept because they are inside the images: fastboot variable `nvj-version`, U-Boot folders
  `common/nvj`, `tools/nvj`, DT properties `willow,*`, product name `fatihVE_mehmet` (stock).
