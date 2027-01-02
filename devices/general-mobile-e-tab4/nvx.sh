#!/usr/bin/env bash
# nvx.sh - E-Tab 4 (Exynos 4412) nvx1.3 Linux tool and menu.
# All Linux functions (checksums, file picker, firmware extraction, stock zip preparation,
# install, RAM test, restore, optional Magisk/LiteGapps) live here.
# Run with no arguments for the interactive menu, or pass a subcommand:
#   ./nvx.sh verify   [--package | --fw | --hash FILE | --archive FILE]
#   ./nvx.sh firmware [--zip FILE | --adb] [--out DIR] [--mfc FILE]
#   ./nvx.sh fastboot
#   ./nvx.sh install  [--apply] [--ram-test] [--yes] [--firmware DIR] [--backup DIR]
#   ./nvx.sh update   [--apply] [--yes] [--firmware DIR] [--backup DIR]   (system only, data kept)
#   ./nvx.sh restore  (--from-backup DIR | --stock-zip ZIP) [--apply] [--yes]
#   ./nvx.sh magisk   APK [--litegapps ZIP]
set -uo pipefail

PKG=$(cd "$(dirname "$0")" && pwd)
FW="$PKG/fw"
DEV_SCRIPT="$PKG/device/willow-twrp.sh"
TWRP_IMG=twrp-3.7.0_9-nvx1.img
BL02_IMG=bl02-v3-nvx1.img
BL02_RAM_IMG=bl02-ram-nvx1.img
BOOT_IMG=boot-7.1.1-nvx1.3.img
SYSTEM_IMG=system-10go-nvx1.3.img
URL_STOCK=https://cdnvideo.eba.gov.tr/ETAB4/Yandan_sarjli_etab4.zip
STOCK=""; MAGISK=""; LITEGAPPS=""

mkdir -p "$PKG/logs"
# log mask: GSF/Android ID, MAC, serials (12+ upper-case letters/digits with a digit), $HOME
nvx_mask() {
  if command -v perl >/dev/null; then
    perl -pe 'BEGIN{$|=1} s/(android_id\D{0,3})\d{6,}/$1<gsf>/gi; s/(?<![0-9A-Fa-f:])(?:[0-9A-Fa-f]{2}:){5}[0-9A-Fa-f]{2}(?![0-9A-Fa-f:])/<mac>/g; s/(?<![0-9A-Za-z-])(?!SMDKEXYNOS)(?=[A-Z]*[0-9])[A-Z0-9]{12,}(?![0-9A-Za-z-])/<seri>/g; s/\Q$ENV{HOME}\E/~/g'
  else
    sed -u -E -e 's/(android_id[^0-9]{0,3})[0-9]{6,}/\1<gsf>/g' -e 's/([0-9A-Fa-f]{2}:){5}[0-9A-Fa-f]{2}/<mac>/g' -e "s#$HOME#~#g"
  fi
}
# Time stamp per line, taken when the line is written (mawk buffers pipe input, so the old awk
# stamp showed the end time of the whole command on every line).
nvx_stamp() {
  if command -v perl >/dev/null; then
    perl -MPOSIX=strftime -pe 'BEGIN{$|=1} $_ = strftime("[%H:%M:%S] ", localtime) . $_'
  else
    local l; while IFS= read -r l || [ -n "$l" ]; do printf '[%(%H:%M:%S)T] %s\n' -1 "$l"; done
  fi
}
LOG="${NVX_LOG:-$PKG/logs/nvx1-$(date +%Y%m%d-%H%M%S).log}"
if [ -z "${NVX_LOG_ACTIVE:-}" ]; then
  export NVX_LOG="$LOG" NVX_LOG_ACTIVE=1
  exec > >(tee >(nvx_stamp | nvx_mask >> "$LOG" 2>/dev/null || true)) 2>&1
  echo "Günlük: $LOG"
fi
# The live percentage goes to /dev/tty. Without a terminal [ -w /dev/tty ] can be true while opening
# it fails, and every write then left a bash error line in the log: try one real open, once.
if { : >/dev/tty; } 2>/dev/null; then NVX_TTY=1; else NVX_TTY=0; fi
tty_out()   { [ "$NVX_TTY" = 1 ] || return 0; { printf "$@" >/dev/tty; } 2>/dev/null || true; }
tty_clear() { tty_out '\r%-96s\r' ""; }
# Progress in the log: one line per 10 % (the live line on the terminal is not logged).
log_pct() {  # tag label pct cur tot el ; uses/updates NVX_LASTDEC of the caller
  local d=$(( $3 / 10 ))
  [ "$d" -gt "$NVX_LASTDEC" ] || return 0
  NVX_LASTDEC=$d; tty_clear
  echo "[$1] $2: %$3 ($(fmt_mb "$4") / $(fmt_mb "$5") MB, $(fmt_sec "$6"))"
}

# ---------- common helpers ----------

