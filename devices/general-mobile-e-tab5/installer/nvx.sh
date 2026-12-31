#!/usr/bin/env bash
# nvx.sh - E-Tab 5 (MT6592) Android 15 kurulum yardimcisi, Linux.
# Parametresiz calistirinca menu acilir. Alt komutlar:
#   ./nvx.sh verify   [--package | --hash DOSYA | --archive DOSYA | --backup KLASOR]
#   ./nvx.sh check                                     tableti TWRP'ye alir ve denetler (yazmaz)
#   ./nvx.sh full     [--apply] [--yes]                tam kurulum: TWRP yoksa yazar, ardindan install (menu 1)
#   ./nvx.sh install  [--apply] [--yes] [--backup KLASOR | --no-backup]
#   ./nvx.sh update   [--apply] [--yes] [--backup KLASOR | --no-backup]   (veriler korunur)
#   ./nvx.sh twrp     [--apply] [--yes]                RECOVERY'deki TWRP'yi paketteki surumle degistirir
#   ./nvx.sh ilktwrp  [--apply] [--yes]                TWRP'yi ilk kez yazar (stok 4.4.2, tablet kapali, USB); --apply yoksa yalniz okur
#            [--rom etab_5ROMyukleme.zip]               Wi-Fi/Bluetooth dosyalari tablette yoksa: indirdigin resmi EBA paketi
#   ./nvx.sh magisk   [--apply] [--yes]                resmi Magisk'i indirir, BOOT'u yamalar (veriler korunur)
#   ./nvx.sh gapps    [--apply] [--yes]                LiteGapps'i indirir, Magisk modulu olarak kurar (Magisk yoksa once onu)
#   ./nvx.sh playid                                    Google Play kaydi icin GSF kimligi (yalniz ekranda)
#   ./nvx.sh restore  (--from-backup KLASOR | --stock KLASOR) [--apply] [--yes]
#   ./nvx.sh lang     tr|en                            menu dili / menu language
# --apply yoksa kuru calistirmadir: tablete hicbir sey yazilmaz, tablet yeniden baslatilmaz.
set -uo pipefail
PKG=$(cd "$(dirname "$0")" && pwd); DS=/tmp/etab5-twrp.sh; YER=/data/nvx-kurulum
SURUM="" DURUM="" KUR_ZIP="" TWRP_IMG="" TWRP_SURUM="" BOOT_BOY="" BOOT_SHA="" MAGISK_AD="" MAGISK_URL="" MAGISK_SHA="" GAPPS_AD="" GAPPS_URL="" GAPPS_SHA="" EBA_AD="" EBA_URL="" EBA_SHA="" DA_AD="" DA_URL="" DA_SHA=""
while IFS='=' read -r k v; do case "$k" in SURUM|DURUM|KUR_ZIP|TWRP_IMG|TWRP_SURUM|BOOT_BOY|BOOT_SHA|MAGISK_AD|MAGISK_URL|MAGISK_SHA|GAPPS_AD|GAPPS_URL|GAPPS_SHA|EBA_AD|EBA_URL|EBA_SHA|DA_AD|DA_URL|DA_SHA) printf -v "$k" '%s' "${v%$'\r'}";; esac; done < "$PKG/surum.txt" 2>/dev/null

# ---------- gunluk (seri no, MAC, GSF kimligi ve ev klasoru gizlenir; saat satir yazilirken alinir) ----------
maske() {
  if command -v perl >/dev/null; then perl -MPOSIX=strftime -pe 'BEGIN{$|=1} s/(android_id\D{0,3})\d{6,}/$1<gsf>/gi; s/(?<![0-9A-Fa-f:])(?:[0-9A-Fa-f]{2}:){5}[0-9A-Fa-f]{2}(?![0-9A-Fa-f:])/<mac>/g; s/(?<![0-9A-Za-z-])(?=[A-Z]*[0-9])[A-Z0-9]{12,}(?![0-9A-Za-z-])/<seri>/g; s/\Q$ENV{HOME}\E/~/g; $_ = strftime("[%H:%M:%S] ", localtime) . $_'
  else sed -u -E -e 's/([0-9A-Fa-f]{2}:){5}[0-9A-Fa-f]{2}/<mac>/g' -e 's/\b[A-Z]*[0-9][A-Z0-9]{11,}\b/<seri>/g' -e "s#$HOME#~#g"; fi
}
exec 3>&1 # gunluge girmeyen cikti (GSF kimligi)
if [ -z "${NVX_LOG:-}" ]; then
  mkdir -p "$PKG/logs"; export NVX_LOG="$PKG/logs/etab5-$(date +%Y%m%d-%H%M%S).log"
  exec > >(tee >(maske >> "$NVX_LOG" 2>/dev/null)) 2>&1
fi
if { : >/dev/tty; } 2>/dev/null; then TTY=1; else TTY=0; fi
canli()  { [ $TTY = 1 ] && { printf '\r%-100s' "$(T "$1")" >/dev/tty; } 2>/dev/null || true; }
canlisil() { [ $TTY = 1 ] && { printf '\r%-100s\r' "" >/dev/tty; } 2>/dev/null || true; }

