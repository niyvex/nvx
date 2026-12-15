# Building nvx1 for the General Mobile E-Tab 4

This page says how each binary of release `e-tab4-nvx1` is made from the sources attached to the
same release. Host used: Ubuntu 26.04, x86-64.

| Tool | Version used |
|---|---|
| Kernel compiler | Ubuntu clang / LLD 21.1.8 (`LLVM=1`) |
| U-Boot compiler | `arm-linux-gnueabihf-gcc` 15.2.0 (Ubuntu) |
| Android | AOSP `android-10.0.0_r47` tree, its own prebuilt toolchain |
| TWRP | twrp-9.0 minimal manifest (android-9.0.0_r47 base) |
| Boot images | `mkbootimg` from AOSP (`system/tools/mkbootimg`), boot image header version 0 |

Paths below: `D=devices/general-mobile-e-tab4` in this repository.

## 1. Main kernel (`boot-7.1.1-nvx1.img`, kernel part)

```sh
tar xJf linux-7.1.1-nvx1-source.tar.xz
# regulatory.db is built into the kernel (CONFIG_EXTRA_FIRMWARE). Copy it from wireless-regdb
# (Ubuntu package wireless-regdb 2026.05.30):
#   regulatory.db      sha256 2fb33ca0074db573e05ef7dd50bb45b63c0ff98b7e852e1105ebad536fae8e6b
#   regulatory.db.p7s  sha256 c941c08f51c93e46722293b85631604c3740d86c3de0c75f79aef50d2e919179
mkdir -p linux-7.1.1-nvx1/firmware && cp /lib/firmware/regulatory.db* linux-7.1.1-nvx1/firmware/
mkdir out && cp $D/source/linux-7.1.1-nvx1.config out/.config
export KBUILD_BUILD_USER=builder KBUILD_BUILD_HOST=localhost
make -C linux-7.1.1-nvx1 O=$PWD/out ARCH=arm LLVM=1 olddefconfig
make -C linux-7.1.1-nvx1 O=$PWD/out ARCH=arm LLVM=1 -j$(nproc) zImage samsung/exynos4412-gm-mehmet-nvx1.dtb
cat out/arch/arm/boot/zImage out/arch/arm/boot/dts/samsung/exynos4412-gm-mehmet-nvx1.dtb > kernel-nvx1
```

The device tree is appended to the zImage (`CONFIG_ARM_APPENDED_DTB=y`); the kernel command line is
built in (`CONFIG_CMDLINE`), so the boot image carries none.

## 2. Android (`system-10go-nvx1.img` and the boot ramdisk)

```sh
repo init -u https://android.googlesource.com/platform/manifest -b android-10.0.0_r47 && repo sync
# copy our files over the tree, then apply our changes to AOSP files
cp -r $D/source/android/new-files/. .
mkdir -p device/nvx && cp -r $D/source/android/device/nvx/willow device/nvx/
patch -p1 < $D/source/android/aosp-changes.patch
source build/envsetup.sh && lunch fatihVE_mehmet-user && m -j$(nproc)
```

Results: `out/target/product/willow/system.img` (= `system-10go-nvx1.img`) and
`out/target/product/willow/ramdisk.img` (the ramdisk of `boot-7.1.1-nvx1.img`, byte-identical in nvx1).
The Mesa (Lima) libraries are prebuilt from upstream Mesa; recipe and checksums:
`$D/source/android/mesa-build/`. The release image was built with `BUILD_NUMBER=nvx1 WILLOW_DISPLAY_ID=nvx1
BUILD_USERNAME=builder BUILD_HOSTNAME=localhost` in the environment.

## 3. Boot image

```sh
mkbootimg --header_version 0 --pagesize 2048 --base 0x40000000 \
  --kernel_offset 0x00008000 --ramdisk_offset 0x04200000 --tags_offset 0x00000100 \
  --cmdline "" --kernel kernel-nvx1 --ramdisk ramdisk.img -o boot-7.1.1-nvx1.img
```

