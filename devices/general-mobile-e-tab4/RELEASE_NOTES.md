# e-tab4-nvx1.3

> Yalnız **yandan micro-USB ile şarj olan** General Mobile E-Tab 4 (`mehmet`, `willow`) içindir. Alttan 30 pinli E-Tab 4 ve E-Tab 5'e kurmayın.
> For the side micro-USB charging General Mobile E-Tab 4 (`mehmet`, `willow`) only.

## Türkçe

`nvx1.3`, **Android açıkken MTP (USB dosya aktarımı)** desteğini ve `nvx1.2`'deki tüm çekirdek düzeltmelerini içeren sürümdür. Hem `p9` (`system-10go-nvx1.3.img`) hem `p8` (`boot-7.1.1-nvx1.3.img`) güncellendi; TWRP ve ikinci U-Boot `nvx1.1`/`nvx1.2` ile aynıdır.

**Değişiklikler**
- **Android açıkken MTP / PTP (FunctionFS):**
  - Çekirdek: `0002` (`android_usb` state sınıfı, GPL-2.0) ve **`CONFIG_USB_CONFIGFS_UEVENT=y`** açıldı.
  - Sistem (`p9`): `/vendor/etc/init/hw/init.mehmet.rc` içine `ffs.mtp` / `ffs.ptp`, `os_desc` (`MSFT100`), `sys.usb.mtp.device_type=3` ve açılışta sabit `port0` (`ufp`/`sink`/`device`) kaydı eklendi (`0003-init-mehmet-mtp.patch`); `/init.usb.configfs.rc` içinde çakışan `mtp.gs0` / `ptp.gs1` blokları kapatıldı ve mainline 7.1.1 `configfs` için unbind `UDC \n` olarak düzeltildi (`0007-init-usb-configfs-ffs-mtp.patch`).
  - Güvenlik gereği varsayılan USB modu **`adb`** olarak bırakıldı; kabloyu takıp bildirim çubuğundan **"Dosya Aktarımı"** seçildiğinde **`18d1:4ee2` (`MTP + ADB`)** açılır.
- **`nvx1.2`'den gelen tüm çekirdek düzeltmeleri:** `drm_crtc.c:161` (`cb104d395da4`) ekran açıkken yeniden başlama düzeltmesi + 3 üst akım `brcmfmac` Wi-Fi yaması (`149103e79a24`, `22da4da4f8e7`, `c17ca1e41785`).
- **Derleme numarası:** `nvx1.3`, çekirdek `7.1.1-nvx1.3` (Clang 23.1.8).
- **Canlı doğrulama (gerçek E-Tab 4, `Enforcing`, Linux + Windows 10/11):** `nvx.sh` ve `nvx.cmd` güncelleme betikleri uçtan uca `7/7` geçti; açılışta **USB Tercihleri** (`Dosya Aktarımı`, `PTP`, `USB tethering`, `Veri aktarımı yok`) kendiliğinden aktif; `18d1:4ee2` (`MTP + ADB` / Windows `WPD` `MSFT100`), Linux ve Windows Gezgini'nde 1 MB gidiş-dönüş SHA-256 **PASS**, **`0` MTP `avc: denied`**.

**Nasıl güncellenir?**
- **Veriler korunarak güncelleme (`nvx1` / `nvx1.1` / `nvx1.2`):** `E-Tab4-nvx1.3.zip` → menü → **1 Kurulum** → **6 Yalnız sistemi güncelle** (Windows: **1 → 7**). Hem Linux hem Windows 10/11'de doğrulandı; `p9` (`system-10go-nvx1.3.img`) ve `p8` (`boot-7.1.1-nvx1.3.img`) birlikte, önce yedeklenerek yazılır.
- **İlk kurulum (stok 4.2.2):** `E-Tab4-nvx1.3.zip` → menü → **1 Kurulum** → **5 Hepsini sırayla** (tüm veriler silinir).
- **ÖNEMLİ (Magisk + LiteGapps):** Yayınlanan `boot-7.1.1-nvx1.3.img` temizdir (Magisk içermez). Magisk / LiteGapps kuruluysa güncelleme sonrası **Magisk'i yeniden yükleyin** (aksi halde LiteGapps modülü devre dışı kalır).