say()       { printf '\n== %s\n' "$*"; }
die()       { echo "ERROR: $*" >&2; return 1; }
need()      { command -v "$1" >/dev/null || { echo "ERROR: $1 not found" >&2; return 1; }; }
pause()     { [ -t 0 ] && read -r -p "Devam için Enter..." _ || true; }
answer_ok() { case "$(printf '%s' "$1" | tr -d ' \r' | LC_ALL=C tr '[:upper:]' '[:lower:]')" in y|yes|e|evet) return 0;; esac; return 1; }
ask()       { local a; read -r -p "$1 [e/h]: " a || return 1; answer_ok "$a"; }
sha_of()    { [ -f "$1" ] && sha256sum "$1" | cut -d' ' -f1 || true; }
fmt_mb()    { awk -v b="$1" 'BEGIN{printf "%.1f", b/1048576.0}'; }
fmt_sec()   { printf '%02d:%02d' $(( $1 / 60 )) $(( $1 % 60 )); }
part_bytes() {
  case "$1" in 5) echo 10452992;; 6) echo 10452992;; 8) echo 466583552;; 9) echo 733970432;; *) echo 0;; esac
}
show_banner() {
  local title="$1"; shift
  printf '\n================================================================\n'
  printf '  %s\n' "$title"
  for l in "$@"; do printf '  %s\n' "$l"; done
  printf '================================================================\n'
}
adb_pull_progress() {
  local tag="$1" label="$2" src="$3" dst="$4" tot="$5"
  local tot_mb t0 now el cur cur_mb spd pct rc=0 NVX_LASTDEC=0
  tot_mb=$([ "$tot" -gt 0 ] && fmt_mb "$tot" || echo "?")
  t0=$(date +%s)
  adb pull "$src" "$dst" >/tmp/nvx_pull.out 2>&1 &
  local pid=$!
  while kill -0 "$pid" 2>/dev/null; do
    now=$(date +%s); el=$(( now - t0 )); [ "$el" -lt 1 ] && el=1
    cur=$(stat -c %s "$dst" 2>/dev/null || echo 0)
    cur_mb=$(fmt_mb "$cur")
    spd=$(awk -v b="$cur" -v s="$el" 'BEGIN{printf "%.1f", b/1048576.0/s}')
    if [ "$tot" -gt 0 ]; then
      pct=$(( cur * 100 / tot )); [ "$pct" -gt 100 ] && pct=100
      log_pct "$tag" "$label" "$pct" "$cur" "$tot" "$el"
      tty_out '\r[%s] %s | %s / %s MB (%%%d) | %s MB/s | %s - DEVAM EDIYOR (kabloyu cekmeyin)   ' \
        "$tag" "$label" "$cur_mb" "$tot_mb" "$pct" "$spd" "$(fmt_sec $el)"
    fi
    sleep 1
  done
  wait "$pid" || rc=$?
  tty_clear
  now=$(date +%s); el=$(( now - t0 )); [ "$el" -lt 1 ] && el=1
  cur=$(stat -c %s "$dst" 2>/dev/null || echo 0)
  cur_mb=$(fmt_mb "$cur")
  spd=$(awk -v b="$cur" -v s="$el" 'BEGIN{printf "%.1f", b/1048576.0/s}')
  if [ "$rc" = 0 ]; then
    echo "OK   [$tag] $label: $cur_mb / $tot_mb MB ($el sn, $spd MB/s)"
  else
    echo "HATA [$tag] $label (rc=$rc, $cur_mb / $tot_mb MB, $el sn)"
    cat /tmp/nvx_pull.out 2>/dev/null || true
  fi
  rm -f /tmp/nvx_pull.out
  return "$rc"
}
dev_progress() {
  # Runs CMD in TWRP, shows PROGRESS lines as a live percentage and RETURNS THE DEVICE EXIT CODE
  # (the old version returned the loop status, so a failed read-back did not stop the install).
  # Watchdog: warns after 3 min without progress (12 min for steps without a percentage); it
  # never stops a write.
  local tag="$1" label="$2" cmd="$3"
  echo "[$tag] $label - DEVAM EDIYOR (kabloyu cekmeyin)"
  local t0 line pos=-1 tot pct el cur_mb tot_mb spd rc=255 fd still0 warned=0 lim NVX_LASTDEC=0
  t0=$(date +%s); still0=$t0
  exec {fd}< <(adb shell "$cmd; echo NVX_RC=\$?" 2>&1)
  while :; do
    if IFS= read -r -t 5 -u "$fd" line; then
      line="${line%$'\r'}"
      case "$line" in
        PROGRESS\ *)
          set -- $line
          [ "${2:-0}" != "$pos" ] && { still0=$(date +%s); warned=0; }
          pos="${2:-0}"; tot="${3:-0}"
          el=$(( $(date +%s) - t0 )); [ "$el" -lt 1 ] && el=1
          if [ "$tot" -gt 0 ]; then
            pct=$(( pos * 100 / tot )); [ "$pct" -gt 100 ] && pct=100
            log_pct "$tag" "$label" "$pct" "$pos" "$tot" "$el"
            if [ "$NVX_TTY" = 1 ]; then
              cur_mb=$(fmt_mb "$pos"); tot_mb=$(fmt_mb "$tot")
              spd=$(awk -v b="$pos" -v s="$el" 'BEGIN{printf "%.1f", b/1048576.0/s}')
              tty_out '\r[%s] %s | %s / %s MB (%%%d) | %s MB/s | %s - DEVAM EDIYOR (kabloyu cekmeyin)   ' \
                "$tag" "$label" "$cur_mb" "$tot_mb" "$pct" "$spd" "$(fmt_sec $el)"
            fi
          fi ;;
        STALL\ *) ;;
        NVX_RC=*) rc="${line#NVX_RC=}" ;;
        SYNC\ *) tty_clear
           echo "[$tag] $label - tampon diske yaziliyor (sync), bekleyin..."; still0=$(date +%s) ;;
        *) tty_clear
           echo "$line"; still0=$(date +%s) ;;
      esac
    else
      [ $? -gt 128 ] || break   # >128: read timed out, adb still running; else EOF
    fi
    if [ "$pos" -ge 0 ]; then lim=180; else lim=720; fi
    if [ $warned = 0 ] && [ $(( $(date +%s) - still0 )) -ge $lim ]; then
      warned=1
      tty_clear
      echo "UYARI: $(( lim / 60 )) dakikadir ilerleme yok (p9 SHA-256 geri-okuma dogrulamasi 10-15 dk sessiz surebilir). Kabloyu CEKMEYIN, pencereyi KAPATMAYIN. 20 dakika dolarsa ekranin fotografini cekin ve gunluk dosyasiyla destek isteyin: $LOG"
    fi
  done
  exec {fd}<&-
  tty_clear
  [ "$rc" = 0 ] || echo "HATA [$tag] $label (cihaz cikis kodu: $rc)"
  return "$rc"
}

wait_twrp_ready() {
  # TWRP enumerates as adb (4EE7) first and switches to mtp,adb (4EE2) ~10-20 s later, resetting USB once.
  echo "TWRP USB oturması bekleniyor (en çok 25 sn)..."
  local i st mtp=0
  for i in $(seq 25); do
    st=$(timeout 5 adb shell getprop sys.usb.state 2>/dev/null | tr -d '\r' || true)
    case "$st" in *mtp*) mtp=1; break;; esac
    sleep 1
  done
  sleep 2
  for i in $(seq 20); do
    [ "$(adb get-state 2>/dev/null)" = recovery ] && {
      if [ "$mtp" = 1 ]; then echo "TWRP USB hazır (mtp,adb)."; else echo "TWRP USB hazır (adb)."; fi
      return 0
    }
    sleep 1
  done
  return 1
}

pick() {
  local start="$PKG/downloads" p=""
  [ -d "$start" ] || start="$HOME"
  if [ -n "${DISPLAY:-}${WAYLAND_DISPLAY:-}" ] && command -v zenity >/dev/null; then
    if [ "${2:-}" = dir ]; then p=$(zenity --file-selection --directory --title="$1" --filename="$start/" 2>/dev/null || true)
    else p=$(zenity --file-selection --title="$1" --filename="$start/" 2>/dev/null || true); fi
  else
    read -r -e -p "$1 (tam yol): " p || return 1
    p="${p/#\~/$HOME}"
  fi
  [ -n "$p" ] && [ -e "$p" ] || { echo "Seçilmedi." >&2; return 1; }
  echo "$p"
}

zip_ok() { python3 -I -c 'import sys,zipfile; sys.exit(zipfile.ZipFile(sys.argv[1]).testzip() is not None)' "$1" 2>/dev/null; }
arc_test() {
  local n=${1##*/}
  case "$1" in
    *.rar|*.RAR)
      if command -v unrar >/dev/null; then
        unrar t -idq "$1" >/dev/null 2>&1 && echo "OK     $n (arşiv sağlam)" || { echo "BOZUK  $n: yeniden indir"; return 1; }
      else echo "?      $n (rar testi için unrar gerekli)"; fi ;;
    *) zip_ok "$1" && echo "OK     $n (arşiv sağlam)" || { echo "BOZUK  $n: yeniden indir"; return 1; } ;;
  esac
}

stock_zip() {
  [ -n "$STOCK" ] && return 0
  echo "Resmî stok zip'i seç: Yandan_sarjli_etab4.zip ya da içindeki fatihVE_mehmet-ota-...zip"
  echo "(yoksa indir: $URL_STOCK)"
  local z; z=$(pick "Resmî stok zip") || return 1
  arc_test "$z" || return 1
  case "${z##*/}" in fatihVE_mehmet-ota-*) STOCK=$z; return 0;; esac
  mkdir -p "$PKG/downloads"
  STOCK=$(python3 -I -c 'import sys,zipfile
z=zipfile.ZipFile(sys.argv[1]); n=[x for x in z.namelist() if x.endswith("-signed.zip") and "fatihVE" in x][0]
o=sys.argv[2]+"/"+n.split("/")[-1]; open(o,"wb").write(z.read(n)); print(o)' "$z" "$PKG/downloads") \
    || { echo "Bu zip'in içinde fatihVE_mehmet-ota-...zip yok."; return 1; }
}

# ---------- firmware extraction ----------