# ---------- dil: metinler Turkce yazilir, Ingilizcesi dil-en.txt'ten gelir ({} degisken yeridir). Secim dil.txt'te kalir ----------
DIL=${NVX_DIL:-$(cat "$PKG/dil.txt" 2>/dev/null)}; [ "$DIL" = en ] && [ -f "$PKG/dil-en.txt" ] || DIL=tr
declare -A SOZ=(); KRE=(); KEN=()
dil_yukle() {
  [ "$DIL" = en ] && [ ${#KRE[@]} = 0 ] || return 0; local a b
  while IFS=$'\t' read -r a b; do [ -z "$a" ] || SOZ["$a"]=$b; done < <(grep -v '^[^'$'\t'']*{}' "$PKG/dil-en.txt")
  while IFS= read -r a; do KRE+=("$a"); done < <(grep '^[^'$'\t'']*{}' "$PKG/dil-en.txt" | cut -f1 | sed -e 's/[][\.*^$+?(){}|]/\\&/g' -e 's/\\{\\}/(.*)/g')
  while IFS= read -r a; do KEN+=("$a"); done < <(grep '^[^'$'\t'']*{}' "$PKG/dil-en.txt" | cut -f2)
}
cevir() { # tek satir; sonuc REPLY'de
  local b=$1 i j o; local -a m; REPLY=$b
  case "$b" in ""|*[!0-9]*) ;; *) return 0;; esac; [ -n "$b" ] || return 0
  o=${SOZ["$b"]:-}; [ -z "$o" ] || { REPLY=$o; return 0; }
  case "$b" in " "*) o=${b%%[! ]*}; [ "$o" != "$b" ] || return 0; cevir "${b#"$o"}"; REPLY=$o$REPLY; return 0;; "HATA: "*) cevir "${b#HATA: }"; REPLY="ERROR: $REPLY"; return 0;; esac
  for i in "${!KRE[@]}"; do
    [[ $b =~ ^${KRE[i]}$ ]] || continue; m=("${BASH_REMATCH[@]}"); o=${KEN[i]}; local r=""
    for ((j = 1; j < ${#m[@]}; j++)); do cevir "${m[j]}"; r+="${o%%"{}"*}$REPLY"; o=${o#*"{}"}; done; REPLY=$r$o; return 0
  done; REPLY=$b
}
T() { if [ "$DIL" = en ]; then cevir "$1"; printf '%s' "$REPLY"; else printf '%s' "$1"; fi; }
echo() { # tek metinli echo cevrilir
  if [ "$DIL" != en ] || [ $# != 1 ]; then builtin echo "$@"; return; fi
  local l REPLY; while IFS= read -r l; do cevir "$l"; printf '%s\n' "$REPLY"; done <<< "$1"
}
ceviri() { local l; while IFS= read -r l || [ -n "$l" ]; do echo "$l"; done; }
dil_sec() { DIL=$1; { printf '%s\n' "$1" > "$PKG/dil.txt"; } 2>/dev/null; [ -f "$PKG/dil-en.txt" ] || DIL=tr; dil_yukle; }
dil_yukle

# ---------- ortak ----------
baslik() { printf '\n== %s\n' "$(T "$*")"; }
hata()   { echo "HATA: $*"; return 1; }
bekle()  { [ -t 0 ] && read -r -p "$(T "Devam için Enter...")" _ || true; }
evet()   { case "$(printf '%s' "$1" | tr -d ' \r' | LC_ALL=C tr '[:upper:]' '[:lower:]')" in evet|e|yes|y) return 0;; esac; return 1; }
ozet()   { sha256sum "$1" | cut -d' ' -f1; }
mb()     { echo $(( ($1 + 524288) / 1048576 )); }
sure()   { printf '%02d:%02d' $(($1 / 60)) $(($1 % 60)); }
cerceve() { printf '\n================================================================\n'; local x; for x in "$@"; do echo "  $x"; done; printf '================================================================\n'; }
onay()   { local a; [ "$YES" = 1 ] && return 0; read -r -p "$(T "Devam etmek için evet yaz"): " a || return 1; evet "$a" || hata "vazgeçildi, tablete hiçbir şey yazılmadı"; }
gerek()  { command -v "$1" >/dev/null || hata "$1 bulunamadı. adb için: Fedora 'sudo dnf install android-tools', Ubuntu/Debian 'sudo apt install adb'"; }
paket_denetle() { [ -f "$PKG/$KUR_ZIP" ] && [ -n "$KUR_ZIP" ] && (cd "$PKG" && sha256sum -c --quiet SHA256SUMS) && echo "Paket sağlam ($SURUM)." || hata "paket eksik ya da bozuk; yeniden indir, kurma"; }
yedek_denetle() { # KLASOR: yalniz bozuk ya da eksik dosyalari yazar
  local h n k=0; [ -s "$1/SHA256SUMS" ] || { hata "SHA256SUMS yok: $1"; return 1; }
  while read -r h n; do n=${n#\*}; [ "$(sha256sum < "$1/$n" 2>/dev/null | cut -d' ' -f1)" = "$h" ] || { echo "BOZUK $n"; k=1; }; done < "$1/SHA256SUMS"; return $k
}
paket_ozeti() { awk -v f="$1" '$2 == f {print $1}' "$PKG/SHA256SUMS"; }
yer_var() { local b; b=$(df -Pk "$1" | awk 'NR==2{print int($4/1024)}'); [ "$b" -ge "$2" ] || hata "bilgisayarda $b MB boş yer var, $2 MB gerekli ($1)"; }

# ---------- baglanti ----------
durum() { # yok | cok | izin | unauthorized | offline | device | recovery | sideload
  local l; l=$(timeout 15 adb devices 2>/dev/null | tr -d '\r' | sed 1d | grep -v '^[[:space:]]*$' | grep -v '^\*')
  if [ -z "$l" ]; then echo yok
  elif [ -z "${ANDROID_SERIAL:-}" ] && [ "$(printf '%s\n' "$l" | wc -l)" -gt 1 ]; then echo cok
  else [ -z "${ANDROID_SERIAL:-}" ] || l=$(printf '%s\n' "$l" | grep -F "$ANDROID_SERIAL"); case "$l" in "") echo yok;; *"no permissions"*) echo izin;; *) printf '%s\n' "$l" | awk '{print $NF}';; esac; fi
}
prop()   { timeout 10 adb shell getprop "$1" </dev/null 2>/dev/null | tr -d '\r'; }
ds()     { timeout "${SN:-60}" adb shell "sh $DS $*" </dev/null 2>&1 | tr -d '\r'; }
ipucu() {
  case "$1" in
    yok) echo "Tablet görünmüyor. Kabloyu ve portu dene. TWRP'yi tuşla aç: tablet kapalıyken Ses Açma basılı + Güç.";;
    cok) echo "Birden fazla cihaz bağlı. Yalnız E-Tab 5'i takılı bırak.";;
    izin) echo "Linux USB izni yok. 'android-udev-rules' (Fedora/Arch) ya da 'android-sdk-platform-tools-common' (Ubuntu) paketini kur, kabloyu çıkarıp tak.";;
    unauthorized) echo "Tabletin ekranındaki USB hata ayıklama izin sorusunu onayla.";;
    offline) echo "Bağlantı takıldı, yeniden kuruluyor.";;
  esac
}
bekle_durum() { # ISTENEN SANIYE [DUR]: durum gelene kadar bekler, takilirsa adb'yi yeniler; DUR durumu gorulurse hemen 1 doner
  local t0 d son="" yenile; t0=$(date +%s); yenile=$((t0 + 40))
  while [ $(( $(date +%s) - t0 )) -lt "$2" ]; do
    d=$(durum); [ "$d" = "$1" ] && { canlisil; return 0; }
    [ "$d" != "${3:-}" ] || break
    if [ "$d" != "$son" ]; then son=$d; [ "$d" = yok ] || { canlisil; ipucu "$d"; }; fi
    if [ "$d" = offline ] || [ "$d" = yok ]; then
      [ "$(date +%s)" -lt $yenile ] || { yenile=$(( $(date +%s) + 40 )); adb kill-server >/dev/null 2>&1; adb start-server >/dev/null 2>&1; }
    fi
    canli "Bekleniyor: $1 ($(sure $(( $(date +%s) - t0 ))))"; sleep 1
  done
  canlisil; return 1
}
twrp_hazir() { # TWRP acildiktan sonra USB bir kez mtp,adb'ye gecer; o anda baslayan is kopar
  local i; echo "TWRP USB bağlantısının oturması bekleniyor (en çok 25 sn)..."
  for i in $(seq 25); do case "$(prop sys.usb.state)" in *mtp*) break;; esac; sleep 1; done
  sleep 2; bekle_durum recovery 30 || { hata "TWRP bağlantısı kararlı değil"; return 1; }
}
twrp_ac() { # tableti TWRP'ye yeniden baslatir; Guc tusuyla Android'e acilirsa bir kez daha gonderir
  local n i o
  for n in 1 2; do
    o=$(durum); timeout 20 adb reboot recovery; for i in $(seq 20); do [ "$(durum)" = "$o" ] || break; sleep 1; done
    bekle_durum recovery 150 device && return 0
    [ "$(durum)" = device ] && [ $n = 1 ] || return 1
    echo "Tablet TWRP yerine Android'e açıldı (Güç tuşuna basılmış olabilir). Yeniden TWRP'ye alınıyor, tablete dokunma."
  done
}
twrp_al() { # tableti TWRP'ye getirir, kimligini ve duzenini denetler; yazmaz
  local d m k; d=$(durum)
  if [ "$d" = offline ] || [ "$d" = unauthorized ]; then ipucu "$d"; bekle_durum device 90; d=$(durum); fi
  case "$d" in
    recovery) echo "Tablet zaten kurtarma modunda.";;
    device)
      m=$(prop ro.product.device); [ "${m,,}" = etab5 ] || { hata "bağlı cihaz E-Tab 5 değil ($m)"; return 1; }
      echo "Tablet Android $(prop ro.build.version.release) ile açık ($(prop ro.build.display.id)). TWRP'ye geçiliyor, yaklaşık 20-30 saniye."
      echo "Kurtarma (TWRP) ekranı ve ekranın kararması bu işte normaldir. İş bitene kadar Güç tuşuna basma, tablete dokunma; tablet sonunda kendisi yeniden başlar."
      twrp_ac || { hata "TWRP açılmadı, tablete hiçbir şey yazılmadı. Tableti kapat, Ses Açma basılı + Güç ile TWRP'yi elle aç, sonra yeniden dene. TWRP hiç kurulmadıysa menüden 6 > 8'i seç."; return 1; };;
    sideload) hata "tablet sideload bekliyor; TWRP ekranında iptal edip yeniden dene"; return 1;;
    cok) ipucu cok; return 1;;
    *) ipucu "$d"; echo "Tablet bekleniyor (en çok 3 dakika)..."; bekle_durum recovery 180 device || { [ "$(durum)" != device ] || { twrp_al; return; };  hata "TWRP görünmedi, tablete hiçbir şey yazılmadı"; return 1; };;
  esac
  m=$(prop ro.product.device); k=$(prop ro.twrp.version)
  [ "$m" = etab5 ] && [[ "$k" == 3.7.1_12-nvx* ]] || { hata "kurtarma modu bu projenin E-Tab 5 TWRP'si değil (cihaz: ${m:-?}, sürüm: ${k:-?}). Başka TWRP ile kurulmaz."; return 1; }
  twrp_hazir || return 1
  timeout 30 adb push "$PKG/device/etab5-twrp.sh" $DS >/dev/null || { hata "yardımcı betik kopyalanamadı"; return 1; }
  k=$(ds kontrol); echo "$k"
  case "$k" in *HATA*) return 1;; *VERI_MB=*) ;; *) hata "tablet denetimi yarım kaldı"; return 1;; esac
  SISTEM=$(sed -n 's/^SISTEM=//p' <<< "$k"); KURULU=$(sed -n 's/^KURULU=//p' <<< "$k"); SURUMU=$(sed -n 's/^SURUMU=//p' <<< "$k"); MAGISK=$(sed -n 's/^MAGISK=//p' <<< "$k"); PIL=$(sed -n 's/^PIL=//p' <<< "$k")
  grep -q '^LK=bilinen' <<< "$k" || { hata "önyükleyici (lk) sınanan sürüm değil (öğretmen modeli ya da başka ROM olabilir). Yeni Android'in açılacağı bilinmiyor, bu yüzden duruldu. Hiçbir şey yazılmadı."; return 1; }
  if [ -z "$PIL" ]; then echo "UYARI: pil düzeyi okunamadı; en az %40 olduğundan emin ol."
  elif [ "$PIL" -lt 40 ]; then hata "pil %$PIL. En az %40 olsun: tableti kapatıp duvar şarjında doldur (USB, ekran açıkken pili beslemeye yetmiyor)."; return 1; fi
  echo "Tablet uygun: TWRP, bölüm düzeni ve önyükleyici doğru."
}

