#!/system/bin/sh
# etab5-twrp.sh - E-Tab 5'te, TWRP'nin ICINDE calisir (nvx.sh / nvx.ps1 /tmp'ye kopyalar).
# Bolum duzeni tutmazsa hicbir komut calismaz. Her yazma geri okunup SHA-256 ile karsilastirilir.
# NVRAM, PRO_INFO, PROTECT, lk ve preloader'a yazan bir komut YOKTUR.
#   kontrol                 tabletin durumu, AD=deger satirlari (yalniz okur)
#   ozet PART               bolumun SHA-256'si (5,6,8,9)
#   ilk80                   diskin ilk 80 MB'ini /tmp/ilk80.img'ye kopyalar (yedek icin, yalniz okur)
#   format-data             /data'yi yeni Android icin bicimler
#   hazirla MIB             /data/nvx-kurulum klasorunu acar, en az MIB bos yer ister
#   topla                   /data/nvx-kurulum'u siler
#   kur ZIP SHA             kurulum ZIP'ini TWRP ile kurar, uc bolumu geri okur
#   yaz IMG PART SHA        ham imaji bolume yazar (5,6,8)
#   yaz-twrp IMG SHA        RECOVERY'ye TWRP yazar, 10 MB'a sifirla tamamlar
#   firmware-al TARIF       Wi-Fi/Bluetooth dosyalarini tabletteki sistemden /tmp/nvx-fw'ye kopyalar (stok p5 ya da nvx p6, yalniz okur)
#   firmware TARIF          /tmp/nvx-fw'deki dosyalari p6'daki yerlerine yazar, vendor'un tamamini denetler
#   magisk APK SHA BOY OZET  BOOT'u resmi Magisk APK'sinin kendi betigiyle yamalar ve p8'e yazar
#                           (BOY/OZET: paketteki yamasiz BOOT'un boyu ve SHA-256'si; baska BOOT yamalanmaz)
#   magisk-hazirla ZIP SHA [APK SHA]  guncelleme icin: ZIP'teki yeni BOOT'u /tmp'de yamalar, bolume YAZMAZ (tabletteki Magisk'in kendi
#                           dosyalariyla; onlar eksikse APK ile). Guncelleme baslamadan calisir, yama tutmazsa hicbir sey degismemis olur
#   magisk-koy              magisk-hazirla'nin yamaladigi BOOT'u p8'e yazar (yeni sistem Magisk'siz hic acilmasin diye yeniden baslatmadan once)
#   stok-cache              p6'yi stok Android'in okuyacagi bos ext4 yapar
#   data-otomatik           p5'teki sisteme gore /data'yi bicimler (ext4 = stok, erofs = yeni Android)
#   basla KOMUT...          komutu arka planda baslatir; USB kopsa da surer
#   oku N                   isin gunlugunu N. satirdan sonra yazar, sonda SAY <satir>
D=/dev/block/mmcblk0; S=/sys/class/block/mmcblk0; G=/tmp/nvx-is.log; Y=/data/nvx-kurulum
LK=fd1b8f92754a477391e6d92195ee9922ee6147da7c5da51e31fadd14b1c9c094
dur() { echo "HATA: $*"; exit 1; }
# bolum: baslangic ve boyut, 512 baytlik sektor (p8 = BOOT, p9 = RECOVERY; p2/p3 PROTECT, dokunulmaz)
duzen() { case "$1" in 5) echo 163840 2097152;; 6) echo 2260992 1048576;; 8) echo 60672 20480;; 9) echo 81152 20480;; *) return 1;; esac; }
for p in 5 6 8 9; do
  [ "$(cat ${S}p$p/start 2>/dev/null) $(cat ${S}p$p/size 2>/dev/null)" = "$(duzen $p)" ] || dur "bolum duzeni E-Tab 5'e uymuyor (p$p); hicbir sey yazilmadi"
