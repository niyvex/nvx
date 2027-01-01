# e-tab4-nvx1.2

> Yalnız **yandan micro-USB ile şarj olan** General Mobile E-Tab 4 (`mehmet`, `willow`) içindir. Alttan 30 pinli E-Tab 4 ve E-Tab 5'e kurmayın.
> For the side micro-USB charging General Mobile E-Tab 4 (`mehmet`, `willow`) only.

## Türkçe

`nvx1.2`, **`nvx1.1`'in çekirdek (kernel) güncelleme sürümüdür.** Android sistem imajı (`p9`), TWRP ve ikinci U-Boot `nvx1.1` ile aynıdır; yalnızca açılış/çekirdek imajı (`p8`: `boot-7.1.1-nvx1.2.img`) ve güncelleme betikleri (`nvx.sh`/`nvx.ps1`) yenilendi. Derleyici: Clang 23.1.8.

**Değişiklikler**
- **Ekran açıkken ani yeniden başlama düzeltmesi (`drm_crtc.c:161`):** resmî Linux yaması [`cb104d395da4`](https://git.kernel.org/pub/scm/linux/kernel/git/torvalds/linux.git/commit/?id=cb104d395da48d965665fefe8502f71b6e7e3733) (André Draszik, GPL-2.0) uygulandı. `SYNC_IOC_FILE_INFO` ile kare bitiş yarışı kaynaklı `BUG_ON` / 5 sn panic döngüsünü önler.
- **3 üst akım `brcmfmac` Wi-Fi düzeltmesi (GPL-2.0):**
  - `149103e79a24` — AMPDU sıralama dizini sınır kontrolü
  - `22da4da4f8e7` — `MACDESC_ADD` arayüz dizini sınır kontrolü
  - `c17ca1e41785` — bozuk glom üst çerçevesinin güvenli atılması
- **Güncelleme betikleri (`nvx.sh`, `nvx.ps1`):** `update` adımı artık `p9` (system) ile birlikte **`p8` (`boot-7.1.1-nvx1.2.img`)** bölümünü de önce yedekleyerek (`p8.img`, ilk 16 MiB) SHA-256 doğrulamalı yazar.
- **Canlı doğrulama (gerçek E-Tab 4, `7.1.1-nvx1.2-d2`):** `7 sa 29 dk` kesintisiz uptime, ekran açıkken `6/6` Wi-Fi aç/kapa (`5 s`, `%0` kayıp), `60/60` 1400 B hızlı ping (`%0` kayıp), `5/5` uyku/uyandırma, `monkey 300`, `2/2` sensör, BT `ON`, `0` tombstone, `0` yeni ANR, `0` kernel hatası. *(Bu sürümde `android_usb`/MTP değişikliği yer almaz; yayınlanan çekirdek yalnızca yukarıdaki 4 test edilmiş yamayı içerir.)*

**Nasıl güncellenir?**
- **Hızlı yol (`nvx1.1` kuruluysa, yalnız 9 MB):** sürüm sayfasından `boot-7.1.1-nvx1.2.img` dosyasını indirin. TWRP'de `p8` (boot) bölümünün ilk 16 MiB yedeğini alın, ardından `boot-7.1.1-nvx1.2.img` dosyasını `p8`'e yazın (ör. TWRP kabuğunda `dd if=/data/local/tmp/boot-7.1.1-nvx1.2.img of=/dev/block/mmcblk1p8 bs=4096 conv=fsync && sync` — cihazınızda `mmcblk0` ise önce `ls /dev/block/mmcblk*` ile doğrulayın!).
- **Tam paketle güncelleme (veriler korunur):** `E-Tab4-nvx1.2.zip` → menü → **1 Kurulum** → **6 Yalnız sistemi güncelle** (Windows: **1 → 7**, deneysel). `p9` ve `p8` birlikte güncellenir.
- **İlk kurulum (stok 4.2.2):** `E-Tab4-nvx1.2.zip` → menü → **1 Kurulum** → **5 Hepsini sırayla** (tüm veriler silinir).
- **ÖNEMLİ (Magisk + LiteGapps):** Yeni `boot-7.1.1-nvx1.2.img` temizdir (Magisk içermez). Magisk / LiteGapps kuruluysa açılış öncesi veya sonrası **Magisk'i yeniden yükleyin** (aksi halde LiteGapps modülü devre dışı kalır).

**Bilinen sorunlar**
- Android açıkken MTP henüz yok (dosya aktarımı için `adb push`/`pull` veya TWRP kullanın).
- `SDIO CIS 0x20` boş okuma sorunu yaşayan farklı anakart/modül revizyonları için kullanıcıdan tam `dmesg` bekleniyor.
- Wi-Fi ekran kapalıyken (uykuda) ağdan ayrılıyor (BCM4334 PNO/WoWLAN yok).
- Sistem AOSP `test-keys` ile imzalıdır; ADB varsayılan açıktır; 1 GB RAM ve 1080p video sınırları `nvx1.1` ile aynıdır.

---

## English

`nvx1.2` is a **kernel update** on top of `nvx1.1`. The Android system image (`p9`), TWRP and secondary U-Boot are unchanged; only the boot/kernel image (`p8`: `boot-7.1.1-nvx1.2.img`) and updater scripts (`nvx.sh`/`nvx.ps1`) were updated. Built with Clang 23.1.8.

**Changes**
- **Screen-on reboot fix (`drm_crtc.c:161`):** upstream Linux commit [`cb104d395da4`](https://git.kernel.org/pub/scm/linux/kernel/git/torvalds/linux.git/commit/?id=cb104d395da48d965665fefe8502f71b6e7e3733) (André Draszik, GPL-2.0), fixing the `SYNC_IOC_FILE_INFO` fence race `BUG_ON` / 5 s panic.
- **3 upstream `brcmfmac` Wi-Fi fixes (GPL-2.0):** `149103e79a24` (AMPDU reorder bounds), `22da4da4f8e7` (`MACDESC_ADD` interface bounds), `c17ca1e41785` (drop malformed glom superframe).
- **Updater scripts (`nvx.sh`, `nvx.ps1`):** `update` now backs up the first 16 MiB of `p8` and writes `boot-7.1.1-nvx1.2.img` alongside `p9` with SHA-256 read-back verification.
- **Verification (real E-Tab 4):** `7 h 29 m` uptime, `6/6` Wi-Fi toggles with screen awake (`5 s`, `0%` loss), `60/60` 1400 B pings (`0%` loss), `5/5` sleep/wake, `monkey 300`, `2/2` sensors, BT `ON`, `0` tombstones, `0` new ANRs, `0` kernel errors.

**Updating:** Use `boot-7.1.1-nvx1.2.img` (9 MB) for a quick kernel-only update from `nvx1.1`, or `E-Tab4-nvx1.2.zip` (`nvx.sh update --apply`). **If Magisk / LiteGapps are installed**, reinstall Magisk so your modules remain active (the published boot image is clean/unrooted).

**GPL-2.0 source:** `linux-7.1.1-nvx1.2-source.tar.xz` is attached to this release. Patches and `.config` are in `devices/general-mobile-e-tab4/source/`.

## SHA-256

```
54379327ad00219b9569b5cb35979ecbc9af8221091e526f832afb085a74ef09  E-Tab4-nvx1.2.zip
80a8b5a08b1a19dccbf83a259d2c07ae4e5a3aefcd58e24303d4468c0a07eb48  boot-7.1.1-nvx1.2.img
cdb9818da1a0c93966108636485adac55be8c0de70c621d8711858d9cd44e35c  E-Tab4-nvx1.2-scripts.zip
734f1bd94bad267ad9f602a9d68462abd5044e5db48c1a490d5bfef93dcba2ef  linux-7.1.1-nvx1.2-source.tar.xz
```

No warranty. Not affiliated with General Mobile or the Ministry of National Education.