do_firmware() {
  local out="$FW" mfc="" src="" mode=""
  local mfc_sha="d4994caeae4b76002a9fc566dbebd5f42906f9c9b97c60b007e2474acfa15e10"
  local mfc_urls="https://git.kernel.org/pub/scm/linux/kernel/git/firmware/linux-firmware.git/plain/s5p-mfc.fw
https://gitlab.com/kernel-firmware/linux-firmware/-/raw/main/s5p-mfc.fw"
  local files="system/vendor/firmware/fw_bcmdhd.bin|brcmfmac4334-sdio.bin|d365d41f89406477a8003f5206a8fbbfddfa0ba8a45fdc5f4374d6ca7c4af3e6
system/etc/wifi/bcmdhd.cal|brcmfmac4334-sdio.txt|69331a205eb6f9f42eea0b341de5556446c90b315e9c3a9ca8fec7576706266d
system/vendor/firmware/bcm4334.hcd|BCM4334B0.hcd|c4c4fbe408850209e45b4b21d165de7dc6d79b056c1f286c0894fb85e9d8a3c8"
  local cache="${XDG_DATA_HOME:-$HOME/.local/share}/nvx1/fw"

  while [ $# -gt 0 ]; do
    case "$1" in
      --zip) mode=zip; src="${2:?}"; shift 2;;
      --adb) mode=adb; shift;;
      --out) out="${2:?}"; shift 2;;
      --mfc) mfc="${2:?}"; shift 2;;
      *) echo "usage: ./nvx.sh firmware [--zip FILE | --adb] [--out DIR] [--mfc FILE]"; return 2;;
    esac
  done

  fw_complete() {
    local d="$1" path name sum
    [ "$(sha_of "$d/s5p-mfc.fw")" = "$mfc_sha" ] || return 1
    while IFS='|' read -r path name sum; do
      [ "$(sha_of "$d/brcm/$name")" = "$sum" ] || return 1
    done <<< "$files"
  }
  fw_finish() {
    ( cd "$out" && sha256sum brcm/* s5p-mfc.fw > SHA256SUMS )
    if [ "$(cd "$out" && pwd -P)" != "$(mkdir -p "$cache" && cd "$cache" && pwd -P)" ]; then
      mkdir -p "$cache/brcm"
      cp -f "$out"/brcm/* "$cache/brcm/"
      cp -f "$out/s5p-mfc.fw" "$out/SHA256SUMS" "$cache/"
      chmod -R go-rwx "$cache"
    fi
    echo "done: $out (keep these files private; they are not part of the release)"
    return 0
  }

  need sha256sum || return 1
  local tmp; tmp=$(mktemp -d)
  mkdir -p "$out/brcm"

  if [ -z "$mfc" ]; then
    if fw_complete "$out"; then echo "OK    firmware zaten var ve doğrulandı: $out"; rm -rf "$tmp"; fw_finish; return $?; fi
    local c a
    for c in "$out/../fw-ozel" "$out/../../fw-ozel" "$out/../../../fw-ozel" "$cache"; do
      fw_complete "$c" || continue
      c=$(cd "$c" && pwd -P); a=e
      [ -t 0 ] && read -r -p "Mevcut firmware bulundu ve doğrulandı ($c), kullanılsın mı? [E/h]: " a
      case "${a:-e}" in h|H|hayır|hayir|HAYIR|n|N|no|NO) continue;; esac
      mkdir -p "$out/brcm"; cp -f "$c"/brcm/* "$out/brcm/"; cp -f "$c/s5p-mfc.fw" "$out/"
      if fw_complete "$out"; then echo "OK    mevcut firmware kopyalandı: $c"; rm -rf "$tmp"; fw_finish; return $?; fi
    done
  fi
  if [ -z "$mode" ]; then
    rm -rf "$tmp"
    echo "Hazır firmware yok: resmî stok zip gerekiyor (--zip FILE ya da --adb)."
    return 3
  fi

  local z="$src" inner
  if [ "$mode" = zip ]; then
    need unzip || { rm -rf "$tmp"; return 1; }
    [ -f "$src" ] || { rm -rf "$tmp"; die "$src not found"; return 1; }
    if ! unzip -l "$z" system/etc/wifi/bcmdhd.cal >/dev/null 2>&1; then
      inner=$(unzip -Z1 "$z" | grep -E 'ota.*signed\.zip$' | head -1 || true)
      [ -n "$inner" ] || { rm -rf "$tmp"; die "no stock OTA zip inside $src"; return 1; }
      echo "inner update: $inner"
      unzip -q -j "$z" "$inner" -d "$tmp"
      z="$tmp/$(basename "$inner")"
    fi
  elif [ "$mode" = adb ]; then
    need adb || { rm -rf "$tmp"; return 1; }
    [ "$(adb get-state 2>/dev/null)" = device ] || { rm -rf "$tmp"; die "no tablet in adb 'device' state"; return 1; }
    echo "tablet Android version: $(adb shell getprop ro.build.version.release | tr -d '\r') (expected 4.2.2)"
  fi

  local fail=0 path name sum dst got
  while IFS='|' read -r path name sum; do
    dst="$out/brcm/$name"
    if [ "$(sha_of "$dst")" = "$sum" ]; then echo "OK    $name (zaten var)"; continue; fi
    if [ "$mode" = zip ]; then unzip -p "$z" "$path" > "$dst"; else adb pull "/$path" "$dst" >/dev/null; fi
    got=$(sha_of "$dst")
    if [ "$got" = "$sum" ]; then echo "OK    $name"; else echo "BAD   $name ($got)"; rm -f "$dst"; fail=1; fi
  done <<< "$files"

  local m="$out/s5p-mfc.fw" u p
  if [ -n "$mfc" ]; then
    if [ "$(sha_of "$mfc")" = "$mfc_sha" ]; then cp "$mfc" "$m"; else echo "BAD   s5p-mfc.fw: seçilen dosya yanlış ($mfc). Kullanmayın."; fi
  elif [ "$(sha_of "$m")" != "$mfc_sha" ]; then
    while read -r u; do
      if command -v curl >/dev/null; then curl -fsSL -A nvx-firmware-fetch --max-time 120 -o "$m.part" "$u" || true
      elif command -v wget >/dev/null; then wget -q -U nvx-firmware-fetch -T 120 -O "$m.part" "$u" || true; fi
      if [ "$(sha_of "$m.part")" = "$mfc_sha" ]; then mv -f "$m.part" "$m"; break; fi
      rm -f "$m.part"
    done <<< "$mfc_urls"
    if [ "$(sha_of "$m")" != "$mfc_sha" ] && [ -t 0 ]; then
      echo; echo "s5p-mfc.fw (video çözücü) indirilemedi. Tarayıcıyla şu adresten indirin:"
      echo "$mfc_urls" | sed 's/^/  /'
      read -r -e -p "İndirdiğiniz s5p-mfc.fw dosyasının yolu (boş: vazgeç): " p || true
      p="${p/#\~/$HOME}"
      if [ -n "$p" ]; then
        if [ "$(sha_of "$p")" = "$mfc_sha" ]; then cp "$p" "$m"; else echo "BAD   s5p-mfc.fw: seçilen dosya yanlış. Kullanmayın."; fi
      fi
    fi
  fi
  if [ "$(sha_of "$m")" = "$mfc_sha" ]; then echo "OK    s5p-mfc.fw"
  else rm -f "$m"; fail=1; [ -n "$mfc" ] || echo "EKSİK s5p-mfc.fw: indirilemedi. Adım 1'i tekrar çalıştırın; diğer dosyalar korunur."; fi

  ( cd "$out" && sha256sum brcm/* s5p-mfc.fw > SHA256SUMS ) 2>/dev/null || ( cd "$out" && sha256sum brcm/* > SHA256SUMS )
  rm -rf "$tmp"
  [ $fail -eq 0 ] || { echo "Firmware eksik; kuruluma geçmeyin. Adım 1'i tekrar deneyin." >&2; return 1; }
  fw_finish
}

# ---------- stock OTA zip preparation for TWRP ----------

prepare_stock_zip() {
  python3 -I - "$1" "$2" "$3" <<'PY'
import re, sys, zipfile
src, out, mmc = sys.argv[1:4]
if not re.fullmatch(r'mmcblk[01]', mmc): sys.exit('bad MMC: ' + mmc)
S = 'META-INF/com/google/android/updater-script'
zin = zipfile.ZipFile(src)
text = zin.read(S).decode()
res, skip = [], False
for l in text.splitlines():
    t = l.strip()
    if skip or t.startswith('assert('):
        skip = not t.endswith(');'); continue
    if t.startswith(('format(', 'ifelse(', 'unmount("/cache")', 'delete(', 'run_program(')) or 'secured_' in t:
        continue
    if t.startswith('package_extract_file("bootlogo.bmp"'):
        l = 'package_extract_file("bootlogo.bmp", "/dev/block/mmcblk0p7");'
    res.append(l.replace('"/system', '"/stock').replace('mmcblk0', mmc))
new = '\n'.join(res) + '\n'
for need in ('mount("ext4", "EMMC", "/dev/block/%sp9", "/stock");' % mmc,
             'package_extract_dir("system", "/stock");',
             'package_extract_file("boot.img", "/dev/block/%sp5");' % mmc,
             'package_extract_file("bootlogo.bmp", "/dev/block/%sp7");' % mmc, 'unmount("/stock");'):
    if need not in new: sys.exit('updater-script check failed: missing ' + need)
for bad in ('format(', 'assert(', 'boot0', '/system', 'mmcblk0' if mmc != 'mmcblk0' else '#none#'):
    if bad in new: sys.exit('updater-script check failed: still has ' + bad)
with zipfile.ZipFile(out, 'w', zipfile.ZIP_DEFLATED) as zo:
    for i in zin.infolist():
        if i.filename.startswith('META-INF/') and i.filename != S and not i.filename.endswith('update-binary'):
            continue
        zo.writestr(i, new if i.filename == S else zin.read(i.filename), compress_type=i.compress_type)
print('stock zip ready: %s (%d lines in updater-script)' % (out, len(res)))
PY
}

# ---------- fastboot, install, RAM test ----------

waitfb() {
  local i fb
  for i in $(seq "$1"); do
    fb=$(timeout 5 fastboot devices 2>/dev/null | awk 'NR==1{print $1}')
    [ -n "$fb" ] && { echo "Tablet fastboot modunda: $fb"; return 0; }
    sleep 1
  done
  return 1
}

step_fastboot() {
  local w=3
  echo "adb:"; adb devices | sed 1d
  if [ "$(adb get-state 2>/dev/null)" = device ] && ask "Tablet Android'de. Fastboot'a geçirilsin mi (adb reboot fastboot)?"; then
    adb reboot fastboot; w=40; echo "Tablet fastboot'a geçiyor, en çok 40 saniye bekleniyor..."
  fi
  waitfb $w && return 0
  echo "Tablet fastboot'ta görünmüyor."
  echo " - Stok Android 4.2.2'de fastboot'a tuşla girilmez: Ayarlar'da USB hata ayıklamayı açın, USB izin"
  echo "   sorusunu onaylayın, Adım 2'yi tekrar seçin (betik adb reboot fastboot yapar)."
  echo " - nvx1 kuruluysa: tablet kapalıyken Ses Kısma basılı + Güç -> BOOT MENU -> Fastboot."
  echo " - Fastboot ekranı açık ama görünmüyorsa: USB kablosunu/portu değiştirin; Linux'ta 'fastboot devices' boşsa"
  echo "   USB izni (udev kuralı) eksik olabilir; 'sudo fastboot devices' ile deneyin."
  return 1
}

do_install() {
  local apply=0 yes=0 ramtest=0 fw="" bk="$PKG/backup-$(date +%Y%m%d-%H%M%S)"
  while [ $# -gt 0 ]; do
    case "$1" in
      --apply) apply=1; shift;;
      --yes) yes=1; shift;;
      --ram-test) apply=1; yes=1; ramtest=1; shift;;
      --firmware) fw="$2"; shift 2;;
      --backup) bk="$2"; shift 2;;
      *) echo "usage: ./nvx.sh install [--apply] [--ram-test] [--firmware DIR] [--backup DIR]"; return 2;;
    esac
  done
  run_i() { if [ $apply = 1 ]; then echo "+ $*"; "$@"; else echo "DRYRUN: $*"; fi; }
  dev_i() { run_i adb shell "sh /tmp/willow-twrp.sh $*"; }

  say "1/9 tools and checksums"
  for t in adb fastboot sha256sum; do need "$t" || return 1; done
  (cd "$PKG" && sha256sum -c --quiet SHA256SUMS) || { die "SHA256SUMS check failed: do not continue"; return 1; }
  echo "package checksums OK"
  [ -z "$fw" ] || (cd "$fw" && sha256sum -c --quiet SHA256SUMS) || { die "firmware SHA256SUMS failed"; return 1; }
  [ -n "$fw" ] || echo "WARNING: no --firmware: Wi-Fi and Bluetooth will not work"

  [ $ramtest = 1 ] && say "RAM test: nothing is written / RAM testi: hiçbir şey yazılmaz"
  say "2/9 confirmation"
  echo "This will ERASE all user data and write p5, p6, p8, p9 on the tablet."
  echo "A copy of p5/p6/p8/p9 is saved first to: $bk"
  if [ $apply = 1 ] && [ $yes = 0 ]; then
    local a; read -r -p "Type yes (or evet) to continue: " a || return 1
    answer_ok "$a" || { die "cancelled"; return 1; }
  fi

  say "3/9 start TWRP from RAM (nothing written yet)"
  if [ $apply = 1 ] && [ $ramtest = 0 ] && [ "$(adb get-state 2>/dev/null)" = recovery ]; then
    echo "Tablet zaten TWRP (recovery) modunda; fastboot adımı atlanıyor."
    wait_twrp_ready || { die "TWRP USB kararlı değil; hiçbir şey yazılmadı."; return 1; }
  else
    if [ $apply = 1 ]; then
      [ "$(timeout 5 fastboot devices | grep -c .)" = 1 ] || { die "need exactly one tablet in fastboot mode / HATA: fastboot'ta tek bir tablet görünmeli (Adım 2)"; return 1; }
    fi
    run_i timeout 90 fastboot boot "$PKG/$BL02_RAM_IMG" || return 1
    if [ $apply = 1 ]; then
      echo "waiting for the secondary boot loader (up to 60 s)..."
      local ok=0 i
      for i in $(seq 60); do timeout 5 fastboot getvar nvj-version 2>&1 | grep -q 'BL02' && { ok=1; break; }; sleep 1; done
      [ $ok = 1 ] || { die "BL02 did not appear in 60 s; nothing was written. / HATA: İkinci U-Boot BL02 60 sn'de görünmedi, tablete hiçbir şey yazılmadı. Güç tuşuna uzun basıp kapatın, Adım 2 ile fastboot'a alıp tekrar deneyin; günlük dosyasını gönderin."; return 1; }
    fi
    run_i timeout 90 fastboot boot "$PKG/$TWRP_IMG" || return 1
    if [ $apply = 1 ]; then
      echo "waiting for TWRP (up to 120 s)..."
      for i in $(seq 120); do [ "$(adb get-state 2>/dev/null)" = recovery ] && break; sleep 1; done
      [ "$(adb get-state 2>/dev/null)" = recovery ] || { die "TWRP did not come up in 120 s; nothing was written. / HATA: TWRP 120 sn'de açılmadı, tablete hiçbir şey yazılmadı. Güç tuşuna uzun basıp kapatın, Adım 2'den tekrar deneyin; günlük dosyasını gönderin."; return 1; }
      wait_twrp_ready || { die "TWRP USB connection dropped; nothing was written."; return 1; }
    fi
  fi
  run_i adb push "$DEV_SCRIPT" /tmp/willow-twrp.sh || return 1
  local mmc="mmcblkN"
  if [ $apply = 1 ]; then
    mmc=$(adb shell sh /tmp/willow-twrp.sh detect | tr -d '\r')
    case "$mmc" in mmcblk[01]) echo "eMMC: $mmc";; *) die "eMMC layout check failed: $mmc"; return 1;; esac
  else echo "DRYRUN: adb shell sh /tmp/willow-twrp.sh detect"; fi
  if [ $ramtest = 1 ]; then
    echo "RAM testi tamam: BL02 ve TWRP RAM'den açıldı, eMMC bulundu; tablete hiçbir şey yazılmadı. Tablet yeniden başlıyor."
    adb shell reboot || true
    return 0
  fi

  say "4/9 backup of the current partitions to $bk (p5, p6, p8 ~445 MB, p9 ~700 MB)"
  run_i mkdir -p "$bk" || return 1
  local p f pb
  for p in 5 6 8 9; do
    if [ $apply = 1 ]; then
      pb=$(part_bytes "$p")
      if ! adb_pull_progress "4/9" "Yedek p$p" "/dev/block/${mmc}p$p" "$bk/p$p.img" "$pb"; then
        echo "UYARI: backup pull p$p kesildi; TWRP USB beklenip 1 kez yeniden deneniyor..."
        wait_twrp_ready && adb_pull_progress "4/9" "Yedek p$p" "/dev/block/${mmc}p$p" "$bk/p$p.img" "$pb" || return 1
      fi
    else
      run_i adb pull "/dev/block/${mmc}p$p" "$bk/p$p.img" || return 1
    fi
  done
  [ $apply = 1 ] && (cd "$bk" && sha256sum p*.img > SHA256SUMS && cat SHA256SUMS)

  say "5/9 format /data (no discard) and use it as staging area"
  if [ $apply = 1 ]; then dev_progress "5/9" "/data bicimlendiriliyor" "sh /tmp/willow-twrp.sh format-data" || return 1
  else dev_i format-data || return 1; fi
  dev_i stage || return 1

  say "6/9 copy images to the tablet"
  for f in "twrp:$TWRP_IMG" "system:$SYSTEM_IMG" "boot:$BOOT_IMG" "bl02:$BL02_IMG"; do
    local fpath="$PKG/${f#*:}" fmb=""
    [ -f "$fpath" ] && fmb=$(fmt_mb "$(stat -c %s "$fpath" 2>/dev/null || echo 0)")
    [ $apply = 1 ] && echo "[6/9] Kopyalaniyor: ${f#*:} (${fmb} MB) - DEVAM EDIYOR (kabloyu cekmeyin)"
    run_i adb push "$fpath" "/data/stage/${f%%:*}.img" || return 1
  done
  if [ -n "$fw" ]; then
    run_i adb push "$fw/brcm" /data/stage/fw/brcm || return 1
    [ ! -f "$fw/s5p-mfc.fw" ] || run_i adb push "$fw/s5p-mfc.fw" /data/stage/fw/s5p-mfc.fw || return 1
  fi

  say "7/9 write and verify (TWRP first, secondary U-Boot last)"
  if [ $apply = 1 ]; then
    dev_progress "7/9" "p6 yaziliyor (twrp.img)"   "sh /tmp/willow-twrp.sh write /data/stage/twrp.img 6"   || return 1
    dev_progress "7/9" "p9 yaziliyor (system.img)" "sh /tmp/willow-twrp.sh write /data/stage/system.img 9" || return 1
    [ -z "$fw" ] || dev_progress "7/9" "Firmware p9'a kopyalaniyor" "sh /tmp/willow-twrp.sh fw /data/stage/fw" || return 1
    dev_progress "7/9" "p8 yedek boot yaziliyor"   "sh /tmp/willow-twrp.sh write /data/stage/boot.img 8 64" || return 1
    dev_progress "7/9" "p8 ana boot yaziliyor"     "sh /tmp/willow-twrp.sh write /data/stage/boot.img 8"    || return 1
    dev_progress "7/9" "p5 yaziliyor (bl02.img)"   "sh /tmp/willow-twrp.sh write /data/stage/bl02.img 5"   || return 1
  else
    dev_i write /data/stage/twrp.img 6 || return 1
    dev_i write /data/stage/system.img 9 || return 1
    [ -z "$fw" ] || dev_i fw /data/stage/fw || return 1
    dev_i write /data/stage/boot.img 8 64 || return 1
    dev_i write /data/stage/boot.img 8 || return 1
    dev_i write /data/stage/bl02.img 5 || return 1
  fi

  say "8/9 clean /data again"
  if [ $apply = 1 ]; then dev_progress "8/9" "/data temizleniyor" "sh /tmp/willow-twrp.sh format-data" || return 1
  else dev_i format-data || return 1; fi

  say "9/9 done"
  echo "Backup of the old partitions: $bk (keep it; ./nvx.sh restore --from-backup uses it)"
  run_i adb shell reboot || true
  if [ $apply = 1 ]; then
    show_banner "KURULUM TAMAMLANDI (9/9) - KABLOYU ARTIK CEKEBILIRSINIZ" \
      "Tablet yeniden basliyor (ilk acilis 1-2 dakika surebilir)." \
      "Yedek klasoru: $bk (guvenli bir yerde saklayin)" \
      "Gunluk: $LOG"
  fi
  echo "Optional extras (Magisk, GApps): see README.md. They are not installed by this script."
}

# ---------- system update (nvx1.1): only p9, user data kept ----------
do_update() {
  local apply=0 yes=0 fw="" bk="$PKG/backup-update-$(date +%Y%m%d-%H%M%S)"
  while [ $# -gt 0 ]; do
    case "$1" in
      --apply) apply=1; shift;;
      --yes) yes=1; shift;;
      --firmware) fw="$2"; shift 2;;
      --backup) bk="$2"; shift 2;;
      *) echo "usage: ./nvx.sh update [--apply] [--yes] [--firmware DIR] [--backup DIR]"; return 2;;
    esac
  done
  run_i() { if [ $apply = 1 ]; then echo "+ $*"; "$@"; else echo "DRYRUN: $*"; fi; }
  dev_i() { run_i adb shell "sh /tmp/willow-twrp.sh $*"; }

  say "1/7 tools and checksums"
  for t in adb fastboot sha256sum; do need "$t" || return 1; done
  (cd "$PKG" && sha256sum -c --quiet SHA256SUMS) || { die "SHA256SUMS check failed: do not continue"; return 1; }
  echo "package checksums OK"
  if [ -n "$fw" ] && ! (cd "$fw" 2>/dev/null && sha256sum -c --quiet SHA256SUMS 2>/dev/null); then
    echo "firmware folder not verified: the firmware already in the tablet's system partition is reused"; fw=""
  fi

  say "2/7 confirmation"
  echo "The system partition (p9) is replaced by $SYSTEM_IMG and boot (p8) by $BOOT_IMG."
  echo "Apps, settings and photos (/data) are KEPT. Requires nvx1 or newer installed."
  echo "If Magisk / LiteGapps are installed, reinstall Magisk after booting (menu 4 -> Magisk or Magisk app)."
  echo "A copy of the old p9 and first 16 MiB of p8 is saved first to: $bk"
  if [ $apply = 1 ] && [ $yes = 0 ]; then
    local a; read -r -p "Type yes (or evet) to continue: " a || return 1
    answer_ok "$a" || { die "cancelled"; return 1; }
  fi

  say "3/7 start TWRP from RAM (nothing written yet)"
  if [ $apply = 1 ] && [ "$(adb get-state 2>/dev/null)" = recovery ]; then
    echo "Tablet zaten TWRP (recovery) modunda; fastboot adımı atlanıyor."
    wait_twrp_ready || { die "TWRP USB kararlı değil; hiçbir şey yazılmadı."; return 1; }
  else
    if [ $apply = 1 ]; then
      [ "$(timeout 5 fastboot devices | grep -c .)" = 1 ] || { die "need exactly one tablet in fastboot mode / HATA: fastboot'ta tek bir tablet görünmeli (Adım 2)"; return 1; }
    fi
    run_i timeout 90 fastboot boot "$PKG/$BL02_RAM_IMG" || return 1
    if [ $apply = 1 ]; then
      echo "waiting for the secondary boot loader (up to 60 s)..."
      local ok=0 i
      for i in $(seq 60); do timeout 5 fastboot getvar nvj-version 2>&1 | grep -q 'BL02' && { ok=1; break; }; sleep 1; done
      [ $ok = 1 ] || { die "BL02 did not appear in 60 s; nothing was written. / HATA: BL02 60 sn'de görünmedi, tablete hiçbir şey yazılmadı."; return 1; }
    fi
    run_i timeout 90 fastboot boot "$PKG/$TWRP_IMG" || return 1
    if [ $apply = 1 ]; then
      echo "waiting for TWRP (up to 120 s)..."
      for i in $(seq 120); do [ "$(adb get-state 2>/dev/null)" = recovery ] && break; sleep 1; done
      [ "$(adb get-state 2>/dev/null)" = recovery ] || { die "TWRP did not come up in 120 s; nothing was written. / HATA: TWRP 120 sn'de açılmadı, tablete hiçbir şey yazılmadı."; return 1; }
      wait_twrp_ready || { die "TWRP USB connection dropped; nothing was written."; return 1; }
    fi
  fi
  run_i adb push "$DEV_SCRIPT" /tmp/willow-twrp.sh || return 1
  local mmc="mmcblkN"
  if [ $apply = 1 ]; then
    mmc=$(adb shell sh /tmp/willow-twrp.sh detect | tr -d '\r')
    case "$mmc" in mmcblk[01]) echo "eMMC: $mmc";; *) die "eMMC layout check failed: $mmc"; return 1;; esac
  else echo "DRYRUN: adb shell sh /tmp/willow-twrp.sh detect"; fi

  say "4/7 backup of the current system (p9, ~700 MB) and boot (p8, 16 MiB) to $bk"
  run_i mkdir -p "$bk" || return 1
  if [ $apply = 1 ]; then
    local pb; pb=$(part_bytes 9)
    if ! adb_pull_progress "4/7" "Yedek p9" "/dev/block/${mmc}p9" "$bk/p9.img" "$pb"; then
      echo "UYARI: backup pull p9 kesildi; TWRP USB beklenip 1 kez yeniden deneniyor..."
      wait_twrp_ready && adb_pull_progress "4/7" "Yedek p9" "/dev/block/${mmc}p9" "$bk/p9.img" "$pb" || return 1
    fi
    run_i adb shell "dd if=/dev/block/${mmc}p8 of=/tmp/p8-bak.img bs=1048576 count=16" || return 1
    run_i adb pull /tmp/p8-bak.img "$bk/p8.img" || return 1
    run_i adb shell "rm -f /tmp/p8-bak.img" || true
    (cd "$bk" && sha256sum p9.img p8.img > SHA256SUMS && cat SHA256SUMS)
  else
    run_i adb pull "/dev/block/${mmc}p9" "$bk/p9.img" || return 1
    run_i adb pull "/dev/block/${mmc}p8" "$bk/p8.img" || return 1
  fi

  say "5/7 staging on /data WITHOUT formatting (needs 900 MB free) and firmware"
  dev_i stage-keep 900 || { die "not enough room on /data or /data does not mount; nothing was written"; return 1; }
  if [ -n "$fw" ]; then
    run_i adb push "$fw/brcm" /data/stage/fw/brcm || return 1
    [ ! -f "$fw/s5p-mfc.fw" ] || run_i adb push "$fw/s5p-mfc.fw" /data/stage/fw/s5p-mfc.fw || return 1
  else
    dev_i fw-save /data/stage/fw || { dev_i unstage; die "no firmware in the tablet's p9 and no verified firmware folder (menu 1 -> 1); nothing was written"; return 1; }
  fi

  say "6/7 copy $SYSTEM_IMG and $BOOT_IMG to the tablet"
  run_i adb push "$PKG/$SYSTEM_IMG" /data/stage/system.img || return 1
  run_i adb push "$PKG/$BOOT_IMG" /data/stage/boot.img || return 1

  say "7/7 write p9 + p8, verify, firmware, clean up"
  if [ $apply = 1 ]; then
    dev_progress "7/7" "p9 yaziliyor (system.img)" "sh /tmp/willow-twrp.sh write /data/stage/system.img 9" || return 1
    dev_progress "7/7" "p8 yaziliyor (boot.img)" "sh /tmp/willow-twrp.sh write /data/stage/boot.img 8" || return 1
    dev_progress "7/7" "Firmware p9'a kopyalaniyor" "sh /tmp/willow-twrp.sh fw /data/stage/fw" || return 1
  else
    dev_i write /data/stage/system.img 9 || return 1
    dev_i write /data/stage/boot.img 8 || return 1
    dev_i fw /data/stage/fw || return 1
  fi
  dev_i unstage || return 1
  echo "Backup of the old p9 and p8 (16 MiB): $bk"
  echo "NOTE: If Magisk + LiteGapps were installed, reinstall Magisk after reboot (menu 4 -> Magisk or Magisk app)."
  run_i adb shell reboot || true
  if [ $apply = 1 ]; then
    show_banner "GUNCELLEME TAMAMLANDI (7/7) - KABLOYU ARTIK CEKEBILIRSINIZ" \
      "Tablet yeniden basliyor; ilk acilis uygulamalari hazirladigi icin 2-5 dakika surebilir." \
      "Veriler ve uygulamalar korundu. Magisk kuruluysa acilista Magisk'i yeniden yukleyin." \
      "Eski p9 ve p8 yedegi: $bk" \
      "Gunluk: $LOG"
  fi
}

# ---------- restore ----------

do_restore() {
  local apply=0 yes=0 mode="" src=""
  while [ $# -gt 0 ]; do
    case "$1" in
      --apply) apply=1; shift;;
      --yes) yes=1; shift;;
      --from-backup) mode=backup; src="$2"; shift 2;;
      --stock-zip) mode=stock; src="$2"; shift 2;;
      *) echo "usage: ./nvx.sh restore (--from-backup DIR | --stock-zip ZIP) [--apply]"; return 2;;
    esac
  done
  [ -n "$mode" ] || { echo "usage: ./nvx.sh restore (--from-backup DIR | --stock-zip ZIP) [--apply]"; return 2; }
  run_r() { if [ $apply = 1 ]; then echo "+ $*"; "$@"; else echo "DRYRUN: $*"; fi; }
  dev_r() { run_r adb shell "sh /tmp/willow-twrp.sh $*"; }

  say "1/5 checks"
  for t in adb fastboot sha256sum python3; do need "$t" || return 1; done
  (cd "$PKG" && sha256sum -c --quiet SHA256SUMS) || { die "package SHA256SUMS failed"; return 1; }
  local p
  if [ "$mode" = backup ]; then
    (cd "$src" && sha256sum -c --quiet SHA256SUMS) || { die "backup SHA256SUMS failed"; return 1; }
    for p in 5 6 8 9; do [ -f "$src/p$p.img" ] || { die "$src/p$p.img missing"; return 1; }; done
    echo "backup OK: $src"
  else
    [ -f "$src" ] || { die "$src missing"; return 1; }
    python3 -I -c 'import sys,zipfile; zipfile.ZipFile(sys.argv[1]).getinfo("system/build.prop")' "$src" 2>/dev/null \
      || { die "$src is not the stock update zip"; return 1; }
    echo "stock zip: $(sha256sum "$src" | cut -c1-16)"
  fi
  if [ $apply = 1 ] && [ $yes = 0 ]; then
    echo "Tablettaki TUM veriler (/data) silinecek. / ALL data on the tablet (/data) will be erased."
    local a; read -r -p "Type yes (or evet) to write the tablet: " a || return 1
    answer_ok "$a" || { die "cancelled"; return 1; }
  fi

  say "2/5 TWRP from RAM (nothing written yet)"
  if [ $apply = 1 ] && [ "$(adb get-state 2>/dev/null)" = device ]; then
    # started from Android: move to fastboot first, as the install does
    step_fastboot || { die "tablet not in fastboot; nothing was written. / HATA: Tablet fastboot'a gecmedi, hicbir sey yazilmadi."; return 1; }
  fi
  if [ "$(adb get-state 2>/dev/null)" != recovery ]; then
    if [ $apply = 0 ] || ! timeout 10 fastboot getvar nvj-version 2>&1 | grep -q BL02; then
      run_r timeout 90 fastboot boot "$PKG/$BL02_RAM_IMG" || return 1
      if [ $apply = 1 ]; then
        local ok=0 i
        for i in $(seq 60); do timeout 5 fastboot getvar nvj-version 2>&1 | grep -q BL02 && { ok=1; break; }; sleep 1; done
        [ $ok = 1 ] || { die "BL02 did not appear in 60 s; nothing was written. / HATA: İkinci U-Boot BL02 60 sn'de görünmedi, tablete hiçbir şey yazılmadı."; return 1; }
      fi
    fi
    run_r timeout 90 fastboot boot "$PKG/$TWRP_IMG" || return 1
    if [ $apply = 1 ]; then
      for i in $(seq 120); do [ "$(adb get-state 2>/dev/null)" = recovery ] && break; sleep 1; done
      [ "$(adb get-state 2>/dev/null)" = recovery ] || { die "TWRP did not come up in 120 s; nothing was written."; return 1; }
    fi
  fi
  if [ $apply = 1 ]; then
    wait_twrp_ready || { die "TWRP USB connection dropped; nothing was written."; return 1; }
  fi
  run_r adb push "$DEV_SCRIPT" /tmp/willow-twrp.sh || return 1
  local mmc="mmcblk1"
  if [ $apply = 1 ]; then
    mmc=$(adb shell sh /tmp/willow-twrp.sh detect | tr -d '\r')
    case "$mmc" in mmcblk[01]) echo "eMMC: $mmc";; *) die "eMMC layout check failed: $mmc"; return 1;; esac
  else echo "DRYRUN: adb shell sh /tmp/willow-twrp.sh detect"; fi

  say "3/5 copy to the tablet, one image at a time, and write"
  if [ "$mode" = backup ]; then
    # /tmp is only ~499 MB tmpfs while p9.img is 700 MB; stage on /data/nvx-restore
    dev_r restore-stage || return 1
    for p in 9 8 6 5; do
      run_r adb push "$src/p$p.img" /data/nvx-restore/r.img || return 1
      dev_r write /data/nvx-restore/r.img "$p" || return 1
      run_r adb shell rm -f /data/nvx-restore/r.img || return 1
    done
    run_r adb shell "rmdir /data/nvx-restore 2>/dev/null || true" || true
    # p10 still holds Android 10 data the stock 3.0 kernel cannot mount; MISC may hold a recovery
    # command: format p10 for stock and clear MISC
    if [ $apply = 1 ]; then dev_progress "3/5" "/data stok icin bicimlendiriliyor, MISC temizleniyor" "sh /tmp/willow-twrp.sh clean-after-restore" || return 1
    else echo "DRYRUN: adb shell sh /tmp/willow-twrp.sh clean-after-restore"; fi
  else
    local t; t=$(mktemp -d)
    prepare_stock_zip "$src" "$t/stock.zip" "$mmc" || { rm -rf "$t"; return 1; }
    run_r adb push "$t/stock.zip" /tmp/stock.zip || { rm -rf "$t"; return 1; }
    dev_r stock /tmp/stock.zip || { rm -rf "$t"; return 1; }
    run_r adb shell rm -f /tmp/stock.zip || true
    rm -rf "$t"
  fi

  say "4/5 reboot"
  run_r adb shell reboot || true

  say "5/5 next"
  if [ "$mode" = stock ]; then
    echo "The tablet starts stock Android 4.2.2 (setup screen). On that first start stock Android replaces"
    echo "TWRP on p6 with the stock recovery. To install this project again: enable USB debugging, adb reboot fastboot, ./nvx.sh."
  fi
}

# ---------- optional Magisk + LiteGapps ----------

# Magisk 31.1 has no root request pop-up any more: "su" from adb is refused at once
# (exit 13, "Permission denied") until Shell is granted in the Magisk app beforehand.
shell_su_ok() { [ "$(adb shell "su -c id -u" 2>/dev/null | tr -d '\r')" = 0 ]; }
wait_shell_su() {
  shell_su_ok && return 0
  echo "Root izni gerekiyor (Magisk 31 artik soru sormuyor). Tablette:"
  echo "  Magisk -> Super kullanici (Superuser) -> sagdaki + -> 'Kabuk' (Shell) -> izin ver"
  echo "Izin verilince otomatik devam eder (en fazla 5 dakika bekler)..."
  adb shell "input keyevent 224" >/dev/null 2>&1 || true
  local i; for i in $(seq 150); do shell_su_ok && { echo "OK   Shell root izni var."; return 0; }; sleep 2; done
  echo "HATA: 5 dakikada Shell root izni gelmedi." >&2; return 1
}

do_magisk() {
  local apk="${1:-}" lg=""
  [ -n "$apk" ] && [ "${apk#--}" = "$apk" ] && shift || apk=""
  while [ $# -gt 0 ]; do
    case "$1" in --litegapps) lg="$2"; shift 2;; *) echo "usage: ./nvx.sh magisk [Magisk-vXX.apk] [--litegapps ZIP]"; return 2;; esac
  done
  [ -z "$lg" ] || [ -f "$lg" ] || { die "$lg missing"; return 1; }
  [ "$(adb get-state 2>/dev/null)" = device ] || { die "tablet not in Android with USB debugging (adb devices)"; return 1; }

  local active_magisk
  active_magisk=$(adb shell 'magisk -v 2>/dev/null' | tr -d '\r' || true)
  case "$active_magisk" in
    *MAGISK*)
      echo "Magisk zaten aktif ($active_magisk); 1/4-3/4 adimlari atlaniyor." ;;
    *)
      [ -f "$apk" ] || { echo "usage: ./nvx.sh magisk Magisk-vXX.apk [--litegapps ZIP]"; return 2; }
      echo "== 1/4 Magisk app and boot.img"
      adb install -r -g "$apk" || return 1
      adb shell "pm grant com.topjohnwu.magisk android.permission.READ_EXTERNAL_STORAGE 2>/dev/null; pm grant com.topjohnwu.magisk android.permission.WRITE_EXTERNAL_STORAGE 2>/dev/null" >/dev/null 2>&1 || true
      adb shell "rm -f /sdcard/Download/magisk_patched-*.img"
      adb push "$PKG/$BOOT_IMG" /sdcard/Download/boot.img || return 1
      echo 'On the tablet: open Magisk -> next to "Magisk" tap Install -> "Select and Patch a File"'
      echo '-> Download -> boot.img -> LET'\''S GO. Waiting for "All done" (up to 10 minutes)...'
      local p="" i
      for i in $(seq 300); do
        p=$(adb shell 'ls /sdcard/Download/magisk_patched-*.img 2>/dev/null' | tr -d '\r' | tail -1)
        [ -n "$p" ] && { sleep 3; break; }
        sleep 2
      done
      [ -n "$p" ] || { die "no patched image appeared; nothing was written"; return 1; }
      local t; t=$(mktemp -d)
      adb pull "$p" "$t/magisk_patched.img" || { rm -rf "$t"; return 1; }
      if [ "$(head -c 8 "$t/magisk_patched.img")" != "ANDROID!" ]; then
        rm -rf "$t"; die "patched image looks wrong; nothing was written"; return 1
      fi

      echo "== 2/4 write p8 from TWRP"
      adb reboot recovery
      for i in $(seq 120); do [ "$(adb get-state 2>/dev/null)" = recovery ] && break; sleep 1; done
      [ "$(adb get-state 2>/dev/null)" = recovery ] || { rm -rf "$t"; die "TWRP did not come up; nothing was written"; return 1; }
      wait_twrp_ready || { rm -rf "$t"; die "TWRP USB connection dropped; nothing was written"; return 1; }
      adb push "$DEV_SCRIPT" /tmp/willow-twrp.sh || { rm -rf "$t"; return 1; }
      adb push "$t/magisk_patched.img" /tmp/m.img || { rm -rf "$t"; return 1; }
      dev_progress "2/4" "p8 Magisk boot yaziliyor" "sh /tmp/willow-twrp.sh write /tmp/m.img 8" || { rm -rf "$t"; return 1; }
      rm -rf "$t"
      adb shell reboot

      echo "== 3/4 wait for Android"
      for i in $(seq 180); do [ "$(adb get-state 2>/dev/null)" = device ] && break; sleep 1; done
      timeout 180 adb wait-for-device || true
      for i in $(seq 120); do [ "$(adb shell getprop sys.boot_completed | tr -d '\r')" = 1 ] && break; sleep 1; done
      echo "Magisk: $(adb shell 'magisk -v 2>/dev/null || echo not active' | tr -d '\r')" ;;
  esac

  echo "== 4/4 Google apps (optional)"
  if [ -n "$lg" ]; then
    adb push "$lg" /sdcard/Download/litegapps.zip || return 1
    if ! wait_shell_su || ! adb shell "su -c 'magisk --install-module /sdcard/Download/litegapps.zip'"; then
      echo "HATA: LiteGapps modulu kurulamadi (Shell root izni yok ya da modul hatasi)." >&2
      echo "litegapps.zip tablete kopyalandi (/sdcard/Download/litegapps.zip). Elle 15 sn'de kurmak icin:" >&2
      echo "  Tablette Magisk -> Moduller -> Depolamadan yukle -> Download -> litegapps.zip -> Yeniden baslat" >&2
      return 1
    fi
    adb shell rm -f /sdcard/Download/litegapps.zip
    adb shell reboot
    echo "Restarting. Then register the device: see README, Google apps."
  else echo "skipped (no --litegapps)"; fi
}

# ---------- menus ----------

step1() { local rc=0; do_firmware --out "$FW" || rc=$?; [ $rc = 3 ] || return $rc; stock_zip && do_firmware --zip "$STOCK" --out "$FW"; }
pick_magisk() { [ -n "$MAGISK" ] || MAGISK=$(pick "Magisk APK (Magisk-v*.apk)"); [ -n "$MAGISK" ] && arc_test "$MAGISK" >/dev/null; }
pick_lg()     { [ -n "$LITEGAPPS" ] || LITEGAPPS=$(pick "LiteGapps zip"); [ -n "$LITEGAPPS" ] && arc_test "$LITEGAPPS" >/dev/null; }

m_install() {
  local c
  while :; do
    cat <<'T'

KURULUM
 1  Adım 1: Firmware (Wi-Fi, Bluetooth, video): hazır ve doğrulanmışsa onu kullanır, yoksa resmî zip'ten çıkarır
 2  Adım 2: Tableti fastboot moduna al ve gör
 3  Adım 3: Kuru çalıştırma (hiçbir şey yazmaz)
 4  Adım 4: Kur (tabletteki her şey silinir, onay sorar)
 5  Hepsini sırayla
 6  Yalnız sistemi güncelle (nvx1 kuruluysa; uygulamalar ve veriler korunur, onay sorar)
 0  Geri
T
    read -r -p "Seçim: " c || return 0
    case "$c" in
      1) step1; pause;;
      2) step_fastboot; pause;;
      3) do_install --firmware "$FW"; pause;;
      4) do_install --firmware "$FW" --apply; pause;;
      5) step1 && step_fastboot && do_install --firmware "$FW" && do_install --firmware "$FW" --apply; pause;;
      6) step_fastboot && do_update --firmware "$FW" && do_update --firmware "$FW" --apply; pause;;
      0) return 0;;
    esac
  done
}

m_verify() {
  local c f
  while :; do
    cat <<'T'

DOĞRULAMA
 1  Paket dosyaları (imajlar ve betikler, SHA256SUMS ile)
 2  İndirdiğim yayın dosyasının sha256'sı (zip ya da tar.xz; yayın sayfasındakiyle karşılaştır)
 3  Bir arşivi test et (zip, apk, rar)
 4  Çıkarılan firmware (fw klasörü)
 0  Geri
T
    read -r -p "Seçim: " c || return 0
    case "$c" in
      1) (cd "$PKG" && sha256sum -c SHA256SUMS) && echo "PAKET TAM" || echo "PAKET BOZUK: yeniden indir, kurma"; pause;;
      2) f=$(pick "İndirdiğin yayın dosyası (zip ya da tar.xz)") && { sha256sum "$f" | cut -d' ' -f1; echo "Bu değer yayın sayfasındaki SHA-256 ile aynı olmalı."; }; pause;;
      3) f=$(pick "Test edilecek arşiv") && arc_test "$f"; pause;;
      4) if [ -f "$FW/SHA256SUMS" ]; then (cd "$FW" && sha256sum -c SHA256SUMS); else echo "henüz yok (Kurulum > Adım 1)"; fi; pause;;
      0) return 0;;
    esac
  done
}

m_test() {
  local c
  while :; do
    cat <<'T'

TEST
 1  Bağlantı testi (adb ve fastboot tableti görüyor mu)
 2  Kuru çalıştırma (kurulum, hiçbir şey yazmaz)
 3  RAM testi: BL02 + TWRP RAM'den açılır, eMMC bulunur, hiçbir şey yazılmaz
 0  Geri
T
    read -r -p "Seçim: " c || return 0
    case "$c" in
      1) command -v adb >/dev/null && command -v fastboot >/dev/null || echo "adb/fastboot yok: platform-tools'u kur"
         echo "adb:"; adb devices -l | sed 1d; echo "fastboot (5 sn):"; timeout 5 fastboot devices; echo "adb durumu: $(adb get-state 2>&1)"; pause;;
      2) do_install --firmware "$FW"; pause;;
      3) do_install --ram-test; pause;;
      0) return 0;;
    esac
  done
}

m_opt() {
  local c
  while :; do
    cat <<'T'

İSTEĞE BAĞLI (tablet bu projenin Android'inde, USB hata ayıklama açık)
 1  Root: Magisk
 2  Root + Google uygulamaları: Magisk + LiteGapps
 3  Google Play kaydı için GSF kimliğini göster
 0  Geri
T
    read -r -p "Seçim: " c || return 0
    case "$c" in
      1) pick_magisk && do_magisk "$MAGISK"; pause;;
      2) if adb shell 'magisk -v 2>/dev/null' | grep -q MAGISK; then
           pick_lg && do_magisk --litegapps "$LITEGAPPS"
         else
           pick_magisk && pick_lg && do_magisk "$MAGISK" --litegapps "$LITEGAPPS"
         fi; pause;;
      3) wait_shell_su && adb shell "su -c 'strings /data/data/com.google.android.gsf/databases/gservices.db | grep android_id'"
         echo "android_id'nin arkasındaki rakamları https://www.google.com/android/uncertified sayfasına yaz."
         echo "Bu numara size özeldir: ekran görüntüsünü ya da numarayı kimseyle paylaşmayın (günlükte gizlenir)."
         echo "Kayıt bitince Magisk -> Süper kullanıcı -> Kabuk (Shell) iznini geri alın."; pause;;
      0) return 0;;
    esac
  done
}

m_restore() {
  local c b
  while :; do
    cat <<'T'

GERİ DÖNÜŞ (tablet fastboot'ta ya da TWRP'de)
 1  Kurulumdan önceki yedeğe dön (backup-... klasörü)
 2  Stok Android 4.2.2'ye dön (veri silinir)
 0  Geri
T
    read -r -p "Seçim: " c || return 0
    case "$c" in
      1) b=$(pick "Yedek klasörü (backup-...)" dir) && do_restore --from-backup "$b" && do_restore --from-backup "$b" --apply; pause;;
      2) stock_zip && do_restore --stock-zip "$STOCK" && do_restore --stock-zip "$STOCK" --apply; pause;;
      0) return 0;;
    esac
  done
}

# ---------- CLI entry point ----------

if [ $# -gt 0 ]; then
  sub="$1"; shift
  case "$sub" in
    verify)
      case "${1:-}" in
        ""|--package) (cd "$PKG" && sha256sum -c SHA256SUMS) ;;
        --fw) (cd "$FW" && sha256sum -c SHA256SUMS) ;;
        --hash) sha256sum "$2" | cut -d' ' -f1 ;;
        --archive) arc_test "$2" ;;
        *) echo "usage: ./nvx.sh verify [--package | --fw | --hash FILE | --archive FILE]"; exit 2 ;;
      esac; exit $? ;;
    firmware) do_firmware "$@"; exit $? ;;
    fastboot) step_fastboot; exit $? ;;
    install)  do_install "$@"; exit $? ;;
    update)   do_update "$@"; exit $? ;;
    restore)  do_restore "$@"; exit $? ;;
    magisk)   do_magisk "$@"; exit $? ;;
    *) echo "usage: ./nvx.sh [verify | firmware | fastboot | install | update | restore | magisk]"; exit 2 ;;
  esac
fi

while :; do
  cat <<T

E-Tab 4 Android 10 Go  (paket: $PKG)
 1  Kurulum
 2  Doğrulama
 3  Test
 4  İsteğe bağlı: root ve Google uygulamaları
 5  Geri dönüş
 0  Çıkış
T
  read -r -p "Seçim: " c || exit 0
  case "$c" in
    1) m_install;; 2) m_verify;; 3) m_test;; 4) m_opt;; 5) m_restore;; 0) exit 0;;
  esac
done
