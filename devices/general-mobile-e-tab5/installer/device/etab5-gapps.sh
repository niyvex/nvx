#!/system/bin/sh
# etab5-gapps.sh - LiteGapps modulunun yardimcisi. Android'de root (su) ile, gerekirse TWRP'de calisir.
#   ek XML    LiteGapps'in izin listesinde eksik olan satiri (GMS, PREPARE_FACTORY_RESET) module ekler; eksikse Android acilis dongusune girer.
#             ro.opengles.version bossa 131072 yapar; bos kalirsa Play'de YouTube, Chrome ve Haritalar "uyumlu degil" gorunur (nvx0.1).
#             ROM'da ya da modulde zaten olani eklemez. Modul kurulduktan sonra, yeniden baslatmadan ONCE calisir.
#   kapat     modulu kapatir (silmez); Android bir sonraki acilista Google uygulamalari olmadan gelir
#   kimlik    Google Play kaydi icin GSF kimligini yazar (kisiye ozel, saklanmaz)
A=/data/adb; I=etab5-gms-ek.xml
dur() { echo "HATA: $*"; exit 1; }
izinli() { for f in "$@"; do [ -f "$f" ] && sed -n '/package="com.google.android.gms"/,/<\/privapp-permissions>/p' "$f" | grep -q PREPARE_FACTORY_RESET 2>/dev/null && return 0; done; return 1; }
case "${1:-}" in
  ek)
    # calisan eski modulun dosyalari da /system altinda gorunur; onlar ROM'dan sayilmaz
    rom=0; for f in /system/etc/permissions/*.xml /system/system_ext/etc/permissions/*.xml /system_ext/etc/permissions/*.xml /product/etc/permissions/*.xml /vendor/etc/permissions/*.xml; do
      [ -z "$(find $A/modules/litegapps/system -name "${f##*/}" 2>/dev/null)" ] && izinli "$f" && { rom=1; break; }; done
    gl=0; grep -qs '^ro.opengles.version=.' /system/build.prop /system/system_ext/etc/build.prop /system_ext/etc/build.prop /product/etc/build.prop /vendor/build.prop /vendor/default.prop /vendor/odm/etc/build.prop /odm/etc/build.prop && gl=1
    n=0 # yeni kurulan modul yeniden baslatmaya kadar modules_update'te durur
    for m in $A/modules_update/litegapps $A/modules/litegapps; do
      [ -d $m/system ] || continue; n=1; p=$m/system/product/etc/permissions
      if [ $rom = 0 ] && ! izinli $p/*.xml; then
        mkdir -p $p && cp "$2" $p/$I && chown 0:0 $p/$I && chmod 644 $p/$I && chcon u:object_r:system_file:s0 $p/$I || dur "izin dosyasi module eklenemedi"
        cmp "$2" $p/$I || dur "izin dosyasi module eklenemedi"
      fi
      if [ $gl = 0 ] && ! grep -qs '^ro.opengles.version=' $m/system.prop; then
        [ -z "$(tail -c 1 $m/system.prop 2>/dev/null)" ] || echo >> $m/system.prop # son satir yarim kalmasin
        echo "ro.opengles.version=131072" >> $m/system.prop && chown 0:0 $m/system.prop && chmod 644 $m/system.prop || dur "OpenGL surumu module eklenemedi"
      fi
    done
    [ $n = 1 ] || dur "LiteGapps modulu bulunamadi"; sync; echo "DOGRU izin satiri ve OpenGL surumu tamam";;
  kapat)
    [ -d $A ] || mount -t f2fs /dev/block/mmcblk0p7 /data 2>/dev/null
    n=0; for m in $A/modules_update/litegapps $A/modules/litegapps; do [ ! -d $m ] || { touch $m/disable && n=1; }; done
    [ $n = 1 ] || dur "LiteGapps modulu bulunamadi"; sync; echo "DOGRU LiteGapps kapatildi";;
  kimlik) # bu LiteGapps'te gms, eskilerinde gsf klasorunde
    for f in com.google.android.gms com.google.android.gsf; do for e in "" -wal; do
      k=$(strings /data/data/$f/databases/gservices.db$e 2>/dev/null | grep -o 'android_id[0-9]\{8,\}' | head -n 1); [ -z "$k" ] || { echo "KIMLIK ${k#android_id}"; exit 0; }; done; done
    echo YOK;;
  *) sed -n '2,8p' "$0"; exit 2;;
esac