**Bilinen sorunlar**
- `dumpsys usb` içinde zararsız `/sys/class/android_usb/android0/functions: ENOENT` logu düşer (MTP çalışmasını etkilemez).
- `SDIO CIS 0x20` boş okuma sorunu yaşayan farklı anakart/modül revizyonları için kullanıcıdan tam `dmesg` bekleniyor.
- Wi-Fi ekran kapalıyken (uykuda) ağdan ayrılıyor (BCM4334 PNO/WoWLAN yok).
- Sistem AOSP `test-keys` ile imzalıdır; ADB varsayılan açıktır; pusula ve akıcı 1080p video yoktur.

---

## English

`nvx1.3` adds **in-Android MTP/PTP file transfer** over FunctionFS on top of all `nvx1.2` kernel fixes. Both `p9` (`system-10go-nvx1.3.img`) and `p8` (`boot-7.1.1-nvx1.3.img`) are updated; TWRP and secondary U-Boot are unchanged.

**Changes**
- **Android MTP/PTP via FunctionFS:** kernel `0002` (`android_usb` state class, GPL-2.0) + **`CONFIG_USB_CONFIGFS_UEVENT=y`**, plus `ffs.mtp`/`ffs.ptp`, `os_desc` (`MSFT100`) and `sys.usb.mtp.device_type=3` in `/vendor/etc/init/hw/init.mehmet.rc` (`0003-init-mehmet-mtp.patch`). Default USB mode stays `adb`; select **"File Transfer"** from the USB notification to expose **`18d1:4ee2` (`MTP + ADB`)**.
- Includes all `nvx1.2` kernel fixes (`drm_crtc.c:161` `cb104d395da4` + 3 upstream `brcmfmac` fixes).
- **Build / Kernel:** `nvx1.3` / `7.1.1-nvx1.3` (Clang 23.1.8).
- **Live verification (real E-Tab 4, `Enforcing`, Linux + Windows 10/11):** both `nvx.sh` and `nvx.cmd` updaters passed `7/7`; USB Preferences options are enabled automatically on boot; `18d1:4ee2` (Windows `WPD` / `MSFT100`), **1 MB round-trip SHA-256 PASS** on both Linux and Windows, clean switch back to `18d1:4ee7`, **`0` MTP `avc: denied`**.

**Updating:** Use `E-Tab4-nvx1.3.zip` → menu → Install → Update the system only (`nvx.sh update --apply`). Updates both `p9` and `p8` after backing them up. **If Magisk / LiteGapps are installed**, reinstall Magisk after reboot (the published boot image is clean/unrooted).

**GPL-2.0 source:** `linux-7.1.1-nvx1.3-source.tar.xz` is attached to this release. Patches and `.config` are in `devices/general-mobile-e-tab4/source/`.

## SHA-256

```
a647c17e44df1fb59f929d8be610868b6933d3f5f5ac0e0005ece66f0358bcc9  E-Tab4-nvx1.3.zip
a39b6db482416b0bdf1a84affdc2a80b1ca08c41b6b0b2fa6dd0e7954ac5bd6b  boot-7.1.1-nvx1.3.img
48de5dab1e51e95a6b545d1b9afc0ab61a4a675108b40ceded9b4deb11b8ad2f  E-Tab4-nvx1.3-scripts.zip
740d6e4d88578565205289b8cc1d030926e3e3e6bdc047162d041d30a8e9da65  linux-7.1.1-nvx1.3-source.tar.xz
```

No warranty. Not affiliated with General Mobile or the Ministry of National Education.
