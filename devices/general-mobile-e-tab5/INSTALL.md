# E-Tab 5 Android 15 installation guide

**[Türkçe rehber](KURULUM.md)** · [E-Tab 5 page](README.md) · [Release notes](RELEASE_NOTES.md) · [Download: `e-tab5-nvx1`](https://github.com/niyvex/nvx/releases/tag/e-tab5-nvx1)

This guide shows how to install Android 15 Go on the General Mobile E-Tab 5 (MediaTek MT6592). **Do not install it on an E-Tab 4.**

## Before you start

- **Installing erases everything on the tablet.** Copy your photos, videos and documents to a computer first.
- The tablet must run the official **Android 4.4.2** software or already have nvx. If it has Android 5.1 or another ROM, go back to the official 4.4.2 first.
- The battery must be at least **40%**. USB cannot charge it while the screen is on; turn the tablet off and use a wall charger.
- The computer needs about 2 GB of free space for the backup, and `adb`:
  - **Windows:** [SDK Platform-Tools](https://developer.android.com/tools/releases/platform-tools)
  - **Fedora:** `sudo dnf install android-tools`
  - **Ubuntu/Debian:** `sudo apt install adb`

## Installation

1. Download **`E-Tab5-nvx1-kurulum.zip`** from the [release page](https://github.com/niyvex/nvx/releases/tag/e-tab5-nvx1).
2. Extract it to a short path, for example `C:\etab5`. Do not extract the `etab5-nvx1.zip` inside it.
3. Turn on **USB debugging** on the tablet: Settings > About tablet > tap Build number 7 times, then Developer options > USB debugging. If you cannot, see [this section](#if-you-cannot-turn-on-usb-debugging).
4. Connect the tablet to the computer and accept the question on its screen.
5. Run `nvx.cmd` on Windows or `./nvx.sh` on Linux.
6. The menu opens in Turkish. Press **8** for English; the choice is remembered.
7. Choose **1 Full installation** and type `yes` when asked.

The script does the rest: it checks the package, writes TWRP if it is missing, makes a backup and installs Android 15. This took 10-11 minutes in tests and can take up to 25. It is normal to see no progress for a few minutes while the data is erased.

> **During the installation** do not unplug the cable, do not press any buttons unless the script asks, and do not let the computer sleep. It is normal for the tablet to restart several times and to show the TWRP screen.

When it is done, finish the first setup screens on the tablet. If you want to add Magisk or the Google apps, turn on USB debugging again and tick "Always allow from this computer" when the tablet asks.

## Magisk and Google apps (optional)

Neither is in the package. The script downloads them from their official addresses and checks their SHA-256 values. Your data is kept.

**Magisk (root):** Choose **2** in the menu. When it is done, open Magisk once on the tablet and allow notifications. If it says additional setup is required, cancel it.

**Google apps:** Choose **3** in the menu; it also installs Magisk if needed. While the script waits, on the tablet:

1. Open Magisk, tap **Superuser** on the left, then **+** at the top left.
2. Select **Shell** and allow it. If the script does not detect it, delete the entry and add it again.
3. Do not unplug the cable until the installation is done.

> **Turn the Shell permission off when you are done** (Magisk > Superuser > Shell). While it is on, anyone who connects to the tablet over USB gets root.

**"Device is not certified" message:** If Google blocks the sign-in, connect the tablet to the internet, wait a few minutes and choose **7** in the menu. Register the number it shows at https://www.google.com/android/uncertified with the account you will use on the tablet. Restart the tablet after 10-30 minutes. Do not share this number.

<details>
<summary>Other problems with the Google apps</summary>

- **YouTube, Chrome or Maps is shown as "not compatible":** Settings > Apps > Google Play Store > Storage > Clear data.
- **The screen stays black after the first Play sign-in:** restart the tablet.
- **The script could not install LiteGapps:** Magisk > Modules > "Install from storage" > Downloads > `litegapps.zip`, then restart.
- **Removing Magisk:** Magisk > Uninstall > Complete uninstall. If that fails, run `./nvx.sh update --apply --no-magisk`. The Google apps do not work without Magisk.
- **If you download the files yourself,** put them in the `indirilen/` folder:

| File | SHA-256 |
|---|---|
| [Magisk 31.1](https://github.com/topjohnwu/Magisk/releases/tag/v31.1) | `89cefac0a318afa39fb3880c45c87b036c05bc1ebf02a7a715b7f8d7c26ac6e7` |
| [LiteGapps core, Android 15 ARM, 4 December 2026](https://sourceforge.net/projects/litegapps/files/litegapps/arm/35/core/2026-12-04/) | `b6b73cfb8420c03d8e79b83b58344dad4445a86af06d86350090cc6c8fa996f7` |

</details>

## Updating (data is kept)

If nvx is already installed, choose **4 Update only the system**. Apps, accounts, files, Magisk and the Google apps stay. You need 1.1 GB of free space on the tablet and 2 GB on the computer. You cannot go to an older version and keep your data.

If the new version does not start within 5 minutes:

1. Hold Power for 15 seconds to turn the tablet off, then open TWRP with **Volume Up + Power**.
2. Do **not** touch Wipe or Format Data in TWRP; they erase your data.
3. Connect the tablet to the computer, choose **5 Go back** and select the `yedek-DATE` folder made during the update.
4. The script must say that this is an update backup and your data is kept. If it says EVERYTHING is erased, the folder is wrong; do not confirm.

## Going back

With **5 Go back** you can return to the backup from before the installation or to stock Android 4.4.2. For stock Android you need a folder with `system.img` and `boot.img`. Both erase your data; only going back from an update backup keeps it.

The backup holds BOOT, RECOVERY, system, cache and the first 80 MB of the disk. **It does not hold your personal files.** `ilk80MB.bin` contains the tablet's serial number: do not share it and do not write it to another tablet.

## Resetting the tablet

**Do not use the reset option in Settings; it does not work.** Open TWRP (tablet off, Volume Up + Power):

- **To erase everything:** Wipe > Format Data, type `yes`. Choose this before giving the tablet to someone else.
- **To erase apps and settings but keep files:** Wipe > Swipe to Factory Reset.

Android 15 stays installed. The Google apps are removed; choose 3 in the menu again if you want them.

## Known problems

- There is no hardware video decoding; 1080p at 60 fps may stutter, use 720p at 60 fps.
- Bluetooth audio can drop out briefly while Wi-Fi is busy.
- If you turn the tablet off while the cable is plugged in, the battery picture does not appear; you get a lit black screen with no text. Whether the battery charges in this state has not been tested. Unplug the cable before you turn the tablet off.
- The camera may rarely show no picture when reopened right away; close the app and open it again.
- The animation when returning to the home screen may stutter.
- If voice search does not work in YouTube, give the app the microphone permission.
- The voice typing button on the keyboard needs a speech recognition service, which is not included.

Full list: [Release notes](RELEASE_NOTES.md).

## Troubleshooting

| Problem | What to do |
|---|---|
| The connection dropped | Do not turn the tablet off; the script reconnects. |
| The installation stopped halfway | Do not turn the tablet off, choose 1 again. If that fails, 5 Go back. |
| Android does not start | Turn the tablet off, open TWRP with Volume Up + Power, choose 5 Go back. |
| The tablet is not shown for file transfer | Expand the USB notification on the tablet and choose "File transfer". |
| `adb` does not see the tablet after the first start | This is normal; turn on USB debugging in Developer options. |
| Windows does not recognise the tablet (yellow mark) | Download the [Google USB Driver](https://developer.android.com/studio/run/win-usb); Device Manager > Update driver > "Android ADB Interface". |

When you report a problem you can attach the log from the `logs/` folder to an [issue](https://github.com/niyvex/nvx/issues). The serial number and MAC address are hidden, but check the file before you send it.

### If you cannot turn on USB debugging

1. Keep the tablet on and plugged in, and choose **1** in the menu.
2. When the script says "RESTART THE TABLET OR TURN IT OFF NOW", keep the cable plugged in, hold Power and choose **Restart** or **Power off**. If no menu appears, keep holding until the screen goes dark (about 15 seconds) and release it at once. Do not press the volume buttons.
3. If the tablet turned off and the script does not continue within half a minute, unplug the cable and plug it in again without pressing any buttons.
4. After "TWRP WAS WRITTEN" the tablet restarts. When Android has started, turn the tablet off, unplug the cable, open TWRP with **Volume Up + Power** and plug the cable in. The script continues by itself; if it has stopped, choose 1 again.

Do not unplug the cable after "Writing RECOVERY". If it does come out, Android still starts; repeat the same step.

- **Windows:** The script may ask to set up Windows' own serial driver for the tablet's start-up mode. Type `yes` and choose **Yes** in the administrator window.
- **Linux:** If you get a USB permission error, add this rule once and plug the cable in again:

```bash
echo 'SUBSYSTEM=="usb", ATTR{idVendor}=="0e8d", TAG+="uaccess", ENV{ID_MM_DEVICE_IGNORE}="1"' | sudo tee /etc/udev/rules.d/52-mtk.rules && sudo udevadm control --reload
```

### Last resort: neither Android nor TWRP starts

The scripts never write the boot loader, so recovery over USB stays possible.

1. Hold Power for 15 seconds, unplug the cable, wait 30 seconds and try Volume Up + Power again.
2. If that fails, write TWRP again with **6 > 9** in the menu, then choose **5 Go back**. Do not use mtkclient's own write command; it hangs on this chip.
3. Never write the preloader, lk, PRO_INFO, NVRAM or PROTECT partitions. Files from another tablet damage the serial number and Wi-Fi settings for good.

## Commands

Everything in the menu can also be run as a command; on Windows type `nvx.cmd` instead of `./nvx.sh`. **Nothing is written to the tablet without `--apply`.**

| Command | What it does |
|---|---|
| `./nvx.sh verify` | Checks the SHA-256 values of the package |
| `./nvx.sh check` | Switches the tablet to TWRP and checks it, does not write |
| `./nvx.sh full --apply` | Full installation (menu 1) |
| `./nvx.sh install --apply` | With TWRP in place: makes a backup, erases the data, installs Android 15 |
| `./nvx.sh update --apply` | Updates only the system (menu 4) |
| `./nvx.sh magisk --apply` | Installs Magisk (menu 2) |
| `./nvx.sh gapps --apply` | Installs the Google apps (menu 3) |
| `./nvx.sh twrp --apply` | Updates only TWRP |
| `./nvx.sh ilktwrp --apply` | Writes TWRP for the first time |
| `./nvx.sh playid` | Shows the number for the Google Play registration |
| `./nvx.sh restore --from-backup FOLDER --apply` | Goes back to a backup |
| `./nvx.sh restore --stock FOLDER --apply` | Goes back to stock Android |
| `./nvx.sh lang en` | Switches the menu to English |

`--backup FOLDER` chooses where the backup goes, `--no-backup` skips it, `--yes` skips the confirmation.

## What was tested and what was not

**Tested on a real tablet:** full installation, system update, Magisk, Google apps and writing TWRP for the first time (Linux and Windows 11); going back to stock 4.4.2 (Windows). Most of this was done with test versions made before `nvx1`.

**Not tested yet:**

- The whole installation on a tablet still running stock Android 4.4.2. Writing TWRP and the full installation were tested separately on a tablet running Android 15.
- Windows 10 and stock Android 5.1.
- Installing with the English menu, and going back from a backup (tested only in a simulation).
- Taking the Wi-Fi/Bluetooth files from the EBA package (tested only on a computer and in an emulator).
- Whether the battery charges while the tablet is off.

## Wi-Fi and Bluetooth files

The Wi-Fi/Bluetooth chip needs four proprietary MediaTek files. I do not distribute them because I found no permission to do so. Before installing, the script takes them from the Android 4.4.2 on your tablet. If they are not there, it downloads the [official EBA package](https://cdnvideo.eba.gov.tr/etab_5ROMyukleme.zip) (615 MB) and uses only these four files. If the files cannot be found, the installation stops without writing to the tablet.

If you downloaded the package yourself: `./nvx.sh install --apply --rom etab_5ROMyukleme.zip`
SHA-256: `405e409ba6bb38e9fb34d7cd0779c46d53e04e01be43ba1b0b84de58977df081`

To write TWRP for the first time, the script also downloads the MediaTek loader (from the [mtkclient](https://github.com/bkerler/mtkclient) repository) and, on Windows, portable Python (python.org), and checks their SHA-256 values. Nothing is installed on your computer.

## Frequently Asked Questions

- **Are partition sizes changed?** No. The stock eMMC partition table is kept: `p5` (1 GB system) and `userdata` stay at their stock sizes; only the stock `cache` (512 MB) partition is reused for `/vendor`. There is no repartition risk and you can return to stock Android 4.4.2.
- **Can I flash a ZIP from TWRP without a PC?** Not for now. Proprietary MediaTek Wi-Fi/Bluetooth firmware cannot be redistributed, so the PC script extracts them from your tablet's stock 4.4.2 (or the official EBA package), makes a backup, and flashes safely.

No warranty. You use it at your own risk.