# ---------- tabletteki isler ----------
aktar() { # ETIKET TOPLAM BOYUT_KOMUTU KOMUT...: adb push/pull, canli yuzde
  local e=$1 top=$2 bk=$3 t0 c y n=0 s o rc; shift 3; t0=$(date +%s); o=$(mktemp)
  echo "$e ($(mb "$top") MB), kabloyu çekme"
  "$@" >"$o" 2>&1 </dev/null & local pid=$!
  while kill -0 $pid 2>/dev/null; do
    sleep 2; c=$(eval "$bk" 2>/dev/null | tr -dc 0-9); s=$(( $(date +%s) - t0 ))
    y=$(( ${c:-0} * 100 / top )); [ $y -le 100 ] || y=100
    canli "$e | $(mb "${c:-0}") / $(mb "$top") MB (%$y) | $(sure $s) | kabloyu çekme"
    [ $((y / 25)) -le $n ] || { n=$((y / 25)); canlisil; echo "$e: %$y ($(sure $s))"; }
  done
  wait $pid; rc=$?; canlisil
  [ $rc = 0 ] && echo "TAMAM $e ($(sure $(( $(date +%s) - t0 ))))" || { cat "$o"; echo "HATA: $e"; }
  rm -f "$o"; return $rc
}
gonder() { aktar "$1" "$(stat -c %s "$2")" "timeout 5 adb shell stat -c %s $3 </dev/null" adb push "$2" "$3"; }
is_yap() { # ETIKET KOMUT...: isi tablette arka planda baslatir, gunlugunu izler. Kablo oynasa da is surer.
  local e=$1 n=0 o l rc="" t0 son kop=0 dn=0 y uy=0; shift; t0=$(date +%s); son=$t0
  echo "$e, kabloyu çekme"
  o=$(ds basla "$*"); grep -q BASLADI <<< "$o" || { hata "$e başlatılamadı: $o"; return 1; }
  while [ -z "$rc" ]; do
    sleep 2; o=$(SN=20 ds oku $n)
    if ! grep -q '^SAY [0-9]' <<< "$o"; then
      if grep -q 'is gunlugu yok' <<< "$o"; then hata "$e: tablet iş bitmeden yeniden başlamış"; return 1; fi
      if [ "$(durum)" = device ]; then hata "$e: tablet iş bitmeden yeniden başlamış ve Android'e açılmış"; return 1; fi
      [ $kop != 0 ] || { kop=$(date +%s); canlisil; echo "Bağlantı koptu, iş tablette sürüyor. Kabloya dokunma, yeniden bağlanılıyor..."; }
      [ $(( $(date +%s) - kop )) -lt 300 ] || { hata "$e: 5 dakikadır bağlantı yok. Tableti KAPATMA; kabloyu çıkarıp tak ve yeniden dene."; return 1; }
      bekle_durum recovery 45 device; continue
    fi
    kop=0
    while IFS= read -r l; do
      case "$l" in
        "SAY "*) [ "${l#SAY }" = $n ] || { n=${l#SAY }; son=$(date +%s); uy=0; };;
        NVX_RC=*) rc=${l#NVX_RC=};;
        "PROGRESS "*) set -- $l; y=$(( $2 * 100 / $3 )); canli "$e | $(mb $2) / $(mb $3) MB (%$y) | $(sure $(( $(date +%s) - t0 ))) | kabloyu çekme"
          [ $((y / 10)) -le $dn ] || { dn=$((y / 10)); canlisil; echo "$e: %$y ($(sure $(( $(date +%s) - t0 ))))"; };;
        "SYNC "*) canlisil; echo "$e: diske işleniyor ve geri okunuyor...";;
        "") ;;
        *) canlisil; echo "  $l";;
      esac
    done <<< "$o"
    if [ $uy = 0 ] && [ $(( $(date +%s) - son )) -ge 900 ]; then uy=1; canlisil; echo "UYARI: 15 dakikadır ilerleme yok. Kabloyu ÇEKME, pencereyi KAPATMA. Tabletin ekranında soru varsa (Keep Read Only gibi) yanıtla. Günlük: $NVX_LOG"; fi
  done
  canlisil; [ "$rc" = 0 ] || { hata "$e (çıkış kodu $rc)"; return 1; }
  echo "TAMAM $e ($(sure $(( $(date +%s) - t0 ))))"
}
yedekle() { # KLASOR [TUR]: BOOT, RECOVERY, system, cache/vendor ve diskin ilk 80 MB'i
  local b=$1 p s i; mkdir -p "$b" && chmod 700 "$b" && yer_var "$b" 1800 || return 1
  s=$(SN=120 ds ilk80 | tail -n 1); aktar "Yedek: diskin başı" 83886080 "stat -c %s '$b/ilk80MB.bin'" adb pull /tmp/ilk80.img "$b/ilk80MB.bin" || return 1
  timeout 10 adb shell rm -f /tmp/ilk80.img </dev/null; [ "$(ozet "$b/ilk80MB.bin")" = "$s" ] || { hata "yedek tabletle aynı değil (ilk 80 MB)"; return 1; }
  for i in 8:10485760 9:10485760 5:1073741824 6:536870912; do
    p=${i%:*}; s=$(SN=300 ds ozet $p | tail -n 1)
    aktar "Yedek: p$p" "${i#*:}" "stat -c %s '$b/p$p.img'" adb pull /dev/block/mmcblk0p$p "$b/p$p.img" \
      || { echo "Yeniden deneniyor..."; bekle_durum recovery 60 && aktar "Yedek: p$p" "${i#*:}" "stat -c %s '$b/p$p.img'" adb pull /dev/block/mmcblk0p$p "$b/p$p.img"; } || return 1
    [ "$(ozet "$b/p$p.img")" = "$s" ] || { hata "yedek tabletle aynı değil (p$p)"; return 1; }
  done
  (cd "$b" && sha256sum ilk80MB.bin p5.img p6.img p8.img p9.img > SHA256SUMS && { [ -z "${2:-}" ] || { echo "$2" > tur.txt && sha256sum tur.txt >> SHA256SUMS; }; }) || return 1
  echo "Yedek tabletle birebir aynı: $b"
  echo "UYARI: ilk80MB.bin bu tabletin seri numarasını ve Wi-Fi ayarını içerir. Kimseyle paylaşma, başka tablete yazma."
}
ayikla() { # ortak secenekler
  APPLY=0; YES=0; YEDEK="$PKG/yedek-$(date +%Y%m%d-%H%M%S)"; KIP=""; KAYNAK=""; ROM=""; MAGISKSIZ=0
  while [ $# -gt 0 ]; do case "$1" in
    --apply) APPLY=1;; --yes) YES=1;; --no-backup) YEDEK="";; --no-magisk) MAGISKSIZ=1;;
    --backup) YEDEK=${2:?--backup klasör ister / needs a folder}; shift;;
    --rom) ROM=${2:?--rom dosya ister / needs a file}; shift;;
    --from-backup) KIP=yedek; KAYNAK=${2:?klasör gerekli / folder required}; shift;;
    --stock) KIP=stok; KAYNAK=${2:?klasör gerekli / folder required}; shift;;
    *) hata "bilinmeyen seçenek: $1"; return 1;; esac; shift; done
}
kuru() { echo "KURU ÇALIŞTIRMA: tablete dokunulmadı. Yapılacaklar:"; local x; for x in "$@"; do echo "  $x"; done; }
yeniden_baslat() { timeout 20 adb reboot || echo "Tablet yeniden başlatılamadı; TWRP'de Reboot > System'e dokun."; }

# ---------- kurulum ve guncelleme ----------
twrp_yaz() { gonder "TWRP kopyalanıyor" "$PKG/$TWRP_IMG" /tmp/twrp.img && is_yap "TWRP yazılıyor" yaz-twrp /tmp/twrp.img "$(paket_ozeti "$TWRP_IMG")" \
  || { hata "TWRP yazılamadı. Tableti KAPATMA; çalışan TWRP bellekte, yeniden dene."; return 1; }; }
twrp_yukselt() { # tabletteki TWRP eskiyse paketteki yazilir ve acilir (eski surum, Android kuruluyken /data'yi yanlis turde bicimliyordu)
  local v; v=$(prop ro.twrp.version); [ "$v" != "$TWRP_SURUM" ] || return 0
  [ "$(printf '%s\n%s\n' "$v" "$TWRP_SURUM" | sort -V | tail -n 1)" = "$TWRP_SURUM" ] || { echo "Tabletteki TWRP ($v) paketteki sürümden yeni, değiştirilmedi."; return 0; }
  echo "TWRP yükseltiliyor: $v yerine $TWRP_SURUM"; twrp_yaz || return 1
  twrp_ac || { hata "yeni TWRP açılmadı. Android'e ve verilere dokunulmadı. Tableti kapat, Ses Açma basılı + Güç ile TWRP'yi aç ve yeniden dene."; return 1; }
  twrp_al || return 1; v=$(prop ro.twrp.version); [ "$v" = "$TWRP_SURUM" ] || { hata "TWRP hâlâ eski sürüm ($v). Android'e ve verilere dokunulmadı."; return 1; }
}
# Wi-Fi/Bluetooth dosyalari kapali ve MediaTek'e ait: paylasilan pakette yoktur (firmware.txt yalniz ad, boy, ozet ve yer tutar)
fw_tam() { local a b h y e; while read -r a b h y e; do [ "$a" = vendor ] || { [ -f "$1/$a" ] && [ "$(ozet "$1/$a")" = "$h" ]; } || return 1; done < "$PKG/firmware.txt"; }
fw_ayikla() { # EBA_ZIP KLASOR: yalniz gereken baytlar cikarilir, paketin kalani acilmaz
  local a b h y e ilk son p="$2/parca"
  ilk=$(awk '$1!="vendor"{print $5}' "$PKG/firmware.txt" | sort -n | head -n 1); son=$(awk '$1!="vendor"{print $5+$2}' "$PKG/firmware.txt" | sort -n | tail -n 1)
  echo "Paket açılıyor (yalnız Wi-Fi/Bluetooth dosyaları alınır)"; unzip -p "$1" '*/ROM/system.img' 2>/dev/null | tail -c +$((ilk + 1)) | head -c $((son - ilk)) > "$p"
  while read -r a b h y e; do [ "$a" = vendor ] || tail -c +$((e - ilk + 1)) "$p" | head -c "$b" > "$2/$a"; done < "$PKG/firmware.txt"; rm -f "$p"
  fw_tam "$2" || { hata "paketten çıkan dosyaların SHA-256'sı tutmadı"; return 1; }
}
firmware_hazirla() { # sirayla: daha once alinmis, tabletin kendisi, resmi EBA paketi
  local d="$PKG/indirilen/firmware" a b r=""; [ -f "$PKG/firmware.txt" ] || return 0; mkdir -p "$d"
  if fw_tam "$d"; then echo "Wi-Fi/Bluetooth dosyaları hazır."; return 0; fi
  if [ -z "$ROM" ]; then
    timeout 60 adb push "$PKG/firmware.txt" /tmp/firmware.txt >/dev/null </dev/null || { hata "tablete dosya kopyalanamadı"; return 1; }
    r=$(ds firmware-al /tmp/firmware.txt); echo "  $r"
    if [[ "$r" == *DOGRU* ]]; then
      while read -r a b; do [ "$a" = vendor ] || timeout 60 adb pull /tmp/nvx-fw/$a "$d/$a" </dev/null >/dev/null || break; done < "$PKG/firmware.txt"
      fw_tam "$d" && { echo "Wi-Fi/Bluetooth dosyaları tabletin kendisinden alındı."; return 0; }; echo "Dosyalar tabletten alınamadı."
    fi
    echo "Wi-Fi ve Bluetooth için resmî EBA paketi (Android 4.4.2 öğretmen sürümü, 615 MB) gerekiyor: $EBA_URL"
    if [ "$YES" = 1 ]; then r=""; else read -r -p "$(T "İndirmek için Enter, indirdiysen dosyanın tam yolunu yaz, vazgeçmek için h"): " r || r=h; fi
    case "$r" in h|H) hata "Wi-Fi/Bluetooth dosyaları olmadan kurulum başlatılmadı"; return 1;; "") ;; *) ROM="${r/#\~/$HOME}";; esac
  fi
  gerek unzip || return 1
  if [ -n "$ROM" ]; then [ -f "$ROM" ] && [ "$(ozet "$ROM")" = "$EBA_SHA" ] || { hata "bu dosya beklenen EBA paketi değil ya da eksik inmiş: $ROM"; return 1; }
  else indir "$EBA_AD" "$EBA_URL" "$EBA_SHA" 700 || return 1; ROM="$PKG/indirilen/$EBA_AD"; fi
  fw_ayikla "$ROM" "$d" && echo "Wi-Fi/Bluetooth dosyaları EBA paketinden alındı."
}
firmware_koy() {
  local a b; [ -f "$PKG/firmware.txt" ] || return 0
  timeout 60 adb push "$PKG/firmware.txt" /tmp/firmware.txt </dev/null >/dev/null || return 1
  while read -r a b; do [ "$a" = vendor ] || timeout 60 adb push "$PKG/indirilen/firmware/$a" /tmp/nvx-fw/$a </dev/null >/dev/null || return 1; done < "$PKG/firmware.txt"
  is_yap "Wi-Fi/Bluetooth dosyaları yerine konuyor" firmware /tmp/firmware.txt
}
surum_eski() { # A B: A, B'den eskiyse 0 (nvx0.9 < nvx0.10 < nvx1.1-nvx1.7 (yayınlanmamış denemeler) < nvx1)
  local r='^nvx[0-9]+(\.[0-9]+)?$' a b; [[ "$1" =~ $r && "$2" =~ $r && "$1" != "$2" ]] || return 1
  a=$(sed -E 's/^nvx1\.([1-7])$/nvx0.9999\1/' <<< "$1"); b=$(sed -E 's/^nvx1\.([1-7])$/nvx0.9999\1/' <<< "$2")
  [ "$(printf '%s\n%s\n' "$a" "$b" | sort -V | head -n 1)" = "$a" ]; }
