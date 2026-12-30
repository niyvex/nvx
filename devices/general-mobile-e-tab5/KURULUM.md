# E-Tab 5 Android 15 kurulum yardımcısı

**English:** the menu is Turkish by default; choose **8 English** in the main menu, or run `nvx.cmd lang en` (Linux: `./nvx.sh lang en`). The choice is remembered. When asked to confirm, type `yes`. This README is in Turkish.

Menü dili ana menüden **8** ile İngilizce ve Türkçe arasında değişir; komutlar iki dilde de aynıdır.

General Mobile E-Tab 5 (MT6592) içindir. **Bu paket nihai sürüm `nvx1`dir (LineageOS 22.2 / Android 15 Go, Linux 7.3.10).** `nvx1.1`-`nvx1.7` yayınlanmamış deneme sürümleriydi; `nvx1` onlardan yenidir ve hepsinin düzeltmelerini içerir. `nvx1.7` ile `nvx1.3` üzerine tek adımda tam kurulum (TWRP yoksa o da), pil yüzdesinin yeniden başlatmada korunması ve kurulum sırasında Güç tuşuna basılmasına karşı uyarılar eklendi. **`nvx1.3` ile yapılan doğrulama:** Linux ve **Windows (`nvx.cmd` / PowerShell 5.1 `tr-TR`)** kurulum betikleri gerçek tablette uçtan uca doğrulandı (`verify`, `check`, `update`, `restore --stock 4.4.2`, `install`, `magisk`, `gapps`, tek MTP). `nvx1.3` düzeltmeleri: üretici MT6592 `SMI`/`RDMA` WUXGA FIFO+Ultra ve `GPU_SMI_L1_LIMIT_4` (`0x843000`) ile Ses Kaydedici dahil **sıfır ekran yırtılması**, LineageOS **`Twelve`** ses/müzik çalar (Ses Kaydedici kayıtlarını doğrudan çalma), `tr-TR` Windows regex düzeltmesi, `s2idle` `cpuidle` `states[1]` (`tick_freeze` / Watchdog), `Etab5WifiOverlay` (`targetName="WifiCustomization"`, `config_wifi5ghzSupport=true`), Bluetooth A2DP TX kuyruğu (`+1`) + SBC `13/14` uyarlamalı paketleme ve `slow-cpu` video codec profili (`1080p30` H.264 akıcı).

**Kurulum tabletteki her şeyi siler.** Başka bir tablette kullanma; betik zaten E-Tab 5 dışındaki cihazı, tanımadığı önyükleyiciyi ve başka TWRP'yi reddeder.

## Gerekenler

- Tablet resmî Android 4.4.2'de ya da bu projenin Android'inde olsun. TWRP'yi önceden kurman gerekmez, menüdeki 1 yoksa onu da yazar. USB hata ayıklama açıksa betik tableti tuşsuz yönetir (nasıl açılır: ["TWRP yoksa"](#twrp-yoksa)).
- Tablette en az %40 pil. USB, ekran açıkken pili beslemeye yetmiyor; tableti kapalıyken duvar şarjında doldur.
- Bilgisayarda yedek için yaklaşık 2 GB boş yer.
- `adb`. Fedora: `sudo dnf install android-tools`. Ubuntu/Debian: `sudo apt install adb`. Windows: Google'ın "SDK Platform-Tools" ZIP'i, https://developer.android.com/tools/releases/platform-tools

## Kullanım

Linux'ta `./nvx.sh`, Windows'ta `nvx.cmd` menüyü açar:

1. **Tam kurulum: TWRP ve Android 15'i kur.** Tabletteki her şey silinir. Bir kez "evet" yazarsın, gerisini betik yapar: paketi denetler, TWRP yoksa yazar ve açar, yedek alır, Android'i kurar. Yaklaşık 25 dakika sürer.
   - Tablet bu sırada birkaç kez yeniden başlar, bağlantı kopup gelir; betik bunu bekler. Tuşlara basma, kabloyu çekme.
   - USB hata ayıklama kapalıysa betik senden tableti yeniden başlatmanı, sonra TWRP'yi bir kez elle açmanı ister (15 dakika bekler) ve kendisi sürdürür.
   - Bir adımda durursa nedenini ve ne yapacağını yazar; menüden yeniden 1'i seç. Yazılmış TWRP yeniden yazılmaz.
   - Kurulum bitince tablette **ilk kurulum ekranlarını** tamamla.
   - Ardından **Ayarlar > Tablet hakkında > Derleme numarası**na 7 kez dokun → **Sistem > Geliştirici seçenekleri > USB hata ayıklama**yı aç.
   - Bilgisayara bağladığında tablet ekranında çıkan **"USB hata ayıklamaya izin verilsin mi?"** penceresinde **"Bu bilgisayara her zaman izin ver"** kutusunu işaretle ve **İzin ver**'e dokun (bunu yapmazsan Magisk ve Google uygulamaları adımı tablete ulaşamaz).
