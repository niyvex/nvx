# E-Tab 5 Android 15 kurulum rehberi

**[English guide](INSTALL.md)** · [E-Tab 5 sayfası](README.md) · [Sürüm notu](RELEASE_NOTES.md) · [İndir: `e-tab5-nvx1`](https://github.com/niyvex/nvx/releases/tag/e-tab5-nvx1)

Bu rehber General Mobile E-Tab 5'e (MediaTek MT6592) Android 15 Go kurmayı anlatır. **E-Tab 4'e kurmayın.**

## Başlamadan önce

- **Kurulum tabletteki her şeyi siler.** Fotoğraf, video ve belgelerinizi önce bilgisayara kopyalayın.
- Tablet resmî **Android 4.4.2** yazılımında ya da nvx kurulu olmalı. Android 5.1 veya başka bir ROM varsa önce resmî 4.4.2'ye dönün.
- Pil en az **%40** olsun. Ekran açıkken USB pili doldurmaya yetmez; tableti kapatıp duvar şarjında doldurun.
- Bilgisayarda yedek için yaklaşık 2 GB boş yer ve `adb` gerekir:
  - **Windows:** [SDK Platform-Tools](https://developer.android.com/tools/releases/platform-tools)
  - **Fedora:** `sudo dnf install android-tools`
  - **Ubuntu/Debian:** `sudo apt install adb`

## Kurulum

1. [Sürüm sayfasından](https://github.com/niyvex/nvx/releases/tag/e-tab5-nvx1) **`E-Tab5-nvx1-kurulum.zip`** dosyasını indirin.
2. ZIP'i kısa bir klasöre açın, örneğin `C:\etab5`. İçindeki `etab5-nvx1.zip`'i ayrıca açmayın.
3. Tablette **USB hata ayıklamayı** açın: Ayarlar > Tablet hakkında > Yapım numarasına 7 kez dokunun, sonra Geliştirici seçenekleri > USB hata ayıklama. Açamıyorsanız [bu bölüme](#usb-hata-ayıklama-açılamıyorsa) bakın.
4. Tableti bilgisayara bağlayın, ekrandaki izin sorusunu onaylayın.
5. Windows'ta `nvx.cmd`, Linux'ta `./nvx.sh` çalıştırın.
6. **1 Tam kurulum**'u seçin, sorulunca `evet` yazın.

Gerisini betik yapar: paketi denetler, TWRP yoksa yazar, yedek alır ve Android 15'i kurar. Denemelerde 10-11 dakika sürdü, 25 dakikaya kadar uzayabilir. Veri silinirken birkaç dakika ilerleme görünmemesi normaldir.

> **Kurulum sürerken** kabloyu çekmeyin, betik istemedikçe tuşlara basmayın, bilgisayarı uyutmayın. Tabletin birkaç kez yeniden başlaması ve TWRP ekranının gelmesi normaldir.

Bitince tablette ilk kurulum ekranlarını tamamlayın. Magisk ya da Google uygulamalarını ekleyecekseniz USB hata ayıklamayı yeniden açın ve izin penceresinde "Bu bilgisayara her zaman izin ver"i işaretleyin.

## Magisk ve Google uygulamaları (isteğe bağlı)

İkisi de pakette yoktur; betik resmî adreslerinden indirir ve SHA-256 değerlerini denetler. Verileriniz korunur.

**Magisk (root):** Menüden **2**'yi seçin. Bitince tablette Magisk'i bir kez açın, bildirim iznini verin. "Ek kurulum gerekli" çıkarsa iptal edin.

**Google uygulamaları:** Menüden **3**'ü seçin; Magisk yoksa onu da kurar. Betik beklerken tablette:

1. Magisk'i açın, soldan **Süper kullanıcı**'ya, sonra sol üstteki **+** işaretine dokunun.
2. **Kabuk (Shell)** satırını seçip izin verin. Algılanmazsa kaydı silip yeniden ekleyin.
3. Kurulum bitene kadar kabloyu çıkarmayın.

> **İş bitince Kabuk iznini kapatın** (Magisk > Süper kullanıcı > Kabuk). Açık kalırsa tableti USB'den bağlayan herkes root olur.

**"Cihaz sertifikalı değil" uyarısı:** Google girişi engellerse tableti internete bağlayıp birkaç dakika bekleyin, menüden **7**'yi seçin. Çıkan numarayı https://www.google.com/android/uncertified adresinde tablette kullanacağınız hesapla kaydedin. 10-30 dakika sonra tableti yeniden başlatın. Bu numarayı kimseyle paylaşmayın.

<details>
<summary>Google uygulamalarıyla ilgili diğer sorunlar</summary>

- **YouTube, Chrome ya da Haritalar "uyumlu değil" görünüyor:** Ayarlar > Uygulamalar > Google Play Store > Depolama > Verileri temizle.
- **Play'e ilk girişten sonra ekran siyah kaldı:** tableti yeniden başlatın.
- **Betik LiteGapps'i kuramadı:** Magisk > Modüller > "Depolamadan yükle" > İndirilenler > `litegapps.zip`, sonra yeniden başlatın.
- **Magisk'i kaldırma:** Magisk > Kaldır > Tamamen kaldır. Olmazsa `./nvx.sh update --apply --no-magisk`. Google uygulamaları Magisk'siz çalışmaz.
- **Dosyaları kendiniz indirecekseniz** `indirilen/` klasörüne koyun:

| Dosya | SHA-256 |
|---|---|
| [Magisk 31.1](https://github.com/topjohnwu/Magisk/releases/tag/v31.1) | `89cefac0a318afa39fb3880c45c87b036c05bc1ebf02a7a715b7f8d7c26ac6e7` |
| [LiteGapps core, Android 15 ARM, 4 Aralık 2026](https://sourceforge.net/projects/litegapps/files/litegapps/arm/35/core/2026-12-04/) | `b6b73cfb8420c03d8e79b83b58344dad4445a86af06d86350090cc6c8fa996f7` |

</details>

## Sürüm güncelleme (veriler kalır)

nvx zaten kuruluysa menüden **4 Yalnız sistemi güncelle**'yi seçin. Uygulamalar, hesaplar, dosyalar, Magisk ve Google uygulamaları kalır. Tablette 1,1 GB, bilgisayarda 2 GB boş yer gerekir. Daha eski bir sürüme verileri koruyarak geçilemez.

Yeni sürüm 5 dakikada açılmazsa:

1. Güç tuşuna 15 saniye basıp tableti kapatın, sonra **Ses Açma + Güç** ile TWRP'yi açın.
2. TWRP'de Wipe ve Format Data'ya **dokunmayın**; veriler onlarla silinir.
3. Tableti bilgisayara bağlayın, menüden **5 Geri dönüş**'ü seçip güncellemede alınan `yedek-TARİH` klasörünü gösterin.
4. Betik "güncelleme yedeği, veriler korunur" demelidir. "HER ŞEY silinir" diyorsa klasör yanlıştır, onaylamayın.

## Geri dönüş

Menüden **5 Geri dönüş** ile kurulumdan önceki yedeğe ya da stok Android 4.4.2'ye dönebilirsiniz. Stok dönüş için `system.img` ve `boot.img` bulunan klasör gerekir. İki yol da verileri siler; yalnız güncelleme yedeğinden dönüş silmez.

Yedek; BOOT, RECOVERY, system, cache ve diskin ilk 80 MB'ını içerir, **kişisel dosyalarınızı içermez**. `ilk80MB.bin` tabletin seri numarasını taşır; kimseyle paylaşmayın, başka tablete yazmayın.

## Tableti sıfırlama

**Ayarlar > Sıfırla'yı kullanmayın, çalışmaz.** TWRP'yi açın (tablet kapalıyken Ses Açma + Güç):

- **Her şeyi silmek için:** Wipe > Format Data, `yes` yazın. Tableti başkasına verecekseniz bunu seçin.
- **Dosyaları bırakıp uygulamaları ve ayarları silmek için:** Wipe > Swipe to Factory Reset.

Android 15 yüklü kalır. Google uygulamaları silinir; istiyorsanız menüden 3'ü yeniden seçin.

## Bilinen sorunlar

- Donanımla video çözme yok; 1080p 60 kare takılabilir, 720p 60 kullanın.
- Bluetooth seste Wi-Fi yoğunken kısa kesilmeler olabilir.
- Tablet kablo takılıyken kapatılınca pil resmi gelmiyor; ışığı açık, yazısız siyah bir ekran geliyor. Bu sırada pilin dolup dolmadığı denenmedi. Kapatmadan önce şarj kablosunu çıkarın.
- Kamera hemen yeniden açılınca nadiren görüntü gelmeyebilir; uygulamayı kapatıp açın.
- Ana ekrana dönüş animasyonu takılabilir.
- YouTube'da sesli arama çalışmıyorsa uygulamaya mikrofon izni verin.
- Klavyenin sesle yazma düğmesi için konuşma tanıma servisi gerekir; pakette yoktur.

Tam liste: [Sürüm notu](RELEASE_NOTES.md).

## Sorun giderme

| Sorun | Çözüm |
|---|---|
| Bağlantı koptu | Tableti kapatmayın; betik yeniden bağlanır. |
| Kurulum yarıda kaldı | Tableti kapatmayın, menüden yeniden 1'i seçin. Olmazsa 5 Geri dönüş. |
| Android açılmıyor | Tableti kapatın, Ses Açma + Güç ile TWRP'yi açın, menüden 5 Geri dönüş. |
| Dosya aktarımında tablet görünmüyor | Bildirim panelindeki USB bildirimini genişletip "Dosya aktarımı"nı seçin. |
| İlk açılışta `adb` tableti görmüyor | Normaldir; USB hata ayıklamayı Geliştirici seçeneklerinden açın. |
| Windows tableti tanımıyor (sarı ünlem) | [Google USB Driver](https://developer.android.com/studio/run/win-usb)'ı indirin; Aygıt Yöneticisi > Sürücüyü güncelleştir > "Android ADB Interface". |

Hata bildirirken `logs/` klasöründeki günlüğü [Issues](https://github.com/niyvex/nvx/issues) sayfasına ekleyebilirsiniz. Seri numarası ve MAC adresi gizlenir, yine de göndermeden önce bakın.

### USB hata ayıklama açılamıyorsa

1. Tableti açık ve kabloya takılı tutun, menüden **1**'i seçin.
2. "ŞİMDİ TABLETİ YENİDEN BAŞLAT YA DA KAPAT" yazınca kabloyu çekmeden Güç'e basılı tutun, menüden **Yeniden başlat** ya da **Kapat**'ı seçin. Menü çıkmazsa ekran kararana kadar basılı tutup (yaklaşık 15 saniye) hemen bırakın. Ses tuşlarına basmayın.
3. Tablet kapandı ve betik yarım dakika ilerlemediyse tuşlara basmadan kabloyu çekip yeniden takın.
4. "TWRP YAZILDI" yazınca tablet yeniden başlar. Android açılınca tableti kapatın, kabloyu çekin, **Ses Açma + Güç** ile TWRP'yi açın ve kabloyu takın. Betik kendisi sürdürür; durduysa menüden yeniden 1'i seçin.

"RECOVERY yazılıyor" yazdıktan sonra kabloyu çekmeyin. Çıkarsa Android yine açılır; aynı adımı yineleyin.

- **Windows:** Betik, tabletin açılış kipi için Windows'un kendi seri sürücüsünü ayarlamak isteyebilir. `evet` yazın ve yönetici izni penceresinde **Evet**'e basın.
- **Linux:** USB izni hatasında bu kuralı bir kez ekleyip kabloyu yeniden takın:

```bash
echo 'SUBSYSTEM=="usb", ATTR{idVendor}=="0e8d", TAG+="uaccess", ENV{ID_MM_DEVICE_IGNORE}="1"' | sudo tee /etc/udev/rules.d/52-mtk.rules && sudo udevadm control --reload
```

### Son çare: Android de TWRP de açılmıyor

Betikler önyükleyiciye yazmaz, bu yüzden USB'den kurtarma yolu açık kalır.

1. Güç'e 15 saniye basın, kabloyu çekin, 30 saniye bekleyin, Ses Açma + Güç'ü yeniden deneyin.
2. Olmazsa menüden **6 > 9** ile TWRP'yi yeniden yazın, sonra **5 Geri dönüş**'ü seçin. mtkclient'ın kendi yazma komutu bu çipte takılır, kullanmayın.
3. Preloader, lk, PRO_INFO, NVRAM ve PROTECT bölümlerine yazmayın. Başka tabletin dosyaları seri numarasını ve Wi-Fi ayarını kalıcı olarak bozar.

## Komutlar

Menüdeki işler komutla da yapılır; Windows'ta `./nvx.sh` yerine `nvx.cmd` yazın. **`--apply` yoksa tablete hiçbir şey yazılmaz.**

| Komut | Ne yapar |
|---|---|
| `./nvx.sh verify` | Paketin SHA-256 denetimi |
| `./nvx.sh check` | Tableti TWRP'ye alıp denetler, yazmaz |
| `./nvx.sh full --apply` | Tam kurulum (menü 1) |
| `./nvx.sh install --apply` | TWRP hazırken yedek alır, verileri siler, Android 15'i kurar |
| `./nvx.sh update --apply` | Yalnız sistemi günceller (menü 4) |
| `./nvx.sh magisk --apply` | Magisk'i kurar (menü 2) |
| `./nvx.sh gapps --apply` | Google uygulamalarını kurar (menü 3) |
| `./nvx.sh twrp --apply` | Yalnız TWRP'yi yeniler |
| `./nvx.sh ilktwrp --apply` | TWRP'yi ilk kez yazar |
| `./nvx.sh playid` | Google Play kaydı için numarayı gösterir |
| `./nvx.sh restore --from-backup KLASÖR --apply` | Yedeğe döner |
| `./nvx.sh restore --stock KLASÖR --apply` | Stok Android'e döner |
| `./nvx.sh lang en` | Menüyü İngilizce yapar |

`--backup KLASÖR` yedeğin yerini seçer, `--no-backup` yedeği atlar, `--yes` onay sorusunu atlar.

## Neler denendi, neler denenmedi

**Gerçek tablette denendi:** tam kurulum, sistemi güncelleme, Magisk, Google uygulamaları ve ilk TWRP yazımı (Linux ve Windows 11); stok 4.4.2'ye dönüş (Windows). Bunların çoğu `nvx1`den önceki deneme sürümleriyle yapıldı.

**Henüz denenmedi:**

- Hâlâ stok Android 4.4.2 çalışan bir tablette baştan sona kurulum. TWRP yazımı ve tam kurulum, Android 15 yüklü bir tablette ayrı ayrı denendi.
- Windows 10 ve stok Android 5.1.
- İngilizce menüyle kurulum ve yedekten geri dönüş (yalnız taklit ortamda denendi).
- Wi-Fi/Bluetooth dosyalarını EBA paketinden alma (yalnız bilgisayarda ve öykünücüde denendi).
- Kapalıyken şarjda pilin dolup dolmadığı.

## Wi-Fi ve Bluetooth dosyaları

Wi-Fi/Bluetooth çipi MediaTek'in dört kapalı dosyasını ister. Dağıtım izni bulunmadığı için bunları dağıtmıyorum. Betik onları kurulumdan önce tabletinizdeki Android 4.4.2'den alır. Orada yoksa [resmî EBA paketini](https://cdnvideo.eba.gov.tr/etab_5ROMyukleme.zip) (615 MB) indirir ve yalnız bu dört dosyayı kullanır. Dosyalar bulunamazsa kurulum tablete yazmadan durur.

Paketi kendiniz indirdiyseniz: `./nvx.sh install --apply --rom etab_5ROMyukleme.zip`
SHA-256: `405e409ba6bb38e9fb34d7cd0779c46d53e04e01be43ba1b0b84de58977df081`

Betik ilk TWRP yazımı için MediaTek yükleyicisini ([mtkclient](https://github.com/bkerler/mtkclient) deposundan), Windows'ta ayrıca taşınabilir Python'u (python.org) indirir ve SHA-256 değerlerini denetler. Bilgisayara program kurulmaz.

## Sıkça Sorulan Sorular

- **Bölüm (partition) boyutları değişiyor mu?** Hayır. `p5` (`1 GB` system) ve `userdata` stok boyutunda kalır; yalnızca stok `cache` (`512 MB`) bölümü `/vendor` için yeniden kullanılır. Repartition riski yoktur ve stok Android 4.4.2'ye tek komutla dönülebilir.
- **Bilgisayar olmadan TWRP'den ZIP kurulabilir mi?** Şimdilik hayır. Kapalı MediaTek Wi-Fi/Bluetooth dosyaları lisans gereği dağıtılamadığı için betik bunları tabletin kendi stok 4.4.2 sisteminden (ya da resmî EBA paketinden) çıkarır, yedeğini alır ve sistemi güvenli şekilde yazar.

Garanti yoktur, sorumluluk kullanana aittir.
