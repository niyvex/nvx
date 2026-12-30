> **Yalnız General Mobile E-Tab 5 (MT6592) içindir. E-Tab 4'e kurmayın.** E-Tab 4 dosyaları: [`e-tab4-nvx1.1`](https://github.com/niyvex/nvx/releases/tag/e-tab4-nvx1.1)
> For the General Mobile E-Tab 5 (MT6592) only. Do not install on an E-Tab 4.

> **Önce okuyun:** Tablet resmî Android **4.4.2** yazılımında olmalıdır. Menüden **1**'i seçip bir kez onaylayın: betik TWRP yoksa yazar, ardından Android 15'i kurar. TWRP yazımı ve tam kurulum Linux ve Windows 11'de gerçek tablette ayrı ayrı denendi, ama o tablette Android 15 yüklüydü. Hâlâ stok 4.4.2 çalışan bir tablette baştan sona ve Windows 10'da henüz denenmedi.
> The tablet must be on the official Android 4.4.2 software. Choose **1** in the menu and confirm once: the script writes TWRP if it is missing, then installs Android 15. Writing TWRP and the full install were each tested on a real tablet from Linux and Windows 11, but that tablet was running Android 15. The whole path on a tablet still running stock 4.4.2, and Windows 10, have not been tested.

## Türkçe

E-Tab 5 için ilk herkese açık sürüm: Android 15 Go (LineageOS 22.2), Linux 7.3.10, derleme `BP1A.250505.005-nvx1`.

**İndirilecek dosya: `E-Tab5-nvx1-kurulum.zip`.** ZIP'i açın, Windows'ta `nvx.cmd`, Linux'ta `./nvx.sh` çalıştırın. İçindeki `etab5-nvx1.zip`'i ayrıca açmayın. `-source` ile biten dosyalar kaynak kodudur, kurulum için gerekmez.

Menü Türkçe açılır, **8** ile İngilizceye geçer. Bilgisayarda `adb` gerekir.

**Kurulum tabletteki her şeyi siler.** Önce dosyalarınızı yedekleyin, tableti en az %40 şarj edin. Ayrıntılı rehber paketteki `README.md`.

### Çalışanlar
- Wi-Fi (2,4 ve 5 GHz), Bluetooth ses (A2DP), hoparlör, mikrofon
- Ön ve arka kamera, dokunmatik, otomatik döndürme, uyku
- Ekranda yırtılma düzeltildi, YouTube 1080p 30 kare akıcı
- Ses Kaydedici ve Twelve müzik çalar, USB dosya aktarımı (MTP)
- SELinux `Enforcing`
- Pil yüzdesi yeniden başlatmada korunur
- Arka kamera loş ışıkta daha doğru odaklanır
- Listeler ve ana ekran daha akıcı kayar
- Liste sonunda esneme yerine parlama efekti görünür
- Stok Android 4.4.2'ye dönüş (Windows'ta gerçek tablette denendi)

### Bilinen sınırlar
- Donanımla video çözme yok; 1080p 60 kare video takılabilir, 720p 60 kullanın.
- Bluetooth seste ara sıra kısa kesilmeler olabilir. Bu çipte Wi-Fi ve Bluetooth aynı birimi paylaşıyor; ikisi birlikte yoğun çalışınca ses paketi gecikebiliyor. Dinlerken büyük indirme yapmayın ya da kablolu kulaklık kullanın.
- Play, Chrome'un 2022'den kalma 101 sürümünü kurar; güvenlik güncellemesi almaz. Yerleşik tarayıcıyı kullanın.
- Kalem hiç denenmedi.
- Kamera kapatılıp hemen açılınca ya da uygulamaya geri dönünce nadiren görüntü gelmeyebilir; uygulamayı kapatıp yeniden açın.
- Tableti Ayarlar'dan sıfırlamayın, çalışmaz. TWRP'de Wipe > Format Data kullanın.
- Pil yüzdesi gerilimden tahmin edilir. Şarj kablosu çekilince ilk yarım saatte 5-10 puan inebilir, sonra normale döner. TWRP'deki yüzde Android'dekinden düşük görünebilir. Uykuda ölçülen tüketim saatte yaklaşık 2 puan.
- Kurulum sürerken betik istemedikçe Güç tuşuna basmayın; tabletin yeniden başlaması ve TWRP ekranı normaldir.
- Kapatmadan önce şarj kablosunu çıkarın. Tablet kablo takılıyken kapatılınca pil resmi gelmiyor; ışığı açık, yazısız siyah bir ekran geliyor.
- Google uygulamaları ve Magisk pakette yoktur. İsterseniz betik onları resmî adreslerinden indirir. Tablet Play sertifikalı değildir.
- Google uygulamaları adımında Kabuk'a verdiğiniz root iznini iş bitince kapatın.