done
[ "$(cat ${S}p7/start 2>/dev/null)" = 3309568 ] || dur "bolum duzeni E-Tab 5'e uymuyor (p7); hicbir sey yazilmadi"
[ "$(getprop ro.product.device)" = etab5 ] || dur "bu TWRP E-Tab 5 icin degil"

ozet() { sha256sum "$1" | cut -d' ' -f1; }
bas() { echo 3 > /proc/sys/vm/drop_caches; head -c "$2" "${D}p$1" | sha256sum | cut -d' ' -f1; }
yazilan() { t=0; for q in "$@"; do set -- $(cat ${S}p$q/stat); t=$((t + $7)); done; echo $((t * 512)); }
tur() { case "$(dd if=${D}p$1 bs=1 skip=1024 count=4 2>/dev/null | od -An -tx1 | tr -d ' \n')" in e2e1f5e0) echo erofs; return;; esac
  [ "$(dd if=${D}p$1 bs=1 skip=1080 count=2 2>/dev/null | od -An -tx1 | tr -d ' \n')" = 53ef ] && echo ext4 || echo bilinmiyor; }
kurulu() { # yeni Android'in surumu: nvx (ortak sertifika) | eski (kur0.1, baska sertifika) | yok
  [ "$(tur 5)" = erofs ] || { echo yok; return; }
  mkdir -p /tmp/nvx-sis; mount -t erofs -o ro ${D}p5 /tmp/nvx-sis 2>/dev/null
  grep -q '^ro.*display.id=.*-nvx[0-9]' /tmp/nvx-sis/system/build.prop 2>/dev/null && echo nvx || echo eski; umount /tmp/nvx-sis 2>/dev/null; }
surumu() { # kurulu nvx surumu (nvx0.1 gibi), yoksa bos
  [ "$(tur 5)" = erofs ] || return; mkdir -p /tmp/nvx-sis; mount -t erofs -o ro ${D}p5 /tmp/nvx-sis 2>/dev/null
  sed -n 's/^ro\..*display\.id=.*-\(nvx[0-9][0-9.]*\).*/\1/p' /tmp/nvx-sis/system/build.prop 2>/dev/null | head -n 1; umount /tmp/nvx-sis 2>/dev/null; }
MD="busybox magisk magiskboot magiskinit magiskpolicy init-ld util_functions.sh boot_patch.sh"
magisk_durumu() { # yok | tam (BOOT yamali, Magisk'in dosyalari yerinde) | eksik (Magisk kullanilmis ama dosyalari eksik); yalniz okur
  bagli 7 || mount -t f2fs ${D}p7 /data 2>/dev/null; q=/data/adb/magisk
  for f in $MD; do [ -f $q/$f ] || { [ -e /data/adb/magisk.db ] && echo eksik || echo yok; return; }; done
  t=/tmp/nvx-md; rm -rf $t; mkdir -p $t; cp $q/magiskboot $t/; chmod 755 $t/magiskboot; head -c 10485760 ${D}p8 > $t/boot.img
  (cd $t && ./magiskboot unpack boot.img && [ -f ramdisk.cpio ] && ./magiskboot cpio ramdisk.cpio test) >/dev/null 2>&1; [ $? = 1 ] && [ -f $t/ramdisk.cpio ] && echo tam || echo yok; rm -rf $t; }
