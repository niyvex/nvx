# Third-party notes (all devices)

- Linux, U-Boot: GPL-2.0. The exact source of every kernel and boot loader binary is a release
  asset of the same release, with the `.config` used.
- AOSP: Apache-2.0 and others; the NOTICE file is inside each system image. Changed files are
  published per device (`source/android/`).
- TWRP: Apache-2.0 / GPL-3.0 parts. Project list with commits and our patches per device
  (`source/twrp-userspace/`).
- Vendor firmware (Wi-Fi, Bluetooth, NVRAM) is never redistributed.
Device-specific lists: `devices/<device>/THIRD_PARTY.md`.