magisk_hazirla() { # yeni BOOT yazimdan once /tmp'de yamalanir; yama tutmazsa tablet degismemis olur
  local z=$1; [ "$MAGISK" != yok ] || return 0
  if [ "$MAGISK" = tam ]; then is_yap "Yeni BOOT'a Magisk işleniyor (henüz yazılmaz)" magisk-hazirla $YER/kur.zip "$z"
  else gonder "Magisk kopyalanıyor" "$PKG/indirilen/$MAGISK_AD" /tmp/magisk.apk && is_yap "Yeni BOOT'a Magisk işleniyor (henüz yazılmaz)" magisk-hazirla $YER/kur.zip "$z" /tmp/magisk.apk "$MAGISK_SHA"; fi
}
sistem_yaz() { # ZIP_SHA: yeniden baslatmadan once hepsi tamamlanir
  is_yap "Android kuruluyor" kur $YER/kur.zip "$1" && firmware_koy && { [ "$MAGISK" = yok ] || is_yap "Magisk'li BOOT yazılıyor" magisk-koy; }
}
eskiyi_yaz() { # YEDEK: system, vendor, BOOT; /data'ya dokunmaz
  local h; [ -n "$1" ] || { hata "yedek alınmamıştı (--no-backup)"; return 1; }
  { bekle_durum recovery 120 device || [ "$(durum)" = device ]; } && twrp_al && { ds topla | ceviri; } && h=$(ds hazirla 1100) && [[ "$h" == *DOGRU* ]] || { hata "eski sistem geri yazılamadı: ${h:-tablete ulaşılamadı}"; return 1; }
  yaz_tek "$1/p5.img" 5 && yaz_tek "$1/p6.img" 6 && yaz_tek "$1/p8.img" 8 && ds topla | ceviri
}
guncelle_dogrula() { # yeni sistem acildi mi; adb kapaliysa bilinemez
  local t0 v; echo "Android'in açılması bekleniyor (en çok 5 dakika). USB hata ayıklama kapalıysa bilgisayardan görülemez."
  if ! bekle_durum device "${NVX_ACILIS_SN:-300}"; then cerceve "GÜNCELLEME YAZILDI ($SURUM)" "Tablet bilgisayardan görülemedi; ekranda Android'in açıldığını denetle." "Açılmazsa verilerin silinmeden eski sisteme dön: menü 5 Geri dönüş > yedek: $1" "Günlük: $NVX_LOG"; return 0; fi
  t0=$(date +%s); while [ "$(prop sys.boot_completed)" != 1 ] && [ $(( $(date +%s) - t0 )) -lt "${NVX_ACILIS_SN:-300}" ]; do sleep 2; done; v=$(prop ro.build.display.id)
  if [ "$(prop sys.boot_completed)" = 1 ] && [[ "$v" == *-"$SURUM" ]]; then
    [ "$MAGISK" = yok ] || magisk_var || echo "UYARI: Android açıldı ama Magisk çalışmıyor. Menüden 2'yi (Magisk ekle) seç; tamamlanana kadar tableti yeniden başlatma."
    cerceve "GÜNCELLENDİ: $SURUM, KABLOYU ÇEKEBİLİRSİN" "Android açıldı; verilerin, hesapların ve uygulamaların yerinde." "Yedek: $1" "Günlük: $NVX_LOG"; return 0
  fi
  cerceve "ANDROID AÇILMADI" "Verilerin duruyor. Eski sisteme veriler silinmeden dönmek için: menü 5 Geri dönüş > yedek" "Yedek: $1" "Günlük: $NVX_LOG"; return 1
}
kurulum() { # kur | guncelle
  local kip=$1 zs yn hazir; shift; ayikla "$@" || return 1
  gerek adb && gerek sha256sum || return 1
  baslik "1/6 Paket denetimi"; paket_denetle || return 1
  [ "$DURUM" = kararli ] || echo "UYARI: bu paket DENEME sürümü ($SURUM)."
  zs=$(paket_ozeti "$KUR_ZIP"); yn=${YEDEK:-alınmayacak}
  if [ $APPLY = 0 ] && [ "$kip" = guncelle ]; then
    kuru "2/6 Onay" "3/6 TWRP'ye geçiş; cihaz, sürüm, önyükleyici ve pil denetimi" "4/6 Yedek (1,6 GB, geri dönüş için): $yn" "5/6 ZIP /data içine kopyalanır (1,1 GB boş yer gerekir); Magisk kuruluysa yeni BOOT'a önceden işlenir" \
      "6/6 system (p5), vendor (p6) ve BOOT (p8) yazılır, geri okunur; hata olursa eski sistem yedekten geri yazılır" "Dokunulmayanlar: uygulamalar, hesaplar, dosyalar, Google uygulamaları (Magisk modülü), TWRP, preloader, lk, NVRAM, PRO_INFO, PROTECT"
    return 0
  fi
  if [ $APPLY = 0 ]; then
    kuru "2/6 Onay" "3/6 TWRP'ye geçiş; cihaz, bölüm düzeni, önyükleyici ve pil denetimi" "4/6 Wi-Fi/Bluetooth dosyaları pakette yoksa tabletten, orada da yoksa resmî EBA paketinden alınır; yedek (1,6 GB): $yn" \
      "5/6 TWRP eskiyse RECOVERY'ye $TWRP_SURUM yazılır ve açılır; /data biçimlenir (TÜM veriler silinir), ZIP kopyalanır" \
      "6/6 system (p5), vendor (p6), en son BOOT (p8) yazılır ve geri okunur; tablet yeniden başlar" "Dokunulmayanlar: preloader, lk, NVRAM, PRO_INFO, PROTECT"
    return 0
  fi
  baslik "2/6 Onay"
  if [ "$kip" = kur ]; then echo "Tabletteki HER ŞEY silinir ve $SURUM kurulur. TWRP eskiyse o da yenilenir ($TWRP_SURUM). Kurulum yaklaşık 20 dakika sürer; bilgisayarı uyutma."
  else echo "Yalnız sistem yenilenir ($SURUM). Uygulamalar, hesaplar, dosyalar ve varsa Magisk ile Google uygulamaları kalır. Önemli dosyalarını yine de önce bilgisayara al."
    [ -n "$YEDEK" ] || echo "UYARI: yedek olmadan hata olursa eski sisteme dönülemez."; [ $MAGISKSIZ = 0 ] || echo "UYARI: Magisk kaldırılacak; Google uygulamaları da çalışmaz, Google hesabı tabletten düşebilir."; fi
  echo "Yedek: $yn"; onay || return 1
  baslik "3/6 TWRP"; twrp_al || return 1
  if [ "$kip" = guncelle ] && [ "$SISTEM" != erofs ]; then hata "tablette bu projenin Android'i kurulu değil; güncelleme değil Kur seçilmeli. Hiçbir şey yazılmadı."; return 1; fi
  if [ "$kip" = guncelle ] && [ "$KURULU" != nvx ]; then hata "tabletteki sürüm (kur0.1) başka bir sertifikayla imzalı; veriler korunarak geçilemez. Dosyalarını bilgisayara al ve Kur'u seç. Hiçbir şey yazılmadı."; return 1; fi
  if [ "$kip" = guncelle ]; then
    ! surum_eski "$SURUM" "$SURUMU" || { hata "tabletteki sürüm ($SURUMU) bu paketten ($SURUM) yeni; veriler korunarak eskiye dönülmez. Hiçbir şey yazılmadı."; return 1; }
    echo "Sürüm: ${SURUMU:-?} yerine $SURUM. Magisk: ${MAGISK:=yok}"; [ $MAGISKSIZ = 0 ] || MAGISK=yok
    [ "$MAGISK" != eksik ] || indir "$MAGISK_AD" "$MAGISK_URL" "$MAGISK_SHA" || { hata "Magisk dosyası olmadan güncellenmez (Google uygulamaları çalışmaz). Hiçbir şey yazılmadı."; return 1; }
  else MAGISK=yok; fi
  firmware_hazirla || { hata "tablete hiçbir şey yazılmadı"; return 1; }
  baslik "4/6 Yedek"; if [ -n "$YEDEK" ]; then yedekle "$YEDEK" "$([ "$kip" = kur ] || echo "guncelle ${SURUMU:-?}")" || { hata "yedek alınamadı, tablete hiçbir şey yazılmadı"; return 1; }; else echo "Atlandı (--no-backup)."; fi
  baslik "5/6 Hazırlık"
  [ "$kip" != kur ] || twrp_yukselt || return 1
  [ "$kip" != kur ] || is_yap "/data biçimleniyor (7-12 dakika ilerleme görünmez)" format-data || return 1
  hazir=$(ds hazirla $([ "$kip" = kur ] && echo 900 || echo 1100)); echo "  $hazir"; [[ "$hazir" == *DOGRU* ]] || { hata "tablette yer hazırlanamadı"; return 1; }
  gonder "ZIP kopyalanıyor" "$PKG/$KUR_ZIP" $YER/kur.zip || { ds topla | ceviri; return 1; }
  [ "$kip" = guncelle ] || MAGISK=yok # TWRP yukseltmesinden sonraki denetim yeniden okur
  magisk_hazirla "$zs" || { ds topla | ceviri; hata "Magisk yeni BOOT'a işlenemedi. Sistem değişmedi; tablet eski haliyle açılıyor."; yeniden_baslat; return 1; }
  baslik "6/6 Kurulum"
  if ! sistem_yaz "$zs"; then
    if [ "$kip" = guncelle ]; then
      echo "Güncelleme tamamlanamadı; eski sistem yedekten geri yazılıyor, veriler korunur. Kabloyu çekme."
      if eskiyi_yaz "$YEDEK"; then yeniden_baslat; cerceve "GÜNCELLENEMEDİ, ESKİ SİSTEM GERİ YAZILDI" "Tablet eski sürümüyle açılıyor; veriler yerinde." "Günlük: $NVX_LOG"
      else cerceve "GÜNCELLEME BİTMEDİ" "Tableti KAPATMA ve yeniden başlatma: TWRP açık ve çalışıyor. Veriler duruyor." "Menüden 4'ü (Sistemi güncelle) yeniden dene ya da 5 Geri dönüş > yedek: $yn" "Günlük: $NVX_LOG"; fi
      return 1
    fi
    cerceve "KURULUM BİTMEDİ" "Tableti KAPATMA ve yeniden başlatma: TWRP açık ve çalışıyor." "Önce menüden yeniden Kur'u dene. Olmazsa Geri dönüş > yedeğe dön." "Eski sistemin yedeği İLK denemenin klasöründe, sakla: $yn" "Tablet kapanırsa: kapalıyken Ses Açma basılı + Güç yine TWRP'yi açar." "Günlük: $NVX_LOG"; return 1
  fi
  ds topla | ceviri; yeniden_baslat
  if [ "$kip" = guncelle ]; then sleep 6; guncelle_dogrula "$yn"; return; fi
  cerceve "KURULUM TAMAMLANDI, KABLOYU ÇEKEBİLİRSİN" "Tablet yeniden başlıyor. İlk açılış birkaç dakika sürebilir." "Magisk ya da Google uygulamaları istersen: ilk kurulum ekranlarını bitir, USB hata ayıklamayı aç, menüden seç." "Açılmazsa: tableti kapat, Ses Açma basılı + Güç ile TWRP'yi aç, menüden Geri dönüş'ü seç." "Yedek: $yn" "Günlük: $NVX_LOG"
}
twrp_guncelle() {
  ayikla "$@" || return 1; gerek adb || return 1; paket_denetle || return 1
  if [ $APPLY = 0 ]; then kuru "TWRP'ye geçiş ve denetim" "RECOVERY (p9) $TWRP_SURUM ile yazılır ve geri okunur; başka bölüme dokunulmaz"; return 0; fi
  echo "Yalnız RECOVERY bölümü yazılır ($TWRP_SURUM). Android'e ve verilere dokunulmaz."; onay || return 1
  twrp_al || return 1
  if [ "$(prop ro.twrp.version)" = "$TWRP_SURUM" ]; then echo "Tabletteki TWRP zaten $TWRP_SURUM; yazmaya gerek yok."; return 0; fi
  twrp_yaz || return 1
  echo "Yeni TWRP bir sonraki açılışta gelir (TWRP'de Reboot > Recovery)."
}

