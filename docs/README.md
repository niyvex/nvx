# How an nvx install works

1. Firmware the maker does not allow us to redistribute (Wi-Fi, Bluetooth) is taken on your own
   computer from the official update file of your device; the scripts check each file by SHA-256.
2. The device is put in its fastboot mode. If its stock fastboot cannot start Linux, a small
   secondary boot loader is started from RAM first; it starts TWRP from RAM.
3. Everything is written from TWRP with a read-back check. The old partitions are saved to a
   `backup-<date>` folder on your computer before anything is written.
4. The way back to stock software uses the official update file; it is in every device guide.

Checks: the package files must match `SHA256SUMS` exactly. Downloaded third-party archives are
only checked to open, since their servers may publish new builds. The release page lists the
SHA-256 of every release file.

Windows USB driver: fastboot devices often need WinUSB (Zadig) once; each device guide says which
USB ID to pick.
