# e-tab4-nvx1.1

> Veri koruyarak güncelleme bir tablette Linux'tan (`nvx.sh`) sınandı: veriler, uygulamalar, Magisk ve LiteGapps korundu.
> Windows'taki aynı seçenek (menü 1 → 7) **deneysel**, henüz denenmedi. / The data-keeping update was tested on a tablet from Linux; the Windows entry (menu 1 → 7) is **experimental**, not yet tried.

## Türkçe

nvx1.1, nvx1'in düzeltme sürümüdür. Yalnız Android sistem imajı (p9) değişti; çekirdek, TWRP ve
ikinci U-Boot nvx1 ile aynıdır. Derleme numarası: `nvx1.1`.

**Değişiklikler**
- **Facebook Lite çökmesi düzeldi.** nvx1'de Facebook Lite açılışta çöküyordu: Android Go yapılandırması
  ana ekran widget servisini (`android.software.app_widgets`) içermiyor, widget kullanan uygulamalar
  `AppWidgetManager` boş gelince kapanıyordu. nvx1.1 bu özelliği ekliyor, widget servisi çalışıyor.
- **Dosyalar uygulaması "Dahili depolama"yı gösteriyor.** nvx1'de menüden "Dahili depolamayı göster"
  seçilmeden görünmüyordu (AOSP varsayılanı). Artık varsayılan olarak açık.