bagli() { grep -q "^${D}p$1 " /proc/mounts; }
coz() { # PART: butun baglama noktalarini kaldirir
  n=0
  while bagli $1; do
    n=$((n + 1)); [ $n -le 12 ] || dur "p$1 hala bagli: $(grep "^${D}p$1 " /proc/mounts | cut -d' ' -f2 | tr '\n' ' ')"
    m=$(grep "^${D}p$1 " /proc/mounts | tail -n 1 | cut -d' ' -f2); umount "$m" 2>/dev/null || sleep 1
  done
}
data_bagla() { bagli 7 || mount -t f2fs ${D}p7 /data 2>/dev/null || mount -t ext4 ${D}p7 /data 2>/dev/null || dur "/data baglanamadi"; }
ilerle() { # PID TOPLAM TABAN PART...: is bitene kadar ilerleme yazar
  pid=$1; top=$2; tab=$3; shift 3
  while kill -0 $pid 2>/dev/null; do
    c=$(( $(yazilan "$@") - tab )); [ $c -le $top ] || c=$top
    [ $c -le 0 ] || echo "PROGRESS $c $top"
    sleep 2
  done
  wait $pid
}
yaz() { # IMG PART SHA
  [ -f "$1" ] || dur "$1 yok"; set -- "$1" "$2" "$3" $(duzen $2); b=$(stat -c %s "$1")
  [ "$b" -gt 0 ] && [ "$b" -le $(($5 * 512)) ] || dur "imaj p$2'ye sigmiyor"
  case $2 in 8|9) [ "$(head -c 8 "$1")" = 'ANDROID!' ] || dur "acilis imaji degil, hicbir sey yazilmadi";; esac
  [ "$(ozet "$1")" = "$3" ] || dur "tablete kopyalanan imaj bozuk, hicbir sey yazilmadi"
  coz $2; tb=$(yazilan $2)
  dd if="$1" of=${D}p$2 bs=1048576 conv=fsync 2>/tmp/nvx-dd.txt & ilerle $! $b $tb $2 || { cat /tmp/nvx-dd.txt; dur "p$2 yazilamadi"; }
  echo "SYNC p$2"; sync
  [ "$(bas $2 $b)" = "$3" ] || dur "p$2 geri okumasi tutmadi"
  echo "DOGRU p$2 ($b bayt)"
}
# stok kernelin okuyabildigi ext4: 23 Aralik yedegindeki stok dosya sistemleriyle ayni ozellikler
stok_ext4() { coz $1; mke2fs -F -q -t ext4 -b 4096 -I 256 -L "$3" -E nodiscard \
  -O none,has_journal,ext_attr,resize_inode,filetype,extent,sparse_super,large_file,uninit_bg ${D}p$1 $2 2>&1 || dur "p$1 bicimlenemedi"; sync; echo "DOGRU p$1 stok icin bicimlendi"; }
format_data() {
  # Yeni Android kuruluysa TWRP /data turunu vendor'daki fstab'dan alir ve ext4 yapar; o zaman ayni f2fs dogrudan yapilir (TWRP'nin make_f2fs ayarlariyla).
  if [ "$(getprop fstab.additional)" = 1 ]; then
    twrp unmount data 2>&1 | grep -v tzdata; coz 7
    make_f2fs -g android -O project_quota,extra_attr ${D}p7 $(( $(cat ${S}p7/size) / 8 - 4 )) 2>&1 | tail -n 3
    mount -t f2fs ${D}p7 /data || dur "/data bicimlendikten sonra baglanamadi"
  else twrp format data 2>&1 | grep -v tzdata; fi
  data_bagla; grep -q "^${D}p7 /data f2fs " /proc/mounts || dur "/data f2fs olarak bicimlenemedi"
  [ ! -e /data/app ] && [ ! -e /data/system ] || dur "/data silinmedi"
  echo "DOGRU /data bicimlendi"
}