(`--board` is only a label; the release image has `nvx1-step5br-gz` there.)

## 4. TWRP (`twrp-3.7.0_9-nvx1.img`)

The TWRP image has no separate ramdisk: the TWRP ramdisk is built into the kernel as initramfs.

1. TWRP userspace: sync the projects at the commits in `$D/source/twrp-userspace/projects.tsv`, add
   `$D/source/twrp-userspace/device/general_mobile/mehmet`, apply `$D/source/twrp-userspace/patches/*.patch`,
   then `lunch omni_mehmet-eng && mka recoveryimage`. `build-scripts/` holds the scripts we used
   (`strip_r21.py` removes unused files from the ramdisk, `guard/guard_pack.py` adds the eMMC write guard).
   The resulting cpio is what `CONFIG_INITRAMFS_SOURCE` names. To get the exact cpio of the release without
   building TWRP, take it out of the release kernel: decompress the XZ payload of the zImage and cut the
   `070701` newc archive.
2. Kernel:

```sh
tar xJf linux-7.1.1-twrp-source.tar.xz
mkdir out-twrp && cp $D/source/linux-7.1.1-twrp.config out-twrp/.config
cp ramdisk.cpio linux-7.1.1-twrp/ramdisk-r21-step4b-p8guard.cpio   # name from CONFIG_INITRAMFS_SOURCE
export KBUILD_BUILD_USER=builder KBUILD_BUILD_HOST=localhost
make -C linux-7.1.1-twrp O=$PWD/out-twrp ARCH=arm LLVM=1 olddefconfig
make -C linux-7.1.1-twrp O=$PWD/out-twrp ARCH=arm LLVM=1 -j$(nproc) zImage samsung/exynos4412-gm-mehmet-power-v6.dtb
cat out-twrp/arch/arm/boot/zImage out-twrp/arch/arm/boot/dts/samsung/exynos4412-gm-mehmet-power-v6.dtb > kernel-twrp
mkbootimg --header_version 0 --pagesize 2048 --base 0x40000000 \
  --kernel_offset 0x00008000 --ramdisk_offset 0x00800000 --tags_offset 0x00000100 \
  --cmdline "" --kernel kernel-twrp -o twrp-3.7.0_9-nvx1.img
```

`$D/source/twrp-userspace/build-scripts/kernel.sh` shows the full environment of the release build
(`KBUILD_BUILD_TIMESTAMP`, `SOURCE_DATE_EPOCH`, file-prefix maps) used for the byte-identical rebuild.

## 5. Secondary U-Boot (`bl02-v3-nvx1.img`, `bl02-ram-nvx1.img`)

```sh
tar xJf u-boot-bl02-source.tar.xz && cd u-boot-bl02
export CROSS_COMPILE=arm-linux-gnueabihf-
mkdir -p ../ub && cp ../$D/source/u-boot-bl02.config ../ub/.config     # bl02-ram: u-boot-bl02-ram.config
make O=../ub ARCH=arm olddefconfig && make O=../ub ARCH=arm -j$(nproc)
tools/nvj/build-image.sh ../ub ../ub-img
```

`build-image.sh` builds the small RAM stub (`tools/nvj/stub.S`), puts the stub and `u-boot.bin` together
and writes `nvx-bl02-secondary-p2048.img`, which is `bl02-v3-nvx1.img` (or `bl02-ram-nvx1.img` with the
`-ram` config, which only adds `CONFIG_NVJ_TEST_FASTBOOT=y`).

## Checks

`devices/general-mobile-e-tab4/THIRD_PARTY.md` records what was rebuilt and compared: TWRP kernel and U-Boot
rebuild byte-identical; the device trees compile byte-identical; the main kernel rebuilds with the same
code (only the version stamp differs). The Android image was not rebuilt from this published copy.
