# General Mobile E-Tab 5 — Android 15 Go (`nvx1`)

![Android 15 Go](https://img.shields.io/badge/Android%2015%20Go-LineageOS%2022.2-3DDC84?logo=android&logoColor=white)
![Linux 7.3.10](https://img.shields.io/badge/Kernel-Linux%207.3.10%20Mainline-FCC624?logo=linux&logoColor=black)
![TWRP 3.7.1](https://img.shields.io/badge/Recovery-TWRP%203.7.1-4A90E2)
![SELinux](https://img.shields.io/badge/SELinux-Enforcing-success)

**[İndir: `E-Tab5-nvx1-kurulum.zip`](https://github.com/niyvex/nvx/releases/tag/e-tab5-nvx1)** · **[Kurulum Rehberi (TR)](KURULUM.md)** · **[Installation Guide (EN)](INSTALL.md)** · [Sürüm Notları](RELEASE_NOTES.md) · [Third-party](THIRD_PARTY.md) · [nvx ana sayfa](../../README.md)

> [!IMPORTANT]
> - **Yalnız General Mobile E-Tab 5 (MT6592) içindir.** E-Tab 4'e kurmayın ([E-Tab 4 sayfası](../general-mobile-e-tab4/)).
> - Tablet **resmî Android 4.4.2** yazılımında olmalıdır. Android 5.1 veya başka ROM varsa önce resmî 4.4.2'ye dönün.
> - **Kurulum tabletteki her şeyi siler.** Dosyalarınızı yedekleyin ve pili en az **%40** doldurun.
>
> *For the General Mobile E-Tab 5 (MT6592) only. Official Android 4.4.2 is required. Installing erases all data. Press **8** in the menu to switch to English.*

---

## Ekran Görüntüleri / Screenshots

| Ana Ekran / Home Screen | Android 15 · Linux 7.3.10 |
|---|---|
| ![Ana Ekran](screenshots/01-ana-ekran.png) | ![Android sürümü](screenshots/02-android-surumu.png) |
| **Uygulama Çekmecesi / App Drawer** | **Yerleşik Tarayıcı / Built-in Browser** |
| ![Uygulamalar](screenshots/03-uygulamalar.png) | ![Tarayıcı](screenshots/04-tarayici.png) |

<p align="center">
  <strong>Cihaz Ayrıntıları / Device Details</strong><br>
  <img src="screenshots/05-cihaz-ayrintilari.png" alt="Cihaz ayrıntıları" width="60%">
</p>

---

## 3 Adımda Kurulum / Quick Start

1. **İndir:** [Sürüm sayfasından](https://github.com/niyvex/nvx/releases/tag/e-tab5-nvx1) **`E-Tab5-nvx1-kurulum.zip`** dosyasını indirin ve kısa bir klasöre açın (ör. `C:\etab5`). *İçindeki `etab5-nvx1.zip`'i ayrıca açmayın.*
2. **Çalıştır:** Tablette USB hata ayıklamayı açıp bilgisayara bağlayın; Windows'ta `nvx.cmd`, Linux'ta `./nvx.sh` çalıştırın (`adb` gerekir).
3. **Kur:** Menüden **`1` Tam kurulum**'u seçip `evet` yazın. *(Press **`8`** for English.)* TWRP yoksa betik önce yedeğini alıp TWRP'yi yazar, ardından Android 15'i kurar.

Ayrıntılı adımlar, sorun giderme ve stok 4.4.2'ye dönüş: **[KURULUM.md](KURULUM.md)** · **[INSTALL.md](INSTALL.md)**.

---

## Öne Çıkanlar / Highlights

| Çalışanlar / Working | Bilinen Sınırlar / Known Limitations |
|---|---|
| Wi-Fi (2,4 ve 5 GHz), Bluetooth ses, hoparlör, mikrofon | Donanımla video çözme yok (1080p60 takılabilir, 720p60 önerilir) |
| Ön ve arka kamera (loş ışıkta iyileştirilmiş odak) | Wi-Fi yoğunken Bluetooth seste ara sıra kısa kesilme olabilir |
| Dokunmatik, otomatik döndürme, uyku, USB dosya aktarımı (MTP) | Play, eski Chrome 101'i kurar; yerleşik tarayıcıyı kullanın |
| YouTube 1080p 30 fps, Ses Kaydedici, Twelve müzik çalar | Ayarlar > Sıfırla çalışmaz (TWRP'de Wipe > Format Data kullanın) |
| SELinux `Enforcing`, pil yüzdesinin yeniden başlatmada korunması | Kablo takılıyken kapatınca pil resmi yerine ışıklı siyah ekran gelir (önce kabloyu çıkarın) |
| Daha akıcı kaydırma ve liste sonunda parlama efekti | Kalem denenmedi; kamera çok hızlı aç-kapa yapılınca nadiren boş açılabilir |

Tam liste ve SHA-256 / VirusTotal bilgileri: **[RELEASE_NOTES.md](RELEASE_NOTES.md)**.

---

## Sıkça Sorulan Sorular / FAQ

<details>
<summary><strong>Bölüm (partition) boyutları değişiyor mu?</strong></summary>

Hayır. eMMC bölüm tablosu değiştirilmez: `p5` (`1 GB` system) ve `userdata` stok boyutunda kalır; yalnızca stok `cache` (`512 MB`) bölümü `/vendor` için yeniden kullanılır. Repartition riski yoktur ve stok Android 4.4.2'ye tek komutla dönülebilir.

*No. The eMMC partition table is unchanged: `p5` (1 GB system) and `userdata` keep their stock sizes, and only the stock `cache` (512 MB) partition is reused for `/vendor`. There is no repartition risk and you can return to stock 4.4.2.*
</details>

<details>
<summary><strong>Bilgisayar olmadan TWRP'den ZIP kurulabilir mi?</strong></summary>

Şimdilik hayır. Kapalı MediaTek Wi-Fi/Bluetooth dosyaları lisans gereği dağıtılamadığı için betik bunları tabletin kendi stok 4.4.2 sisteminden (veya resmî EBA paketinden) çıkarır, yedeğini alır ve sistemi güvenli şekilde yazar.

*Not for now. Proprietary MediaTek Wi-Fi/Bluetooth firmware cannot be redistributed, so the PC script extracts them from your tablet's stock 4.4.2 (or the official EBA package), makes a backup, and flashes safely.*
</details>

<details>
<summary><strong>Neden eski 3.4 kernel değil de mainline Linux 7.3.10?</strong></summary>

Android 15'in zorunlu tuttuğu güncel eBPF, cgroup v2, SELinux, EROFS ve Lima sürücüleri 12 yıllık 3.4 çekirdeğe sürdürülebilir şekilde uyarlanamaz. Mainline çekirdek daha temiz, güvenli ve güncellenebilir bir temel sunar.

*Android 15 requires modern eBPF, cgroup v2, SELinux, EROFS and Lima drivers that cannot be sustainably backported to a 12-year-old 3.4 kernel.*
</details>

<details>
<summary><strong>Google Play ve Magisk dahil mi?</strong></summary>

Pakette yoktur. Kurulum menüsünden **`2`** (Magisk) ve **`3`** (LiteGapps) seçilerek resmî kaynaklardan SHA-256 doğrulamalı olarak indirilir ve kurulur.

*Not included in the package. Use menu **`2`** (Magisk) and **`3`** (LiteGapps) to download and install them from their official sources with SHA-256 verification.*
</details>

---

## Klasör Yapısı / Folder Layout

| Yol / Path | Açıklama / Description |
|---|---|
| [`KURULUM.md`](KURULUM.md) | Ayrıntılı Türkçe kurulum ve sorun giderme rehberi |
| [`INSTALL.md`](INSTALL.md) | Detailed English installation and troubleshooting guide |
| [`RELEASE_NOTES.md`](RELEASE_NOTES.md) | Sürüm notları, SHA-256 ve VirusTotal bağlantıları |
| [`THIRD_PARTY.md`](THIRD_PARTY.md) | Üçüncü taraf bileşenler ve lisanslar |
| [`installer/`](installer/) | Kurulum betikleri (kaynak inceleme için — hazır paketi Releases'tan indirin) |
| [`screenshots/`](screenshots/) | Kişisel bilgi içermeyen ekran görüntüleri / Clean screenshots |
| [`source/`](source/) | Çekirdek `.config`, aygıt ağacı, yamalar ve [derleme notları](source/BUILDING.txt) |

---

## Teşekkür / Credits

- **Furkan Sonkaya** ([sepkov/linux-etab5](https://github.com/sepkov/linux-etab5)): MT6592 ve E-Tab 5 mainline kernel uyarlaması
- **Frank Wunderlich** ([frank-w/BPI-Router-Linux](https://github.com/frank-w/BPI-Router-Linux)): MediaTek Wi-Fi/Bluetooth sürücüsü
- **B. Kerler** ([mtkclient](https://github.com/bkerler/mtkclient)): ilk TWRP adımının dayandığı USB protokolü
- LineageOS, TeamWin (TWRP), Mesa/Lima, Magisk ve LiteGapps geliştiricileri