2. **Magisk ekle** (root, isteğe bağlı). Veriler korunur.
   - Kurulum bitince tablette **Magisk** uygulamasını bir kez aç: bildirim sorusuna izin ver, **"Ek kurulum gerekli"** çıkarsa **İptal** et.
3. **Google uygulamalarını ekle** (isteğe bağlı, Magisk'i de kurar). Veriler korunur.
   - Betik beklerken **Magisk > solda Süper kullanıcı > sol üstteki `+` > Kabuk (Shell)** iznini ver (listede kapalı durup algılanmazsa kaydı silip `+` ile yeniden ekle).
   - Kurulum bitince güvenlik için **Kabuk (Shell)** iznini geri kapat (Play kaydı yapacaksan hemen ardından kapat).

Ekran kilidi açıkken dosya aktarımı (MTP) varsayılan olarak etkindir. Tablet bilgisayarda yine de görünmezse USB kipini elle "Dosya aktarımı" yap: bildirim panelini indir, USB bildirimindeki aşağı bakan ok (v) simgesine dokun, bildirimi aç ve "Dosya aktarımı"nı seç. İlk seferde seçilmezse pencereyi kapatıp yeniden seç. Hemen altındaki "USB tethering" (USB üzerinden internet paylaşımı) seçeneğine yanlışlıkla dokunma.

Aynı işler komutla da yapılır. **`--apply` yoksa tablete hiçbir şey yazılmaz.**

| Komut | Ne yapar |
|---|---|
| `./nvx.sh verify` | Paketin SHA-256 denetimi |
| `./nvx.sh check` | Tableti TWRP'ye alır, denetler; yazmaz |
| `./nvx.sh full --apply` | Menüdeki 1: TWRP yoksa yazar, ardından data'yı silip Android 15'i kurar |
| `./nvx.sh install` | Kuru çalıştırma |
| `./nvx.sh install --apply` | Yedek alır, data'yı siler, Android 15'i kurar |
| `./nvx.sh magisk --apply` | Magisk'i indirir, BOOT'u yamalar, uygulamasını kurar |
| `./nvx.sh gapps --apply` | LiteGapps'i indirir, Magisk modülü olarak kurar |
| `./nvx.sh update --apply` | Yalnız sistemi yeniler; veriler, hesaplar, Magisk ve Google uygulamaları kalır. `kur0.1` üzerinden çalışmaz (sertifika farklı) |
| `./nvx.sh twrp --apply` | Yalnız RECOVERY'deki TWRP'yi yeniler |
| `./nvx.sh ilktwrp` | TWRP'siz tableti USB'den denetler; yazmaz |
| `./nvx.sh ilktwrp --apply` | TWRP'yi ilk kez yazar (yalnız RECOVERY) |
| `./nvx.sh restore --from-backup KLASÖR --apply` | Kurulumdan önceki yedeğe döner |
| `./nvx.sh restore --stock KLASÖR --apply` | Stok Android'e döner (`system.img` ve `boot.img`) |

`--backup KLASÖR` yedeğin yerini seçer, `--no-backup` yedeği atlar, `--yes` onay sorusunu atlar. Yazma öncesinde betik "evet" yazmanı ister.

## Yalnız sistemi güncelleme

Tablette bu projenin Android'i (nvx) kuruluysa yeni sürüme menüden **4 Yalnız sistemi güncelle** ile geçilir. Uygulamalar, hesaplar ve dosyalar kalır.

- Tablette 1,1 GB, bilgisayarda 2 GB boş yer gerekir. Magisk'teki Kabuk iznine gerek yoktur.
- Magisk kuruluysa yeni BOOT'a, sistem yazılmadan önce işlenir; yeni sistem Magisk'siz hiç açılmaz. İşlenemezse hiçbir şey değişmez.
- Yazma sırasında hata olursa betik eski sistemi yedekten geri yazar, veriler kalır.
- Yeni sürüm açılmazsa: menü **5 Geri dönüş** > güncelleme yedeği. Bu yedekten dönüş **verileri silmez**. (Kurulum yedeğinden ya da stoktan dönüş siler.)
- Daha eski sürüme verileri koruyarak geçilmez.

### Yeni sürüm açılmazsa: verileri silmeden geri dönüş

1. İlk açılışa 5 dakika tanı. Hâlâ açılmadıysa Güç tuşuna 15 saniye basıp tableti kapat.
2. Ses Açma basılı + Güç ile TWRP'yi aç. TWRP'de **Wipe ve Format Data'ya dokunma**, veriler onlarla silinir.
3. Tableti bilgisayara tak, betikte **5 Geri dönüş**'ten güncellemede alınan `yedek-TARİH` klasörünü seç. Ya da: `./nvx.sh restore --from-backup yedek-TARİH --apply`
4. Betik "Bu, güncelleme yedeği ... veriler korunur" demeli. "Tabletteki HER ŞEY silinir" diyorsa yanlış klasördür; onaylama.
5. system, vendor ve eski BOOT (Magisk'li haliyle) geri yazılır, tablet eski sürümle açılır.

## Süreler (elle yapılan iki kurulumda ölçüldü)

| Adım | Süre |
|---|---|
| Android'den TWRP'ye geçiş | 21-27 sn |
| TWRP'yi yenileyip yeniden açma | açılış 22 sn |
| Data biçimlendirme | **3 dk 45 sn ile 7 dk 7 sn arası, bu sırada ilerleme görünmez** |
| ZIP'i kopyalama (728 MB) | 64 sn |
| Kurma | 1 dk 39 sn |
| Geri okuma | 21 sn |
| Android'in USB'de görünmesi | 73 sn |

Kurulumdan önceki yedek (1,6 GB) bu sürelere ek; süresi ölçülmedi.

İlk açılışta tablet bilgisayara yalnız dosya aktarma (MTP) olarak bağlanır, `adb` görünmez. Bu normaldir. USB hata ayıklamayı Geliştirici seçeneklerinden elle açarsın.

## Yedek

Betik kurulumdan önce BOOT, RECOVERY, system, cache ve diskin ilk 80 MB'ını bilgisayara alıp tabletle karşılaştırır. **Kullanıcı verisi (data) yedeklenmez**; dosyalarını önce kendin kopyala.

`ilk80MB.bin` tabletin seri numarasını ve Wi-Fi ayarını içerir. Kimseyle paylaşma, başka tablete yazma. Betik bu dosyayı hiçbir zaman geri yazmaz.

## Bir şey ters giderse

- **Kurulum sürerken Güç tuşuna basma, tablete dokunma.** Tabletin yeniden başlaması ve kurtarma (TWRP) ekranının gelmesi normaldir; tableti betik yönetir. Tablet yanlışlıkla Android'e açılırsa betik onu bir kez daha TWRP'ye alır; yazma yarıda kaldıysa bunu söyler.
- **Bağlantı koptu:** iş tablette sürer. Tableti kapatma, betik yeniden bağlanır.
- **Kurulum bitmedi:** tableti kapatma, TWRP bellekte çalışıyor. Önce Kur'u yeniden dene, olmazsa Geri dönüş > yedek.
- **Android açılmıyor:** tableti kapat, Ses Açma basılı + Güç ile TWRP'yi aç, Geri dönüş'ü seç.
- **Günlük:** `logs/` klasöründe. Seri numarası, MAC ve ev klasörü adı gizlenir; paylaşmadan önce yine de göz at.

## Tableti sıfırlama

**Ayarlar > Sıfırla'yı kullanmayın.** Bu tablette Android'in sıfırlama isteğini kurtarma moduna aktaracağı bölüm yoktur; istek yarıda kalır ve hiçbir şey silinmez (kaynak koddan çıkarıldı, tablette denenmedi). Bunun yerine TWRP'yi açın:

- **Her şeyi silmek için:** Wipe > Format Data, `yes` yazın. Uygulamalar, ayarlar, fotoğraflar ve indirilenler gider. Tableti başkasına verecekseniz bunu seçin. Kurulum betiği de aynı işlemi kullanır, gerçek tablette denendi.
- **Dosyaları bırakıp uygulamaları ve ayarları silmek için:** Wipe > Swipe to Factory Reset. Dahili depolamadaki dosyalar kalır. Yalnız öykünücüde denendi.
- **Advanced Wipe'a girmeyin.** Sıfırlama için gerekmez.

İkisinden sonra da Android 15 yüklü kalır ve ilk kurulum ekranı gelir. Google uygulamaları silinir; geri istiyorsanız menü 3'ü yeniden çalıştırın.

## Bilinen sorunlar

- **Kapatmadan önce şarj kablosunu çıkar.** Kablo takılıyken kapatılan tablet yeniden açılır. Kapalıyken şarj ekranı henüz yok.
- **YouTube'da mikrofon (sesli arama) çalışmıyor:** YouTube'a mikrofon izni verilmemiştir. Ayarlar > Uygulamalar > YouTube > İzinler'den mikrofona izin ver.
- **YouTube'da 1080p 60 FPS video kasabilir.** 720p 60 FPS kullan.
- **Ana ekrana dönüş animasyonu takılabilir.** Sınır, tabletin grafik işlemcisinin gücü.
- **Klavyedeki mikrofon düğmesi (sesle yazma)** için bir konuşma tanıma servisi gerekir; pakette yoktur.

## Windows sürücüsü

Tablet görünmüyorsa ve Aygıt Yöneticisi'nde sarı ünlemli bir aygıt varsa adb sürücüsü eksiktir. Google USB Driver'ı indir (https://developer.android.com/studio/run/win-usb), aygıta sağ tıkla, "Sürücüyü güncelleştir" ile o klasörü göster; listeden "Android ADB Interface" seçilir. TWRP'ye geçince tablet yeni bir aygıt sayılabilir ve aynı adım bir kez daha gerekebilir. Kurulum Windows'ta gerçek tabletle denendi; elle sürücü kurma adımı ayrıca denenmedi.

## TWRP yoksa

Menüdeki **1 Tam kurulum** bu adımı kendisi yapar. Yalnız TWRP'yi yazmak istersen menüden **6 Doğrulama, test ve TWRP** > **9**'u seç (`./nvx.sh ilktwrp --apply`, Windows'ta `nvx.cmd ilktwrp --apply`). **8** aynı denetimi yapar ama hiçbir şey yazmaz; önce onu dene.

Linux'ta gerçek tablette denendi (30 Aralık 2026): stok kurtarma yazılımının üzerine TWRP yazıldı, geri okundu ve kendiliğinden açıldı. Windows 11'de de gerçek tablette, menüden denendi (30 Aralık 2026): eksik sürücü betikle ayarlandı, TWRP yazıldı, geri okundu ve kendiliğinden açıldı. USB hata ayıklama kapalıyken Windows 11'de denetim (8) ve yazma (9), Linux'ta denetim (8) geçti. Denemeler, stok RECOVERY'si geri konmuş ama Android 15 yüklü bir tablette yapıldı; Android'i de stok 4.4.2 olan tablette ve Windows 10'da denenmedi.

Yalnız RECOVERY bölümü yazılır. Android'e, verilere, önyükleyiciye ve seri numarası gibi tablete özel bölümlere dokunulmaz. Tablet stok Android **4.4.2** yazılımlı olmalıdır; betik çipi, disk boyunu, bölüm düzenini ve önyükleyiciyi denetler, biri tutmazsa yazmadan durur. Android 5.1 ya da başka bir ROM yüklüyse önce resmî 4.4.2'ye dön.

**Tuşsuz yol (önerilen):** Tablette Ayarlar > Tablet hakkında > Yapım numarasına 7 kez dokun, Geliştirici seçenekleri'nden **USB hata ayıklama**yı aç, kabloyu tak, ekrandaki izin sorusunu onayla. Menüden 9'u seç. Betik tableti kendisi yeniden başlatır, açılışın başında yakalar, yazar, geri okur, sonra TWRP'yi açar. Tabletin bağlantısı bu sırada birkaç kez kopup gelir, ekran siyah kalabilir; kabloya dokunma. "TWRP HAZIR VE AÇIK" yazınca menüden 1'i (Tam kurulum) seç.

**USB hata ayıklama açılamıyorsa:**

1. Tablet açık, kablo takılı olsun. Pil en az %40 olsun.
2. Menüden 9'u seç. "ŞİMDİ TABLETİ YENİDEN BAŞLAT YA DA KAPAT" yazınca kabloyu çekmeden Güç'e basılı tut. Menü çıkarsa **Yeniden başlat** ya da **Kapat**'ı seç; çıkmazsa ekran kararana kadar basılı tut (yaklaşık 15 saniye), kararınca hemen bırak. Ses tuşlarına basma. Bağlanamazsa betik yeniden başlatmanı bir kez daha ister. Tablet kapandı ve betik yarım dakika içinde ilerlemediyse hiçbir tuşa basmadan kabloyu çekip yeniden tak.
3. "TWRP YAZILDI" yazınca tablet kendiliğinden yeniden başlar. Android açılınca kapat, kabloyu çek, **Ses Açma basılı + Güç** ile TWRP'yi aç.
4. Kabloyu tak, menüden 1'i (Tam kurulum) seç.

Eski RECOVERY önce `yedek-ilk-...` klasörüne alınır. "RECOVERY yazılıyor" yazdıktan sonra kabloyu çekme; yine de çıkarsa Android açılır, aynı adımı yeniden çalıştırman yeter. Ekran siyah kalırsa Güç'e yaklaşık 15 saniye basılı tut.

- **Linux:** USB izni hatası çıkarsa şu kuralı bir kez ekle, kabloyu yeniden tak:
  `echo 'SUBSYSTEM=="usb", ATTR{idVendor}=="0e8d", TAG+="uaccess", ENV{ID_MM_DEVICE_IGNORE}="1"' | sudo tee /etc/udev/rules.d/52-mtk.rules && sudo udevadm control --reload`
- **Windows 10/11:** Windows, tabletin açılış kipine (Aygıt Yöneticisi'nde kısa süre görünen "MT65xx Preloader") kendiliğinden sürücü kurmaz. Betik bunu fark eder, "evet" yazmanı ister ve Windows'un yönetici izni penceresini açar; **Evet**'e bas. Windows'un kendi seri sürücüsü seçilir, başka bir şey indirilmez. Bu bir kez yapılır; tableti başka bir USB girişine takarsan yeniden istenebilir. "Sürücü ayarlanamadı" yazarsa Android açılınca aynı adımı yeniden seç. Geri almak için: Aygıt Yöneticisi > Görünüm > Gizli aygıtları göster > Bağlantı noktaları > gri "USB Seri Cihaz" ya da "USB Serial Device" > Aygıtı kaldır.
- Betik iki dosyayı resmî adresinden indirir, SHA-256'sı tutmazsa kullanmaz: MediaTek yükleyicisi `MTK_AllInOne_DA_mt6590.bin` ([mtkclient](https://github.com/bkerler/mtkclient) deposu) ve yalnız Windows'ta taşınabilir Python 3.12.10 (python.org). Bilgisayara program kurulmaz.

## Son çare

Tablet ne Android'e ne TWRP'ye giriyorsa: betikler preloader'a ve lk'ye hiç yazmadığı için USB'den kurtarma yolu açık kalır.

1. Güç tuşuna 15 saniye bas, kabloyu çek, 30 saniye bekle, Ses Açma basılı + Güç'ü bir kez daha dene.
2. Olmazsa ve tablette stok önyükleyici duruyorsa "TWRP yoksa" bölümündeki adımla RECOVERY'ye TWRP'yi yeniden yaz, TWRP açılınca menüden Geri dönüş'ü seç. mtkclient'ın kendi yazma komutu bu çipte takılıyor, onu kullanma.
3. Preloader, lk, PRO_INFO, NVRAM ve PROTECT bölümlerine yazma. Başka tabletin NVRAM, PRO_INFO ya da PROTECT dosyası seri numarasını ve Wi-Fi ayarını kalıcı bozar.

## İsteğe bağlı: Magisk ve Google uygulamaları

İki adım da gerçek tablette geçti; veriler korundu. LiteGapps'in izin listesindeki eksik satırı betik kendisi ekler; Android yine de açılmazsa modülü kapatıp tableti önceki haline döndürür. İkisi de pakette bulunmaz; betik onları resmî adreslerinden `indirilen/` klasörüne indirir ve SHA-256'sı tutmazsa kullanmaz. İnternet yoksa dosyayı kendin indirip oraya koyabilirsin.

| Dosya | Adres | SHA-256 |
|---|---|---|
| Magisk 31.1 | https://github.com/topjohnwu/Magisk/releases/tag/v31.1 | `89cefac0a318afa39fb3880c45c87b036c05bc1ebf02a7a715b7f8d7c26ac6e7` |
| LiteGapps core, Android 15 ARM, 4 Aralık 2026 | https://sourceforge.net/projects/litegapps/files/litegapps/arm/35/core/2026-12-04/ | `b6b73cfb8420c03d8e79b83b58344dad4445a86af06d86350090cc6c8fa996f7` |

- **Magisk:** BOOT, TWRP'de Magisk'in kendi betiğiyle yamalanır. Yalnız bu paketin BOOT'u yamalanır. Sonunda tablette Magisk uygulamasını bir kez aç, bildirim sorusuna izin ver, "Ek kurulum gerekli" çıkarsa iptal et.
- **Google uygulamaları:** Betik beklerken tablette Kabuk iznini ver:
  1. Magisk'i aç. Bildirim sorusuna izin ver; "Ek kurulum gerekli" çıkarsa iptal et.
  2. Solda "Süper kullanıcı"ya, sonra sol üstteki "+" işaretine dokun. Ekran 1 dakikada kapanır; kapanırsa Güç'e basıp devam et.
  3. "Kabuk" (Shell) satırını seçip izin ver. Listede kapalı duruyorsa ve açınca algılanmazsa kaydı silip "+" ile yeniden ekle.

  İzni görünce betik kendiliğinden sürer; 5 dakikada görmezse yeniden sorar. Bitene kadar kabloyu çıkarma.
- **YouTube, Chrome ya da Haritalar Play'de "uyumlu değil" görünüyorsa:** betik OpenGL sürümünü Google uygulamalarıyla birlikte denetler ve gerekirse düzeltir. Play'e daha önce girilmişse Play Store'un verisini de temizler. Elle: Ayarlar > Uygulamalar > Google Play Store > Depolama > Verileri temizle.
- **Siyah ekran:** Google Play'e ilk girişten sonra ekran siyah kalırsa tableti yeniden başlat.
- **Betik LiteGapps'i kuramazsa:** Magisk'te solda Modüller > "+" (ya da "Depolamadan yükle") > İndirilenler > `litegapps.zip`; bitince "Yeniden başlat".
- **Kabuk iznini geri al:** İş ve varsa Google Play kaydı bitince Magisk > Süper kullanıcı > "Kabuk" anahtarını **kapat**. Açık kalırsa USB'den bağlanan herkes root olur.
- **Kabuk iznini kapat:** Google uygulamalarını kurmayacaksan ya da kurulumu bittiyse kapatman önerilir: Magisk > solda Süper kullanıcı > "Kabuk" (Shell) anahtarı.
- **Magisk'i kaldırma:** Magisk > Kaldır > Tamamen kaldır. Olmazsa `./nvx.sh update --apply --no-magisk` yamasız BOOT'u geri yazar. Google uygulamaları Magisk'siz çalışmaz, Google hesabı tabletten düşebilir.

### Google Play kaydı (yalnız giriş engellenirse)

Tablet Play sertifikalı değildir. Google "cihaz sertifikalı değil" deyip girişi engellemezse bu bölümü atla.

1. Tableti internete bağla, birkaç dakika bekle.
2. Menüden **7 Google Play kaydı**'nı seç (`./nvx.sh playid`), istenirse Kabuk iznini ver. Çıkan numara tabletine özeldir; yalnız ekranda gösterilir, kimseyle paylaşma.
3. https://www.google.com/android/uncertified adresine tablette kullanacağın Google hesabıyla gir, numarayı yaz, "Kayıt"a tıkla. Numara düğmenin altında görünüyorsa tamamdır.
4. 10-30 dakika bekle, tableti yeniden başlat, Play Store'a gir.
5. Kabuk iznini geri al.

## Sınananlar ve sınanmayanlar

`nvx1`: yayından önceki son deneme sürümü `nvx1.7`den farkı sistemdeki düzeltmeler ve kurulum betiğindeki sürüm karşılaştırmasıdır (`nvx1`, `nvx1.7`den yeni sayılır). `nvx1.7` gerçek tablette denendi (30 Aralık 2026): tek adımda tam kurulum Linux'ta menüden, Windows 11'de `full` komutuyla geçti (10-11 dakika). Windows 11'de sistemi güncelleme, Magisk ve Google uygulamaları da geçti. O tablette TWRP zaten kurulu olduğu için TWRP adımı atlandı.

Gerçek tablette, Windows PowerShell 5.1 ile, `nvx1.3` paketiyle (29 Aralık 2026): paket denetimi, TWRP'ye geçiş, stok 4.4.2'ye dönüş, temiz kurulum, Magisk, Google uygulamaları, Wi-Fi/Bluetooth dosyalarının stok 4.4.2'den alınması. Linux betiğiyle de aynı paketle temiz kurulum, Magisk ve Google uygulamaları gerçek tablette geçti.

Gerçek tablette denenmeyenler:

- TWRP'nin olmadığı tablette menü 1'in baştan sona akışı (TWRP yazımı ve tam kurulum ayrı ayrı denendi).
- Güç tuşuna basılınca betiğin tableti yeniden TWRP'ye alması (yalnız sahte adb ile).
- TWRP'nin ilk yazılışı: Android'i de stok 4.4.2 olan tablette ve Windows 10'da (denemeler, Android 15 yüklü tablette stok RECOVERY'nin üzerine, Linux ve Windows 11'de yapıldı).
- İngilizce menüyle kurulum, Magisk ve Google uygulamaları (yalnız sahte adb ile).
- Güncelleme ya da kurulum yedeğinden geri dönüş ve açılış döngüsünden kendiliğinden dönüş (yalnız sahte adb ve öykünücüyle).
- Wi-Fi/Bluetooth dosyalarını indirilen EBA paketinden alma (yalnız bilgisayarda ve öykünücüde).
- Stok Android 5.1.

## Wi-Fi ve Bluetooth dosyaları

Tabletin Wi-Fi/Bluetooth çipi, MediaTek'e ait dört kapalı dosya ister (`WIFI_RAM_CODE_MT6582`, `mt6572_82_patch_e1_0_hdr.bin`, `mt6572_82_patch_e1_1_hdr.bin`, `WMT_SOC.cfg`). Dağıtım izni bulunmadığı için **paylaşılan pakette bulunmazlar ve biz dağıtmıyoruz.** Yardımcı, kurulumdan önce dosyaları sırayla şuralardan alır, SHA-256'larını denetler ve kurulumdan sonra yerine koyar:

1. **Tabletin kendisi.** Android 4.4.2 yüklüyse indirme gerekmez. Android 5.1'deki dosyalar farklıdır, kullanılmaz.
2. **Resmî EBA paketi:** https://cdnvideo.eba.gov.tr/etab_5ROMyukleme.zip (615 MB, Android 4.4.2 öğretmen sürümü). Yardımcı indirir ya da indirdiğin dosyayı kullanır: `./nvx.sh install --apply --rom etab_5ROMyukleme.zip`. Paketten yalnız bu dört dosya alınır, ROM tablete yazılmaz.

EBA paketinin SHA-256'sı: `405e409ba6bb38e9fb34d7cd0779c46d53e04e01be43ba1b0b84de58977df081`. Dosyalar bulunamazsa kurulum, tablete hiçbir şey yazmadan durur.

**Pakette `firmware.txt` yoksa** kapalı dosyalar ZIP'in içindedir; o paket yalnız kişisel kullanım içindir, paylaşılmaz.

## Geliştirici

`sina/sina.sh` betikleri sahte `adb` ile sınar (`PWSH=/yol/pwsh` verilirse Windows betiğini). `sina/ilk_sina.py`, `ilk-twrp.py`'yi taklit tabletle sınar. `ilk-twrp.py` GPLv3'tür, protokolü mtkclient'a dayanır. Yeni sürümde yalnız `surumler.conf` değişir, sonra `paketle.sh` paketi hazırlar. Paylaşılacak ZIP'i `firmware_ayir.py` üretir; tarifi `FIRMWARE_TARIF` satırına yazılır. Kurulumun dayandığı kayıt: `../notlar/KURULUM_VE_GERI_DONUS.md`, "Uygulanan kurulum".