android_otursun() { # yeniden baslamadan sonra: baglanti gelir, bir kez dusup geri gelebilir; acilis bitip 5 sn kararli kalana kadar bekler
  local t0; t0=$(date +%s)
  while [ $(( $(date +%s) - t0 )) -lt "${1:-240}" ]; do
    bekle_durum device 60 || continue
    [ "$(prop sys.boot_completed)" = 1 ] || { sleep 2; continue; }
    sleep 5; [ "$(durum)" = device ] && [ "$(prop sys.boot_completed)" = 1 ] && return 0
  done; return 1
}
ilk_twrp() { # TWRP'yi ilk kez USB'den yazar (ilk-twrp.py). Android'de USB hata ayiklama aciksa tableti betik kapatip acar, degilse elle
  local yn a d m oto=0 r; ayikla "$@" || return 1; gerek python3 || return 1; paket_denetle || return 1
  echo "TWRP'nin ilk yazılışı: yalnız stok Android 4.4.2 yazılımlı E-Tab 5 içindir. Android'e ve verilere dokunulmaz."
  indir "$DA_AD" "$DA_URL" "$DA_SHA" || return 1; yn="$PKG/yedek-ilk-$(date +%Y%m%d-%H%M%S)"
  a=(--da "$PKG/indirilen/$DA_AD" --imaj "$PKG/$TWRP_IMG" --sha "$(paket_ozeti "$TWRP_IMG")")
  if command -v adb >/dev/null; then
    d=$(durum); [ "$d" != cok ] || { ipucu cok; return 1; }
    if [ "$d" = unauthorized ] || [ "$d" = offline ]; then ipucu "$d"; bekle_durum device 90; d=$(durum); fi
    if [ "$d" = device ] || [ "$d" = recovery ]; then
      m=$(prop ro.product.device); [ "${m,,}" = etab5 ] || { hata "bağlı cihaz E-Tab 5 değil ($m)"; return 1; }
      oto=1; a+=(--adb "$(command -v adb)"); echo "Tablet bağlı: betik onu kendisi yeniden başlatacak, tuşa basman gerekmiyor."
    fi
  fi
  [ $oto = 1 ] || echo "Tablette USB hata ayıklama kapalı görünüyor. Sorun değil, bu adım onsuz da yapılır: tableti birazdan sen yeniden başlatacaksın. Kablo takılı kalsın."
  if [ $APPLY = 0 ]; then echo "DENETİM: tabletten yalnız okunur, hiçbir şey yazılmaz. Sonunda tablet yeniden başlar."; python3 -I "$PKG/ilk-twrp.py" "${a[@]}" | ceviri || return 1
    if [ $oto = 1 ]; then echo "Tabletin açılması bekleniyor..."; android_otursun 240 && echo "Tablet açıldı. TWRP henüz yoksa menüden 9'u seç."; else echo "Android açılınca, TWRP henüz yoksa menüden 9'u seç."; fi; return 0
  fi
  echo "Tablet, önyükleyici ve bölüm düzeni denetlenir; eski RECOVERY yedeklenir ($yn); $TWRP_SURUM yazılıp geri okunur."; onay || return 1
  python3 -I "$PKG/ilk-twrp.py" "${a[@]}" --yedek "$yn" --yaz | ceviri || return 1
  if [ $oto = 1 ]; then
    echo "TWRP adımı tamam. Android'in açılması bekleniyor (en çok 4 dakika), sonra TWRP'ye geçilecek. Bağlantının bu sırada kopup gelmesi normaldir."
    if android_otursun 240 && twrp_al; then
      if [ "${TAM:-0}" = 1 ]; then echo "TWRP hazır ve açık. Kurulum kendiliğinden sürüyor."; return 0; fi
      cerceve "TWRP HAZIR VE AÇIK" "Kabloyu çıkarma. Kurulum için menüden 1'i (Tam kurulum) seç." "Günlük: $NVX_LOG"; return 0; fi
    echo "TWRP kendiliğinden açılamadı; elle aç."
  fi
  if [ "${TAM:-0}" = 1 ]; then
    cerceve "TWRP TAMAM, ŞİMDİ ELLE AÇ" " 1. Android açılınca tableti kendi menüsünden kapat, kabloyu çek." " 2. Ses Açma basılı + Güç ile TWRP'yi aç." " 3. Kabloyu tak ve bekle: betik TWRP'yi görünce kuruluma kendisi devam eder."
    bekle_durum recovery "${NVX_ELLE_SN:-900}" device || [ "$(durum)" = device ] || { hata "TWRP 15 dakika içinde görünmedi. Android'e ve verilere dokunulmadı. TWRP'yi açınca menüden yeniden 1'i seç."; return 1; }
    return 0
  fi
  cerceve "TWRP YAZILDI" "Şimdi TWRP'yi elle aç:" " 1. Android açılınca tableti kendi menüsünden kapat, kabloyu çek." " 2. Ses Açma basılı + Güç ile TWRP'yi aç." " 3. Kabloyu tak, menüden 1'i (Tam kurulum) seç." "Günlük: $NVX_LOG"
}