FW=/tmp/nvx-fw
firmware_al() { # TARIF
  rm -rf $FW; mkdir -p $FW /tmp/nvx-b5 /tmp/nvx-b6; coz 5; coz 6
  case "$(tur 5)" in ext4) mount -t ext4 -o ro,noload ${D}p5 /tmp/nvx-b5 2>/dev/null;; esac
  [ "$(tur 6)" != erofs ] || mount -t erofs -o ro ${D}p6 /tmp/nvx-b6 2>/dev/null
  r=0; while read -r a b h y e; do [ "$a" != vendor ] || continue
    for k in /tmp/nvx-b5/etc/firmware/$a /tmp/nvx-b6/firmware/mediatek/mt6592/$a; do
      [ ! -f $k ] || [ "$(ozet $k)" != "$h" ] || { cp $k $FW/$a; break; }; done
    [ -f $FW/$a ] || r=1; done < "$1"
  umount /tmp/nvx-b5 2>/dev/null; umount /tmp/nvx-b6 2>/dev/null
  [ $r = 0 ] && echo "DOGRU Wi-Fi/Bluetooth dosyalari tablette bulundu" || echo "YOK bu tabletteki sistemde gereken Wi-Fi/Bluetooth dosyalari yok"
}
firmware_yaz() { # TARIF
  while read -r a b h y e; do [ "$a" = vendor ] || [ "$(ozet $FW/$a 2>/dev/null)" = "$h" ] || dur "$a eksik ya da bozuk"; done < "$1" || exit 1
  coz 6
  while read -r a b h y e; do [ "$a" != vendor ] || continue
    for o in $(echo "$y" | tr , ' '); do
      if [ $((o % 4096)) = 0 ]; then dd if=$FW/$a of=${D}p6 bs=4096 seek=$((o / 4096)) conv=notrunc 2>/tmp/nvx-dd.txt; else dd if=$FW/$a of=${D}p6 bs=1 seek=$o conv=notrunc 2>/tmp/nvx-dd.txt; fi || { cat /tmp/nvx-dd.txt; dur "$a yazilamadi"; }
    done; done < "$1" || exit 1
  sync; set -- $(grep '^vendor ' "$1"); [ "$(bas 6 $2)" = "$3" ] || dur "p6 geri okumasi tutmadi"
  rm -rf $FW; echo "DOGRU Wi-Fi/Bluetooth dosyalari yerinde, vendor tamam"
}