### Wi-Fi/Bluetooth dosyaları
MediaTek'in dört kapalı dosyasını dağıtmıyorum. Betik onları tabletinizdeki Android 4.4.2'den ya da resmî EBA paketinden alır.

## English

First public E-Tab 5 build: Android 15 Go (LineageOS 22.2), Linux 7.3.10. Download `E-Tab5-nvx1-kurulum.zip`, unpack it and run `nvx.cmd` (Windows) or `./nvx.sh` (Linux). Installing erases the tablet. The menu opens in Turkish; press **8** for English. `adb` is required. The guide in the package is in Turkish.

Works: Wi-Fi 2.4/5 GHz, Bluetooth audio, speaker, microphone, both cameras, touch, rotation, sleep, MTP. The rear camera focuses more reliably in dim light. Lists and the home screen scroll more smoothly. The end of a list glows instead of stretching. Not available: hardware video decoding, factory reset from Settings (use Wipe > Format Data in TWRP). Bluetooth audio can drop out briefly: Wi-Fi and Bluetooth share one unit in this chip, and audio packets can be late when both are busy; wired audio is fine. Play installs Chrome 101 from 2022, which gets no security updates; use the built-in browser. The camera may rarely show no picture when it is reopened right after closing or when you return to the app; close the app and open it again. The battery percentage is estimated from the voltage and can drop 5-10 points in the first half hour after unplugging; TWRP may show a lower value than Android. Do not press Power while installing unless the script asks. The pen has not been tested. Unplug the cable before you turn the tablet off; otherwise you get a lit black screen with no text instead of the battery picture. The four proprietary MediaTek Wi-Fi/Bluetooth files are not included; the script takes them from your tablet or the official EBA package.

## Kaynak kodu ve teşekkür / Source and credits

Bu sürümdeki GPL ikililerinin kaynağı aynı sayfadaki `-source.tar.xz` dosyalarındadır. / The source of the GPL binaries is attached to this release.

- **Furkan Sonkaya** ([sepkov/linux-etab5](https://github.com/sepkov/linux-etab5)): MT6592 ve E-Tab 5 mainline kernel uyarlaması, kernel'imin temeli / the MT6592 and E-Tab 5 mainline port my kernel is based on
- **Frank Wunderlich** ([frank-w/BPI-Router-Linux](https://github.com/frank-w/BPI-Router-Linux)): MediaTek Wi-Fi/Bluetooth sürücüsü / driver
- **B. Kerler** ([mtkclient](https://github.com/bkerler/mtkclient)): ilk TWRP adımının dayandığı USB protokolü / the USB protocol behind the first TWRP step
- LineageOS, TeamWin (TWRP), Mesa/Lima, Magisk, LiteGapps

## SHA-256
```
a4046a8dab82fd53db0c8bcf3da3ccc64d51ff36e4b7a7a5f1cfd2cda2bfec34  E-Tab5-nvx1-kurulum.zip
ece8e58353783bae29371c1012333d7abf6a5ed8937a118b6cbc6a7c3c98663e  E-Tab5-android-and-twrp-source.tar.xz
7956f7a1ff0b2111fe8fc8c55f3da478ce5ad3217bc78b03370758b27d659eb8  E-Tab5-gpl-third-party-source.tar.xz
56b3a673b17eb07c89a6aca7ae9abed6297a703722c2bf5e0093c2a7baeaf3d0  E-Tab5-linux-7.3.10-nvx1-source.tar.xz
50ceb12a7708fefa05ca25c62ad9f20e0afc183274d0050572f951ecdea4414a  E-Tab5-linux-7.3.10-twrp-nvx0.11-source.tar.xz
```

VirusTotal (31.12.2026): [betikler ve rehber / scripts and guide](https://www.virustotal.com/gui/file/c8288f070580738cb7531b0a52c5caa0929d339d1893612481f48c16caf8456d) 0/66 · [TWRP](https://www.virustotal.com/gui/file/f6f6ef33f9077a428f75f3743490ba8931048dc865def2aa5f9426c69433fcd2) 0/60. Kurulum ZIP'i 650 MB sınırını aştığı için bütün olarak taranmadı; Android imajı bu taramaya dahil değildir. / The full ZIP is over VirusTotal's 650 MB limit, so the Android image was not scanned.

Garanti yoktur, sorumluluk kullanana aittir. General Mobile ya da MEB ile bağlantısı yoktur. / No warranty. Not affiliated with General Mobile or the Ministry of National Education.