# ---------- istege bagli: Magisk ve Google uygulamalari (pakette yok, resmi adresten iner) ----------
indir() { # AD URL SHA: indirilen/AD; SHA-256 tutmazsa dosya kullanilmaz
  local d="$PKG/indirilen" f; f="$d/$1"; mkdir -p "$d"
  [ -n "$1" ] && [ "${#3}" = 64 ] || { hata "pakette bu dosyanın bilgisi yok"; return 1; }
  if [ -f "$f" ] && [ "$(ozet "$f")" = "$3" ]; then echo "Hazır: $1 (SHA-256 doğru)"; return 0; fi
  gerek curl || return 1; yer_var "$d" "${4:-300}" || return 1
  echo "İndiriliyor: $2 (bitene kadar ilerleme görünmez, pencereyi kapatma)"; curl -fL --retry 3 --connect-timeout 20 -sS -o "$f.yarim" "$2" || { rm -f "$f.yarim"; hata "indirilemedi. İnternet bağlantısını denetle ya da dosyayı bu adresten kendin indirip indirilen/ klasörüne koy."; return 1; }
  [ "$(ozet "$f.yarim")" = "$3" ] || { rm -f "$f.yarim"; hata "indirilen dosyanın SHA-256'sı tutmadı, kullanılmadı"; return 1; }
  mv "$f.yarim" "$f"; echo "İndirildi: $1 (SHA-256 doğru)"
}
android_bekle() { # yeni Android'in acilmasini ve adb'yi bekler
  local i; for i in $(seq 20); do [ "$(durum)" = recovery ] || break; sleep 1; done
  echo "Android bekleniyor (en çok 10 dakika). Gelmezse tablette USB hata ayıklama kapalıdır:"
  echo "  Ayarlar > Tablet hakkında > Derleme numarasına 7 kez dokun; Sistem > Geliştirici seçenekleri > USB hata ayıklama; çıkan soruyu onayla."
  bekle_durum device "${NVX_ACILIS_SN:-600}" || { hata "Android'e bağlanılamadı"; return 1; }
  i=$(date +%s); while [ "$(prop sys.boot_completed)" != 1 ] && [ $(( $(date +%s) - i )) -lt "${NVX_ACILIS_SN:-300}" ]; do sleep 2; done; [ "$(prop sys.boot_completed)" = 1 ] || { hata "Android açılışı bitmedi"; return 1; }
  [[ "$(prop ro.build.display.id)" == *-nvx* ]] || { hata "tablette bu projenin Android'i (nvx) çalışmıyor"; return 1; }
}
magisk_var() { [[ "$(timeout 10 adb shell magisk -v </dev/null 2>/dev/null)" == *MAGISK* ]]; }
magisk_kur() {
  ayikla "$@" || return 1; gerek adb && gerek sha256sum || return 1; baslik "Magisk 1/4 Paket ve dosya"; paket_denetle || return 1
  if [ $APPLY = 0 ]; then kuru "$MAGISK_AD resmî adresten indirilir, SHA-256 denetlenir: $MAGISK_URL" "TWRP'de yalnız BOOT (p8) Magisk'in kendi betiğiyle yamalanır, yazılır, geri okunur" "Android açılınca Magisk uygulaması kurulur; veriler korunur"; return 0; fi
  indir "$MAGISK_AD" "$MAGISK_URL" "$MAGISK_SHA" || return 1
  baslik "Magisk 2/4 Onay"; echo "Tablete root (Magisk) eklenir. Veriler korunur, yalnız BOOT yazılır. Root, bankacılık gibi bazı uygulamaları çalıştırmayabilir."; onay || return 1
  baslik "Magisk 3/4 BOOT"; twrp_al || return 1; [ "$KURULU" = nvx ] || { hata "önce menüden Android 15'i kur"; return 1; }
  gonder "Magisk kopyalanıyor" "$PKG/indirilen/$MAGISK_AD" /tmp/magisk.apk && is_yap "BOOT yamalanıyor" magisk /tmp/magisk.apk "$MAGISK_SHA" "$BOOT_BOY" "$BOOT_SHA" \
    || { hata "Magisk eklenemedi. Tableti KAPATMA; yeniden dene ya da menüden 4'ü (Yalnız sistemi güncelle) seçip BOOT'u yeniden yaz."; return 1; }
  baslik "Magisk 4/4 Uygulama"; yeniden_baslat; android_bekle || return 1
  timeout 180 adb install -r "$PKG/indirilen/$MAGISK_AD" </dev/null || { hata "Magisk uygulaması kurulamadı"; return 1; }
  magisk_var || { hata "Android açıldı ama Magisk çalışmıyor"; return 1; }
  cerceve "MAGISK KURULDU" "Tablette Magisk uygulamasını bir kez aç: bildirim sorusuna izin ver, 'Ek kurulum gerekli' çıkarsa iptal et." "Google uygulamalarını kurmayacaksan ya da kurulumu bittiyse Kabuk iznini kapatman önerilir: Magisk > solda Süper kullanıcı > Kabuk (Shell) anahtarı." "Magisk'i kaldırmak için README'deki 'Kaldırma' satırına bak."
}
root_bekle() { # Magisk 31 adb'nin root istegini sormadan reddeder; izin uygulamadan verilir
  local t0 a; t0=$(date +%s)
  while [ "$(timeout 15 adb shell "su -c 'id -u'" </dev/null 2>/dev/null | tr -d '\r')" != 0 ]; do
    [ "${1:-}" ] && { printf '%s\n' "Tablette Magisk uygulamasını aç: 1) Bildirim sorusuna izin ver. 2) 'Ek kurulum gerekli' çıkarsa iptal et. 3) Solda 'Süper kullanıcı'ya, sonra sol üstteki + işaretine dokun, 'Kabuk' (Shell) satırını seçip izin ver. Listede kapalı duruyorsa ve açınca algılanmazsa kaydı silip + ile yeniden ekle." "Ekran 1 dakikada kapanır; kapanırsa Güç'e basıp devam et." "Betik izni görünce kendiliğinden sürer; iş bitince izni kapatman hatırlatılır." | ceviri; set --; }
    [ $(( $(date +%s) - t0 )) -lt "${NVX_ROOT_SN:-300}" ] || { # sure dolunca bastan baslatmak yerine yeniden sorar
      read -r -p "$(T "Kabuk (Shell) izni henüz görünmüyor. Yeniden beklemek için Enter, çıkmak için h"): " a || a=h; case "$a" in [hH]*) hata "Kabuk (Shell) izni verilmedi. Sonra yeniden seçersen Magisk ve inen dosyalar hazır, kaldığı yerden sürer."; return 1;; esac; t0=$(date +%s); }; sleep 3
  done
}
gs() { timeout 60 adb shell "su -c 'sh /data/local/tmp/etab5-gapps.sh $*'" </dev/null 2>&1 | tr -d '\r'; }
gs_koy() { timeout 60 adb push "$PKG/device/etab5-gapps.sh" /data/local/tmp/etab5-gapps.sh </dev/null >/dev/null && timeout 60 adb push "$PKG/device/etab5-gms-ek.xml" /data/local/tmp/etab5-gms-ek.xml </dev/null >/dev/null || hata "tablete dosya kopyalanamadı"; }
gapps_geri() { # Android acilmadi: modul kapatilir, tablet eski haliyle acilir
  local r=""; echo "Android, Google uygulamalarıyla açılmadı. Modül kapatılıp tablet önceki haline döndürülüyor; veriler korunur."
  [ "$(durum)" != device ] || r=$(gs kapat)
  if [[ "$r" != *DOGRU* ]]; then
    echo "Tablete Android'den ulaşılamadı. Tableti kapat (Güç tuşuna 15 sn bas), Ses Açma basılı + Güç ile TWRP'yi aç; betik bekliyor."
    bekle_durum recovery 900 && timeout 60 adb push "$PKG/device/etab5-gapps.sh" /tmp/etab5-gapps.sh </dev/null >/dev/null && r=$(timeout 60 adb shell "sh /tmp/etab5-gapps.sh kapat" </dev/null 2>&1)
  fi
  echo "  $r"; [[ "$r" == *DOGRU* ]] || { hata "modül kapatılamadı. TWRP'yi açıp yeniden dene ya da Magisk'i kaldır: README, 'Kaldırma'."; return 1; }
  yeniden_baslat; sleep 6; android_bekle || return 1
  cerceve "GOOGLE UYGULAMALARI KAPATILDI, TABLET ÇALIŞIYOR" "LiteGapps açılışı engellediği için modülü kapattık; Android, Magisk ve veriler yerinde." "Modülü Magisk > Modüller'den yeniden açma, tablet yine açılmaz." "Magisk > solda Süper kullanıcı > Kabuk (Shell) iznini kapat." "Günlük: $NVX_LOG"; return 1
}
gsf_goster() { # kimlik yalniz ekranda gosterilir; gunluge ve dosyaya yazilmaz
  local r; gerek adb && android_bekle || return 1; magisk_var || { hata "bunun için Magisk ve Google uygulamaları kurulu olmalı"; return 1; }
  root_bekle ilk && gs_koy || return 1; r=$(gs kimlik)
  [[ "$r" == KIMLIK\ * ]] || { hata "kimlik henüz oluşmamış. Tableti internete bağla, birkaç dakika bekle ve yeniden dene."; return 1; }
  echo "GSF kimliğin (yalnız ekranda gösterilir, kimseyle paylaşma):"; sleep 0.3; echo "  ${r#KIMLIK }" >&3
  echo "1) https://www.google.com/android/uncertified adresine tablette kullanacağın Google hesabıyla gir."; echo "2) Numarayı yazıp Kayıt'a tıkla. 3) 10-30 dakika bekle, tableti yeniden başlat."; echo "4) Magisk > solda Süper kullanıcı > Kabuk (Shell) iznini kapat."
}
paketler() { timeout 20 adb shell pm list packages </dev/null 2>/dev/null; }
gapps_kur() {
  local g=/sdcard/Download/litegapps.zip d eski=0; ayikla "$@" || return 1; gerek adb && gerek sha256sum || return 1; baslik "Google 1/3 Paket ve dosya"; paket_denetle || return 1
  if [ $APPLY = 0 ]; then kuru "Magisk kurulu değilse önce o eklenir (BOOT yazılır)" "$GAPPS_AD resmî adresten indirilir, SHA-256 denetlenir: $GAPPS_URL" "Magisk modülü olarak kurulur (system bölümü değişmez, veriler korunur), tablet yeniden başlar"; return 0; fi
  indir "$GAPPS_AD" "$GAPPS_URL" "$GAPPS_SHA" || return 1
  echo "Google uygulamaları eklenir; Magisk yoksa önce o kurulur. Veriler korunur."; onay || return 1; YES=1
  d=$(durum); if [ "$d" != device ] || ! magisk_var; then magisk_kur --apply --yes || return 1; fi
  baslik "Google 2/3 Kurulum"; android_bekle && gonder "LiteGapps kopyalanıyor" "$PKG/indirilen/$GAPPS_AD" $g || return 1
  root_bekle ilk || { echo "Elle kurmak için tablette Magisk'i aç: solda Modüller > + (ya da 'Depolamadan yükle') > İndirilenler > litegapps.zip, bitince 'Yeniden başlat'."; return 1; }; echo "Modül kuruluyor (birkaç dakika sürebilir), kabloyu çekme"
  # Play'e OpenGL surumu bosken girildiyse eski uyumluluk bilgisi Play verisinde kalir
  [ -z "$(prop ro.opengles.version)" ] && [[ "$(paketler)" == *com.android.vending* ]] && eski=1
  timeout 900 adb shell "su -c 'magisk --install-module $g'" </dev/null; d=$?; [ $d = 0 ] || { echo "Elle kurmak için tablette Magisk'i aç: solda Modüller > + (ya da 'Depolamadan yükle') > İndirilenler > litegapps.zip, bitince 'Yeniden başlat'."; echo "Magisk > Süper kullanıcı > Kabuk (Shell) iznini kapatmayı unutma; açık kalırsa USB'den bağlanan herkes root olur."; hata "LiteGapps modülü kurulamadı (kod $d)"; return 1; }
  d=""; gs_koy && d=$(gs ek /data/local/tmp/etab5-gms-ek.xml); echo "  $d"
  [[ "$d" == *DOGRU* ]] || { gs kapat | ceviri; hata "LiteGapps'in eksik izin satırı eklenemedi. Android açılmayabileceği için modül kapatıldı, tablet yeniden başlatılmadı."; return 1; }
  timeout 20 adb shell rm -f $g </dev/null; baslik "Google 3/3 Yeniden başlatma"; yeniden_baslat; sleep 6; android_bekle || { gapps_geri; return 1; }
  if [ $eski = 1 ]; then timeout 30 adb shell pm clear com.android.vending </dev/null >/dev/null && echo "Play Store'un verisi temizlendi (YouTube, Chrome ve Haritalar görünsün diye); Google hesabın duruyor." || echo "UYARI: Play Store'un verisi temizlenemedi. Ayarlar > Uygulamalar > Google Play Store > Depolama > Verileri temizle."; fi
  [ -n "$(prop ro.opengles.version)" ] || echo "UYARI: ro.opengles.version boş kaldı; Play'de YouTube, Chrome ve Haritalar görünmeyebilir."
  paketler | grep -c 'com.google.android.gms\|com.android.vending' | grep -qv '^0' || { hata "Android açıldı ama Google uygulamaları görünmüyor"; return 1; }
  cerceve "GOOGLE UYGULAMALARI KURULDU" "Magisk > solda Süper kullanıcı > Kabuk (Shell) iznini şimdi geri al (Google Play kaydı yapacaksan hemen ardından); açık kalırsa USB'den bağlanan herkes root olur." "Google girişi 'sertifikalı değil' diye engellenirse (yoksa gerekmez): tableti internete bağla, birkaç dakika bekle, menüden 7'yi (Google Play kaydı) seç." "Play Store'a ilk girişten sonra ekran siyah kalırsa tableti yeniden başlat."
}