apk_ac() { # APK: Magisk'in dosyalarini $M/b'ye cikarir
  rm -rf $M; mkdir -p $M/a $M/b; unzip -qo "$1" 'lib/armeabi-v7a/*' 'assets/*' -d $M/a || dur "Magisk dosyasi acilamadi"
  for f in $M/a/lib/armeabi-v7a/lib*.so; do n=${f##*/lib}; cp $f $M/b/${n%.so}; done; cp $M/a/assets/*.sh $M/b/; chmod 755 $M/b/*
}
yamala() { # $M/b/boot.img -> $M/b/new-boot.img
  (cd $M/b && BOOTMODE=true PREINITDEVICE=mmcblk0p7 KEEPVERITY=true KEEPFORCEENCRYPT=true ASH_STANDALONE=1 ./busybox sh ./boot_patch.sh boot.img) > $M/kayit 2>&1; r=$?
  grep '^[-!] ' $M/kayit; [ $r = 0 ] && [ -s $M/b/new-boot.img ] || dur "Magisk yamasi basarisiz, hicbir sey yazilmadi"
  (cd $M/b && rm -f ramdisk.cpio && ./magiskboot unpack new-boot.img >/dev/null 2>&1; ./magiskboot cpio ramdisk.cpio test >/dev/null 2>&1; [ $? = 1 ]) || dur "yamali imaj denetimden gecmedi, hicbir sey yazilmadi"
  [ "$(stat -c %s $M/b/new-boot.img)" -le 10485760 ] || dur "yamali imaj BOOT'a sigmiyor, hicbir sey yazilmadi"
}
YB=/tmp/nvx-boot-magisk.img
magisk_hazirla() { # ZIP SHA [APK SHA]
  M=/tmp/nvx-magisk; rm -f $YB $YB.sha; [ "$(ozet "$1")" = "$2" ] || dur "tablete kopyalanan ZIP bozuk, hicbir sey yazilmadi"
  if [ -n "${3:-}" ]; then [ "$(ozet "$3")" = "$4" ] || dur "Magisk dosyasi bozuk, hicbir sey yazilmadi"; apk_ac "$3"; APKLI=1
  else data_bagla; rm -rf $M; mkdir -p $M/b; for f in $MD; do cp /data/adb/magisk/$f $M/b/ || dur "tabletteki Magisk'in dosyalari eksik, hicbir sey yazilmadi"; done; chmod 755 $M/b/*; fi
  unzip -p "$1" boot.img > $M/b/boot.img; set -- $(unzip -p "$1" imajlar.txt | grep '^p8 ')
  [ "$(ozet $M/b/boot.img)" = "$4" ] || dur "ZIP'teki BOOT bozuk, hicbir sey yazilmadi"
  yamala; mv $M/b/new-boot.img $YB; ozet $YB > $YB.sha; rm -rf $M/a; [ -n "${APKLI:-}" ] || rm -rf $M; echo "DOGRU yeni BOOT Magisk ile hazir (henuz yazilmadi)"
}

magisk() { # APK SHA BOY OZET
  M=/tmp/nvx-magisk; [ "$(ozet "$1")" = "$2" ] || dur "Magisk dosyasi bozuk, hicbir sey yazilmadi"
  [ "$(kurulu)" = nvx ] || dur "tablette bu projenin Android'i (nvx) kurulu degil, hicbir sey yazilmadi"
  apk_ac "$1"
  if [ "$(bas 8 $3)" != "$4" ]; then
    head -c 10485760 ${D}p8 > $M/b/boot.img; (cd $M/b && ./magiskboot unpack boot.img >/dev/null 2>&1 && ./magiskboot cpio ramdisk.cpio test >/dev/null 2>&1); r=$?
    [ $r = 1 ] && [ -f $M/b/ramdisk.cpio ] && { rm -rf $M; echo "DOGRU BOOT zaten Magisk'li, yazilmadi"; return; }
    dur "BOOT bu paketin BOOT'u degil, yamalanmadi. Once paketi kur ya da guncelle"
  fi
  head -c $3 ${D}p8 > $M/b/boot.img
  yamala
  yaz $M/b/new-boot.img 8 "$(ozet $M/b/new-boot.img)"
  dosya_koy; rm -rf $M; echo "DOGRU Magisk BOOT'a yazildi"
}
dosya_koy() { # Magisk'in kendi kurtarma kurulumundaki gibi: uygulamanin istedigi dosyalar /data/adb/magisk'e konur; modullere dokunulmaz
  data_bagla; Q=/data/adb/magisk; rm -rf $Q; mkdir -p $Q; chmod 700 /data/adb
  for f in busybox magisk magiskboot magiskinit magiskpolicy init-ld util_functions.sh boot_patch.sh addon.d.sh; do cp $M/b/$f $Q/ || dur "Magisk dosyalari kopyalanamadi"; done
  chown -R 0:0 $Q; chmod -R 755 $Q; chcon u:object_r:adb_data_file:s0 /data/adb 2>/dev/null; chcon -R u:object_r:adb_data_file:s0 $Q 2>/dev/null; sync
}

case "${1:-}" in
  kontrol)
    echo "TWRP=$(getprop ro.twrp.version)"
    [ "$(dd if=$D bs=512 skip=59904 count=768 2>/dev/null | sha256sum | cut -d' ' -f1)" = $LK ] && echo LK=bilinen || echo LK=farkli
    echo "PIL=$(cat /sys/class/power_supply/adc-battery/capacity 2>/dev/null)"
    echo "SISTEM=$(tur 5)"; echo "KURULU=$(kurulu)"; echo "SURUMU=$(surumu)"; echo "MAGISK=$(magisk_durumu)"; echo "VERI_MB=$(( $(cat ${S}p7/size) / 2048 ))";;
  ozet) duzen $2 >/dev/null || dur "p$2 izinli degil"; coz $2; ozet ${D}p$2;;
  ilk80) dd if=$D of=/tmp/ilk80.img bs=1048576 count=80 2>/dev/null && ozet /tmp/ilk80.img;;
  format-data) format_data;;
  hazirla) data_bagla; rm -rf $Y; b=$(df -k /data | tail -n 1 | awk '{print int($4/1024)}')
    [ "$b" -ge "$2" ] || dur "/data'da $b MB bos yer var, $2 MB gerekli"; mkdir -p $Y; echo "DOGRU hazirlik klasoru acildi ($b MB bos)";;
  topla) rm -rf $Y; sync; echo "DOGRU gecici dosyalar silindi";;
  kur)
    [ "$(ozet "$2")" = "$3" ] || dur "tablete kopyalanan ZIP bozuk, hicbir sey yazilmadi"
    L=$(unzip -p "$2" imajlar.txt); [ "$(echo "$L" | cut -d' ' -f1,2 | tr '\n' ' ')" = "p5 system.img p6 vendor.img p8 boot.img " ] || dur "ZIP icerigi beklenen gibi degil, hicbir sey yazilmadi"
    top=0; for b in $(echo "$L" | cut -d' ' -f3); do top=$((top + b)); done
    echo "ZIP saglam, TWRP kuruyor (once paket denetlenir, 1-2 dakika ilerleme gorunmez)"
    tb=$(yazilan 5 6 8); twrp install "$2" > /tmp/nvx-twrp.txt 2>&1 & ilerle $! $top $tb 5 6 8
    grep -v tzdata /tmp/nvx-twrp.txt
    grep -q "Kurulum tamam" /tmp/nvx-twrp.txt || dur "TWRP kurulumu bitiremedi"
    echo "SYNC geri okuma"
    echo "$L" | while read p n b h; do [ "$(bas ${p#p} $b)" = "$h" ] && echo "DOGRU $p $n" || dur "$p geri okumasi tutmadi"; done || exit 1;;
  yaz) case "$3" in 5|6|8) ;; *) dur "p$3 izinli degil";; esac; yaz "$2" "$3" "$4";;
  yaz-twrp)
    [ "$(ozet "$2")" = "$3" ] || dur "tablete kopyalanan TWRP imaji bozuk, hicbir sey yazilmadi"
    [ "$(stat -c %s "$2")" -le 10485760 ] || dur "TWRP imaji RECOVERY'ye sigmiyor"
    truncate -s 10485760 "$2"; yaz "$2" 9 "$(ozet "$2")";;
  firmware-al) firmware_al "$2";; firmware) firmware_yaz "$2";;
  magisk-hazirla) magisk_hazirla "$2" "$3" "${4:-}" "${5:-}";;
  magisk-koy) [ -s $YB.sha ] || dur "hazirlanmis BOOT yok"; yaz $YB 8 "$(cat $YB.sha)"; M=/tmp/nvx-magisk; [ ! -d $M/b ] || { dosya_koy; rm -rf $M; }; rm -f $YB $YB.sha;;
  magisk) magisk "$2" "$3" "$4" "$5";;
  stok-cache) stok_ext4 6 130816 cache;;
  data-otomatik) case "$(tur 5)" in
      ext4) stok_ext4 7 7214592 userdata;;
      erofs) format_data;;
      *) dur "p5'teki sistem taninmadi, /data'ya dokunulmadi";; esac;;
  basla) shift
    [ -f $G ] && ! grep -q '^NVX_RC=' $G && [ -d "/proc/$(cat /tmp/nvx-is.pid 2>/dev/null)" ] && dur "onceki is hala suruyor"
    : > $G; setsid sh -c 'echo $$ > /tmp/nvx-is.pid; sh "$0" "$@" >> '$G' 2>&1; echo "NVX_RC=$?" >> '$G "$0" "$@" </dev/null >/dev/null 2>&1 &
    echo BASLADI;;
  oku) [ -f $G ] || dur "is gunlugu yok (tablet yeniden baslamis olabilir)"
    n=$(wc -l < $G); [ "$n" -le "$2" ] || sed -n "$(($2 + 1)),${n}p" $G; echo "SAY $n";;
  *) sed -n '2,25p' "$0"; exit 2;;
esac