- **Simgesi olmayan uygulamalara otomatik simge yok.** Başlatıcı simgesi olmayan uygulamalar
  (ör. LiteGapps'teki Google paket doğrulayıcı) artık ana ekranda kendiliğinden simge almıyor
  (`show_hidden_icon_apps_enabled` varsayılanı 0; mevcut kurulumlarda da geçerli).
- Paketteki `README.md` ve `kurulum.txt` güncellendi: "taslak" ibaresi yok, test-keys uyarısı var,
  "nvx1'den güncelleme" bölümü eklendi.
- Kurulum menüsüne **"Yalnız sistemi güncelle"** eklendi (Linux: Kurulum → 6, Windows: Kurulum → 7 — Windows'ta deneysel,
  komut satırı `nvx.sh update --apply` / `nvx.cmd update --apply`).

**Nasıl güncellenir**
- **nvx1 kuruluysa (veriler korunur):** menü → Kurulum → "Yalnız sistemi güncelle". Yalnız p9 yazılır;
  uygulamalar, ayarlar, fotoğraflar, Magisk ve LiteGapps **korunur**. Betik önce eski p9'u
  `backup-update-<tarih>` klasörüne yedekler ve Wi-Fi/BT/video firmware'ini eski sistemden yenisine
  taşır. İlk açılış 2-5 dakika sürebilir. Önemli dosyaları yine de önce bilgisayara kopyalayın.
  Magisk'te "Kabuk" (Shell) için kalıcı root izni verdiyseniz işiniz bitince kaldırın.
- **Stok Android 4.2.2'den ya da ilk kurulum:** nvx1'deki gibi tam kurulum (Kurulum → 5). Tablet silinir.

**Bilinen sorunlar**
- Sistem AOSP'nin herkese açık test anahtarlarıyla (test-keys) imzalı; yalnız güvendiğiniz
  kaynaklardan uygulama kurun. Kendi anahtarlar nvx2'de.
- USB hata ayıklama (ADB) varsayılan açık (RSA onayı ister).
- Wi-Fi ekran kapalıyken (uykuda) ağdan ayrılıyor (firmware'de WoWLAN yok).
- 1080p video akıcı değil (720p donanım çözme akıcı).
- Pusula sürücüsü yok; ışık sensörü değerleri yaklaşık.
- Dosyalar uygulamasında yatay ekranda yeniden adlandırırken yazılan metin görünmüyor.
- İndirilen APK'yi "İndirilenler" görünümünden açmak bazı sitelerde "Dosya açılamıyor" diyor;
  Dahili depolama → Download klasöründen açın.
- Stok Android 4'te `adb reboot recovery` kullanmayın ("Komut yok" döngüsü).
- 1 GB RAM: ağır web sayfalarında tarayıcı kapanabilir; LiteGapps boş RAM'i azaltır.
- nvx1'deki Facebook Lite çökmesi nvx1.1'de **düzeldi**.

## English

nvx1.1 is a fix release of nvx1. Only the Android system image (p9) changed; kernel, TWRP and the
secondary U-Boot are the same as in nvx1. Build number: `nvx1.1`.

**Changes**
- **Facebook Lite no longer crashes.** Android Go leaves out the app widget service
  (`android.software.app_widgets`); apps that use `AppWidgetManager` without a null check crashed.
  nvx1.1 declares the feature and the widget service runs.
- **Files shows "Internal storage"** by default (in nvx1 only after "Show internal storage" in its menu).
- **No automatic launcher icon for apps that have none** (e.g. Google's package verifier from LiteGapps):
  `show_hidden_icon_apps_enabled` defaults to 0, also on existing installs.
- Package `README.md`/`kurulum.txt`: no draft note, test-keys warning, new "Updating from nvx1" section.
- New menu entry **"Update the system only"** (Linux Install → 6, Windows Install → 7 — experimental on Windows;
  `nvx.sh update --apply` / `nvx.cmd update --apply`).

**How to update**
- **nvx1 installed (data kept):** menu → Install → "Update the system only". Only p9 is written; apps,
  settings, photos, Magisk and LiteGapps are **kept**. The old p9 is saved to `backup-update-<date>` first and
  the Wi-Fi/BT/video firmware is carried over. First boot takes 2-5 minutes. Copy important files first anyway.
  If Magisk grants root to "Shell", remove that grant when you are done.
- **From stock Android 4.2.2 / first install:** full install as for nvx1 (Install → 5). This erases the tablet.

**Known issues:** public AOSP test-keys signature (own keys in nvx2); ADB on by default; Wi-Fi disconnects
while asleep; 1080p video not smooth; no compass driver; Files rename box in landscape; APKs from the
"Downloads" view may not open (use Internal storage → Download); no `adb reboot recovery` on stock
Android 4; 1 GB RAM limits heavy web pages. The Facebook Lite crash of nvx1 is **fixed**.

## SHA-256

```
0cc26f19eb121f5f78879fb943a6b5f108c077efa97c493b960725b4d90fa651  E-Tab4-nvx1.1.zip
1e7139e9852c3ba3547ff226a21900ddc511514c4c3acc425d0f11335238d13b  E-Tab4-nvx1.1.tar.xz
fc7822686b55bf0a6d3edf63d9db270137513566a569f1d871c34c0d288ba390  E-Tab4-nvx1.1-scripts.zip
77edf67b7460e2d390f7027001b6f32f311071709ce3f8e4a8661cda2eab9db6  E-Tab4-nvx1.1-images.zip
3bcd8a7b1698a6c51c0d0036face10ea3291bd113f9ff67bacdc23e5a63c17e9  system-10go-nvx1.1.img (inside the zip)
```
VirusTotal: [`E-Tab4-nvx1.1-scripts.zip`](https://www.virustotal.com/gui/file/fc7822686b55bf0a6d3edf63d9db270137513566a569f1d871c34c0d288ba390) (no vendor flagged it) · [`E-Tab4-nvx1.1.zip`](https://www.virustotal.com/gui/file/0cc26f19eb121f5f78879fb943a6b5f108c077efa97c493b960725b4d90fa651) (no vendor flagged it)

Unchanged images (same as nvx1): `twrp-3.7.0_9-nvx1.img` ce806a7b…, `boot-7.1.1-nvx1.img` 0f0ffedb…,
`bl02-v3-nvx1.img` 66229aed…, `bl02-ram-nvx1.img` 2a6ae852….

---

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