# ---------- geri donus ----------
# yalniz bu imajlar kabul edilir: SHA-256 | tur | surum
STOKLAR='561a1e6fb4f3d9558777960311d1031c56bee8280c8d3cac3606637e7f0455b1 system 4.4.2
c37fb4ab1598affb50345e6c186c8a7d9eb23e857bb7564de39f18230b01ab25 system 4.4.2
76a88ef27e52f7ff36c40f311df2dc384e659a2d667614f5102cbe60464157ea boot 4.4.2
71c2e487df43eac434bee27d9e5c41ada6e088791c0134d77d84d10e99f31554 system 5.1
c22914b48d6b7721c121054be7c554de779b49a490fef52bdbb350ba5958036f boot 5.1'
yaz_tek() { # DOSYA BOLUM
  gonder "p$2 kopyalanıyor" "$1" $YER/i.img && is_yap "p$2 yazılıyor" yaz $YER/i.img "$2" "$(ozet "$1")" && timeout 20 adb shell rm -f $YER/i.img </dev/null
}
geri_don() {
  local p s b vs vb koru=0; ayikla "$@" || return 1; gerek adb && gerek sha256sum || return 1
  [ -n "$KIP" ] || { echo "kullanım: ./nvx.sh restore (--from-backup KLASÖR | --stock KLASÖR) [--apply]"; return 2; }
  baslik "1/4 Dosya denetimi"
  if [ "$KIP" = yedek ]; then
    for p in 5 6 8; do [ -f "$KAYNAK/p$p.img" ] || { hata "$KAYNAK/p$p.img yok"; return 1; }; done
    (cd "$KAYNAK" && sha256sum -c --quiet SHA256SUMS) || { hata "yedek bozuk"; return 1; }; echo "Yedek sağlam: $KAYNAK"
    ! grep -qs "^guncelle" "$KAYNAK/tur.txt" || { koru=1; echo "Bu, güncelleme yedeği ($(cut -d" " -f2 "$KAYNAK/tur.txt")): sistem geri yazılır, veriler korunur."; }
  else
    s=$KAYNAK/system.img b=$KAYNAK/boot.img; [ -f "$s" ] && [ -f "$b" ] || { hata "klasörde system.img ve boot.img olmalı"; return 1; }
    vs=$(awk -v h="$(ozet "$s")" '$1==h && $2=="system"{print $3}' <<< "$STOKLAR"); vb=$(awk -v h="$(ozet "$b")" '$1==h && $2=="boot"{print $3}' <<< "$STOKLAR")
    [ -n "$vs" ] && [ "$vs" = "$vb" ] || { hata "bunlar tanınan E-Tab 5 öğrenci stok imajları değil ya da sürümleri farklı (system: ${vs:-bilinmiyor}, boot: ${vb:-bilinmiyor})"; return 1; }
    echo "Stok Android $vs tanındı."; [ "$vs" != 5.1 ] || echo "UYARI: 5.1 paketi hiçbir tablette denenmedi."
  fi
  if [ $koru = 1 ]; then
    if [ $APPLY = 0 ]; then kuru "2/4 Onay ve TWRP" "3/4 system (p5), vendor (p6), en son BOOT (p8) yazılır, geri okunur" "4/4 Tablet yeniden başlar; /data'ya (uygulamalar, hesaplar, dosyalar) dokunulmaz"; return 0; fi
    baslik "2/4 Onay ve TWRP"; echo "Güncellemeden önceki sistem geri yazılır; veriler korunur."; onay || return 1; twrp_al || return 1
    baslik "3/4 Yazma"; eskiyi_yaz "$KAYNAK" || { cerceve "GERİ DÖNÜŞ BİTMEDİ" "Tableti KAPATMA; TWRP açık. Aynı adımı yeniden dene. Veriler duruyor." "Günlük: $NVX_LOG"; return 1; }
    baslik "4/4 Yeniden başlatma"; yeniden_baslat; cerceve "GERİ DÖNÜŞ TAMAMLANDI, VERİLER KORUNDU" "Tablet güncellemeden önceki sürümle açılıyor."; return 0
  fi
  if [ $APPLY = 0 ]; then kuru "2/4 Onay ve TWRP" "3/4 system (p5) ve cache/vendor (p6), en son BOOT (p8) yazılır, geri okunur" "4/4 /data biçimlenir (TÜM veriler silinir), tablet yeniden başlar" "RECOVERY'deki TWRP, NVRAM, PRO_INFO ve PROTECT'e dokunulmaz"; return 0; fi
  baslik "2/4 Onay ve TWRP"; echo "Tabletteki HER ŞEY silinir ve eski sistem geri yazılır."; onay || return 1; twrp_al || return 1
  baslik "3/4 Yazma"
  b=$(ds hazirla 1100)
  if [[ "$b" != *DOGRU* ]]; then is_yap "/data biçimleniyor (7-12 dakika ilerleme görünmez)" format-data || return 1; b=$(ds hazirla 1100); [[ "$b" == *DOGRU* ]] || { hata "tablette yer hazırlanamadı: $b"; return 1; }; fi
  if [ "$KIP" = yedek ]; then s=$KAYNAK/p5.img b=$KAYNAK/p8.img; else s=$KAYNAK/system.img b=$KAYNAK/boot.img; fi
  yaz_tek "$s" 5 && if [ "$KIP" = yedek ]; then yaz_tek "$KAYNAK/p6.img" 6; else is_yap "cache hazırlanıyor" stok-cache; fi && yaz_tek "$b" 8 \
    || { cerceve "GERİ DÖNÜŞ BİTMEDİ" "Tableti KAPATMA; TWRP açık. Aynı adımı yeniden dene." "Günlük: $NVX_LOG"; return 1; }
  baslik "4/4 Veri bölümü"; is_yap "/data biçimleniyor (10 dakika ilerleme görünmeyebilir)" data-otomatik || return 1
  yeniden_baslat; cerceve "GERİ DÖNÜŞ TAMAMLANDI" "Tablet eski sistemiyle açılıyor; ilk açılış birkaç dakika sürebilir." "Stok Android'de dokunmatik yanıt vermezse: kapat, kabloyu çek, 30 sn bekle, kablosuz aç."
}

# ---------- dogrulama ve test ----------
arsiv_test() { python3 -I -c 'import sys,zipfile; sys.exit(zipfile.ZipFile(sys.argv[1]).testzip() is not None)' "$1" 2>/dev/null && echo "SAĞLAM ${1##*/}" || { echo "BOZUK ${1##*/}"; return 1; }; }
baglanti() { gerek adb || return 1; adb version | head -n 1; local d; d=$(durum); echo "Durum: $d"; ipucu "$d"; case "$d" in device|recovery) echo "Cihaz: $(prop ro.product.device), Android $(prop ro.build.version.release) $(prop ro.build.display.id) $(prop ro.twrp.version)";; esac; }
sec() { # BASLIK [dir]
  local p=""
  if [ -n "${DISPLAY:-}${WAYLAND_DISPLAY:-}" ] && command -v zenity >/dev/null; then p=$(zenity --file-selection ${2:+--directory} --title="$(T "$1")" --filename="$PKG/" 2>/dev/null)
  else read -r -e -p "$(T "$1 (tam yol)"): " p || return 1; p="${p/#\~/$HOME}"; fi
  [ -n "$p" ] && [ -e "$p" ] || { echo "Seçilmedi." >&2; return 1; }; echo "$p"
}
brom_bilgi() { ceviri <<'T'
SON ÇARE: tablet açılmıyor ve TWRP'ye de girmiyor
 1. Tableti kapat (Güç tuşuna 15 sn bas), kabloyu çek, 30 sn bekle. Kapalıyken Ses Açma basılı + Güç ile TWRP'yi bir kez daha dene.
 2. Olmazsa: preloader ve lk hiç yazılmadığı için tablet USB'den mtkclient ile kurtarılabilir. Bu yol yanlış
    kullanılırsa tableti bozar; bu menü onu kendisi çalıştırmaz. Adımlar README'de, 'Son çare' bölümünde.
 Başka bir tabletin NVRAM, PRO_INFO ya da PROTECT dosyasını ASLA yazma: seri no ve Wi-Fi ayarı kalıcı bozulur.
T
}

