# How an nvx install works

1. Firmware the maker does not allow us to redistribute (Wi-Fi, Bluetooth) is taken on your own
   computer from the device's stock software or official update file; the scripts check each file by SHA-256.
2. Depending on the device:
   - **E-Tab 4 (Exynos 4412):** the device is put in fastboot mode, a small secondary boot loader starts
     from RAM, and it starts TWRP from RAM.
   - **E-Tab 5 (MediaTek MT6592):** TWRP is written over MediaTek USB if missing (after backing up the
     old recovery). Stock partition sizes are preserved (`cache` is reused for `/vendor`).
3. Everything is written from TWRP with a read-back check. The old partitions are saved to a
   backup folder on your computer before anything is written.
4. The way back to stock software uses the backup or official update file; it is in every device guide.

Checks: the package files must match `SHA256SUMS` exactly. Downloaded third-party archives are
verified by SHA-256 where pinned, or checked to open where upstream servers publish new builds.
The release page lists the SHA-256 of every release file.

Windows USB drivers: E-Tab 4 fastboot often needs WinUSB (Zadig) once; E-Tab 5 uses standard ADB
and (for first-time TWRP) Windows' built-in USB serial driver. Each device guide gives exact steps.