tam_kurulum() { # tek adim: TWRP yoksa once onu yazar, ardindan temiz kurulum; onay bir kez, basta
  local d m ilk=0 TAM=1; ayikla "$@" || return 1; gerek adb && gerek sha256sum && paket_denetle || return 1
  if [ $APPLY = 0 ]; then
    kuru "1/3 Onay (bir kez)" "2/3 TWRP yoksa USB'den yazılır ($TWRP_SURUM, yalnız RECOVERY) ve açılır" "3/3 Temiz kurulum: yedek alınır, /data biçimlenir (TÜM veriler silinir), system, vendor ve BOOT yazılır" "Dokunulmayanlar: preloader, lk, NVRAM, PRO_INFO, PROTECT"; return 0
  fi
  d=$(durum)
  if [ "$d" = yok ]; then echo "Tablet görünmüyor. Kablo takılı değilse şimdi tak (20 saniye bekleniyor)."; bekle_durum device 20 recovery; d=$(durum); fi
  if [ "$d" = offline ] || [ "$d" = unauthorized ]; then ipucu "$d"; bekle_durum device 90; d=$(durum); fi
  case "$d" in
    cok|izin) ipucu "$d"; return 1;;
    recovery|sideload) ;;
    device) m=$(prop ro.product.device); [ "${m,,}" = etab5 ] || { hata "bağlı cihaz E-Tab 5 değil ($m)"; return 1; }
      case "$(prop ro.build.version.release)" in 4.*|"") ilk=1;; esac;;
    *) ilk=1;;
  esac
  echo "TAM KURULUM: tabletteki HER ŞEY silinir ve $SURUM (Android 15) kurulur. Bir kez onaylarsın, gerisini betik yapar."
  [ $ilk = 0 ] || echo "Önce TWRP denetlenir, yoksa yazılır. Sonra Android kurulur."
  echo "Yaklaşık 25 dakika sürer. Pil en az %40 olsun, bilgisayarı uyutma. Wi-Fi dosyaları tablette bulunmazsa resmî EBA paketi (615 MB) indirilir."
  echo "Tablet birkaç kez yeniden başlar, bağlantı kopup gelir; bu normaldir. Betik istemedikçe tuşlara basma, kabloyu çekme."
  onay || return 1
  if [ $ilk = 1 ]; then baslik "TWRP adımı"
    ilk_twrp --apply --yes || { cerceve "TAM KURULUM TWRP ADIMINDA DURDU" "Android'e ve verilere dokunulmadı." "Yukarıda yazan nedeni gider, sonra menüden yeniden 1'i seç." "Günlük: $NVX_LOG"; return 1; }
  fi
  kurulum kur "$@" --apply --yes || { echo "Tam kurulum tamamlanmadı. Yukarıda yazanı yap, sonra menüden yeniden 1'i seç. TWRP yazıldıysa yeniden yazılmaz."; return 1; }
}

# ---------- komut satiri ----------
yardim_en() { cat <<'T'
nvx.sh - E-Tab 5 (MT6592) Android 15 setup helper. Without arguments it opens the menu.
  ./nvx.sh verify   [--package | --hash FILE | --archive FILE | --backup FOLDER]
  ./nvx.sh check                                switch the tablet to TWRP and check it (does not write)
  ./nvx.sh full     [--apply] [--yes]           full installation: writes TWRP if missing, then install (menu 1)
  ./nvx.sh install  [--apply] [--yes] [--backup FOLDER | --no-backup] [--rom etab_5ROMyukleme.zip]
  ./nvx.sh update   [--apply] [--yes] [--backup FOLDER | --no-backup]   (data is kept)
  ./nvx.sh twrp     [--apply] [--yes]           replace the TWRP in RECOVERY with the one in the package
  ./nvx.sh ilktwrp  [--apply] [--yes]           write TWRP for the first time (stock 4.4.2, USB); without --apply it only reads
  ./nvx.sh magisk   [--apply] [--yes]           download the official Magisk and patch BOOT (data is kept)
  ./nvx.sh gapps    [--apply] [--yes]           download LiteGapps and install it as a Magisk module
  ./nvx.sh playid                               GSF ID for Google Play registration (shown only on the screen)
  ./nvx.sh restore  (--from-backup FOLDER | --stock FOLDER) [--apply] [--yes]
  ./nvx.sh lang     tr|en
Without --apply it is a dry run: nothing is written to the tablet.
T
}
if [ $# -gt 0 ]; then
  k=$1; shift
  case "$k" in
    verify) case "${1:---package}" in --package) paket_denetle;; --hash) ozet "${2:?dosya gerekli / file required}";; --archive) arsiv_test "${2:?dosya gerekli / file required}";; --backup) yedek_denetle "${2:?klasör gerekli / folder required}" && echo "Yedek sağlam.";; *) exit 2;; esac;;
    check) gerek adb && twrp_al;;
    full) tam_kurulum "$@";; install) kurulum kur "$@";; magisk) magisk_kur "$@";; gapps) gapps_kur "$@";; playid) gsf_goster;; update) kurulum guncelle "$@";; twrp) twrp_guncelle "$@";; ilktwrp) ilk_twrp "$@";; restore) geri_don "$@";;
    lang) case "${1:-}" in tr|en) dil_sec "$1";; *) echo "Kullanım: ./nvx.sh lang tr|en"; exit 2;; esac;;
    *) if [ "$DIL" = en ]; then yardim_en; else sed -n '2,17p' "$0"; fi; exit 2;;
  esac; exit $?
fi

# ---------- menuler ----------
menu() { # BASLIK [ALT] SATIR...
  local b=$1 alt=""; shift
  if [[ "$1" == "ALT:"* ]]; then alt=${1#ALT:}; shift; fi
  printf '\n================================================================\n'
  echo "  $b"; [ -z "$alt" ] || echo "  $alt"
  printf '%s\n' '----------------------------------------------------------------'
  for alt in "$@"; do echo "  $alt"; done
  printf '%s\n' '----------------------------------------------------------------'
  read -r -p "$(T "Seçim"): " C || C=0; C=${C//[[:space:]]/}
}
echo "Günlük: $NVX_LOG"
while :; do
  menu "General Mobile E-Tab 5 — Android 15 Kurulum ($SURUM$([ "$DURUM" = kararli ] || echo ', DENEME'))" \
    "ALT:Tek adımda kurulum: 1. Sonra isteğe bağlı: 2 -> 3" \
    "1  Tam kurulum: TWRP ve Android 15'i kur (her şey silinir, onay sorar)" \
    "2  Magisk ekle (root, isteğe bağlı)" \
    "3  Google uygulamalarını ekle (isteğe bağlı, Magisk'i de kurar)" \
    "4  Yalnız sistemi güncelle (veriler, hesaplar ve uygulamalar kalır)" \
    "5  Geri dönüş (yedek veya stok Android)" \
    "6  Doğrulama, test ve TWRP" \
    "7  Google Play kaydı için kimliği göster" \
    "8  English" \
    "0  Çıkış"
  case "$C" in
    1) tam_kurulum --apply; bekle;;
    2) magisk_kur && magisk_kur --apply; bekle;;
    3) gapps_kur && gapps_kur --apply; bekle;;
    7) gsf_goster; bekle;;
    8) if [ "$DIL" = en ]; then dil_sec tr; else dil_sec en; fi;;
    4) kurulum guncelle && kurulum guncelle --apply; bekle;;
    6) while :; do menu "DOĞRULAMA, TEST VE TWRP" "1  Paket dosyalarını denetle" "2  Bağlantıyı dene" "3  Tableti TWRP'ye al ve denetle (yazmaz)" "4  İndirdiğim bir dosyanın SHA-256'sı" "5  Bir ZIP'i sına" "6  Bir yedek klasörünü denetle" "7  Tabletteki TWRP'yi güncelle (yalnız RECOVERY yazılır, onay sorar)" "8  Tablette TWRP yoksa: denetle (yalnız okur)" "9  Tablette TWRP yoksa: TWRP'yi ilk kez yaz (onay sorar)" "0  Geri"
        case "$C" in 1) paket_denetle; bekle;; 2) baglanti; bekle;; 3) gerek adb && twrp_al; bekle;; 4) f=$(sec "Dosya") && ozet "$f"; bekle;; 5) f=$(sec "ZIP") && arsiv_test "$f"; bekle;; 6) f=$(sec "Yedek klasörü" dir) && yedek_denetle "$f" && echo "Yedek sağlam."; bekle;;
          7) twrp_guncelle && twrp_guncelle --apply; bekle;; 8) ilk_twrp; bekle;; 9) ilk_twrp --apply; bekle;; 0) break;; esac; done;;
    5) while :; do menu "GERİ DÖNÜŞ (tablet TWRP'de)" "1  Kurulumdan önceki yedeğe dön (yedek-... klasörü)" "2  Stok Android'e dön (system.img ve boot.img olan klasör)" "3  Tablet hiç açılmıyorsa" "0  Geri"
        case "$C" in 1) f=$(sec "Yedek klasörü" dir) && geri_don --from-backup "$f" && geri_don --from-backup "$f" --apply; bekle;; 2) f=$(sec "Stok klasörü" dir) && geri_don --stock "$f" && geri_don --stock "$f" --apply; bekle;; 3) brom_bilgi; bekle;; 0) break;; esac; done;;
    0) exit 0;;
  esac
done
