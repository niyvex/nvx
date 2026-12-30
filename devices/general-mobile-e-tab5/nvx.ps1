# nvx.ps1 - E-Tab 5 (MT6592) Android 15 kurulum yardimcisi, Windows. nvx.cmd ile acilir; parametresiz menu gelir.
#   nvx.cmd verify   [--package | --hash DOSYA | --archive DOSYA | --backup KLASOR]
#   nvx.cmd check                                     tableti TWRP'ye alir ve denetler (yazmaz)
#   nvx.cmd install  [--apply] [--yes] [--backup KLASOR | --no-backup]
#   nvx.cmd update   [--apply] [--yes] [--backup KLASOR | --no-backup]   (veriler korunur)
#   nvx.cmd twrp     [--apply] [--yes]                RECOVERY'deki TWRP'yi paketteki surumle degistirir
#   nvx.cmd ilktwrp  [--apply] [--yes]                TWRP'yi ilk kez yazar (stok 4.4.2, tablet kapali, USB); --apply yoksa yalniz okur
#            [--rom etab_5ROMyukleme.zip]               Wi-Fi/Bluetooth dosyalari tablette yoksa: indirdigin resmi EBA paketi
#   nvx.cmd magisk   [--apply] [--yes]                resmi Magisk'i indirir, BOOT'u yamalar (veriler korunur)
#   nvx.cmd gapps    [--apply] [--yes]                LiteGapps'i indirir, Magisk modulu olarak kurar (Magisk yoksa once onu)
#   nvx.cmd playid                                    Google Play kaydi icin GSF kimligi (yalniz ekranda)
#   nvx.cmd restore  (--from-backup KLASOR | --stock KLASOR) [--apply] [--yes]
#   nvx.cmd lang     tr|en                            menu dili / menu language
# --apply yoksa kuru calistirmadir: tablete hicbir sey yazilmaz, tablet yeniden baslatilmaz.
$ErrorActionPreference = "Stop"; $ProgressPreference = "SilentlyContinue"
try { [Console]::OutputEncoding = [Text.Encoding]::UTF8; [Console]::InputEncoding = [Text.Encoding]::UTF8 } catch {}
$Utf8 = New-Object Text.UTF8Encoding($false)
$Pkg = $PSScriptRoot; $Ds = "/tmp/etab5-twrp.sh"; $Yer = "/data/nvx-kurulum"
$Paket = @{ SURUM = ""; DURUM = ""; KUR_ZIP = ""; TWRP_IMG = ""; TWRP_SURUM = ""; BOOT_BOY = ""; BOOT_SHA = ""; MAGISK_AD = ""; MAGISK_URL = ""; MAGISK_SHA = ""; GAPPS_AD = ""; GAPPS_URL = ""; GAPPS_SHA = ""; DA_AD = ""; DA_URL = ""; DA_SHA = ""; PY_AD = ""; PY_URL = ""; PY_SHA = "" }
$sf = Join-Path $Pkg "surum.txt"
if (Test-Path -LiteralPath $sf) { foreach ($l in [IO.File]::ReadAllLines($sf)) { if ($l -cmatch '^([A-Z_]+)=(.*)$') { $Paket[$Matches[1]] = $Matches[2].Trim() } } }
# ---------- dil: metinler Turkce yazilir, Ingilizcesi dil-en.txt'ten gelir ({} degisken yeridir). Secim dil.txt'te kalir ----------
$DilSecim = Join-Path $Pkg "dil.txt"; $Script:Dil = "tr"; $Script:Soz = $null; $Script:Kalip = @()
if ($env:NVX_DIL) { $Script:Dil = $env:NVX_DIL } elseif (Test-Path -LiteralPath $DilSecim) { $Script:Dil = [IO.File]::ReadAllText($DilSecim).Trim() }
function DilYukle {
  if ($Script:Dil -ne "en" -or $Script:Soz) { return }; $f = Join-Path $Pkg "dil-en.txt"; if (-not (Test-Path -LiteralPath $f)) { $Script:Dil = "tr"; return }
  $Script:Soz = New-Object 'System.Collections.Generic.Dictionary[string,string]'
  $Script:Kalip = @(foreach ($l in [IO.File]::ReadAllLines($f)) {
    $x = $l.Split("`t"); if ($x.Count -ne 2) { continue }
    if ($x[0].Contains("{}")) { [pscustomobject]@{ Re = New-Object regex ('^' + (($x[0] -split '\{\}' | ForEach-Object { [regex]::Escape($_) }) -join '(.*)') + '$'); En = $x[1] } } else { $Script:Soz[$x[0]] = $x[1] }
  })
}
function CevirTek([string]$t) {
  if (-not $t) { return $t }; if ($Script:Soz.ContainsKey($t)) { return $Script:Soz[$t] }
  if ($t.StartsWith("HATA: ")) { return "ERROR: " + (CevirTek $t.Substring(6)) }; if ($t.StartsWith("== ")) { return "== " + (CevirTek $t.Substring(3)) }
  foreach ($k in $Script:Kalip) {
    $m = $k.Re.Match($t); if (-not $m.Success) { continue }
    $p = $k.En -split '\{\}'; $r = $p[0]; for ($i = 1; $i -lt $p.Count; $i++) { $r += (CevirTek $m.Groups[$i].Value) + $p[$i] }; return $r
  }
  return $t
}
function Cevir([string]$t) {
  if ($Script:Dil -ne "en" -or -not $t) { return $t }
  return (@(foreach ($l in ($t -split "`n")) { $b = $l.TrimStart(' '); (' ' * ($l.Length - $b.Length)) + (CevirTek $b) }) -join "`n")
}
function DilSec([string]$d) { $Script:Dil = $d; try { [IO.File]::WriteAllText($DilSecim, "$d`n", $Utf8) } catch {}; DilYukle }
DilYukle
$Script:Sistem = ""; $Script:CanliBoy = 0;
if (-not $env:NVX_LOG) {
  [IO.Directory]::CreateDirectory((Join-Path $Pkg "logs")) | Out-Null
  $env:NVX_LOG = Join-Path (Join-Path $Pkg "logs") ("etab5-" + (Get-Date -Format "yyyyMMdd-HHmmss") + ".log")
}
if ($Pkg.Length -gt 180) { Write-Host (Cevir "UYARI: klasör yolu çok uzun. Paketi C:\etab5 gibi kısa bir klasöre çıkar.") }
if (-not (Get-Command adb -ErrorAction SilentlyContinue)) {
  foreach ($c in @("C:\platform-tools", (Join-Path $Pkg "platform-tools"))) {
    if (Test-Path -LiteralPath (Join-Path $c "adb.exe")) { $env:Path = "$c;$env:Path"; break }
  }
}

# ---------- gunluk (seri no, MAC, GSF kimligi ve kullanici klasoru gizlenir) ----------
function Maske([string]$t) {
  foreach ($h in @($env:USERPROFILE, $env:HOME)) { if ($h) { $t = $t.Replace($h, "~") } }
  $t = [regex]::Replace($t, '(android_id\D{0,3})\d{6,}', '$1<gsf>', 'IgnoreCase, CultureInvariant')
  $t = [regex]::Replace($t, '(?<![0-9A-Fa-f:])(?:[0-9A-Fa-f]{2}:){5}[0-9A-Fa-f]{2}(?![0-9A-Fa-f:])', '<mac>')
  return [regex]::Replace($t, '(?<![0-9A-Za-z-])(?=[A-Z]*[0-9])[A-Z0-9]{12,}(?![0-9A-Za-z-])', '<seri>')
}
function CanliSil { if ($Script:CanliBoy -gt 0) { try { [Console]::Write("`r" + (" " * $Script:CanliBoy) + "`r") } catch {} }; $Script:CanliBoy = 0 }
function Canli([string]$t) {
  if ([Console]::IsOutputRedirected) { return }; $t = Cevir $t
  $w = 100; try { if ([Console]::WindowWidth -gt 20) { $w = [Console]::WindowWidth - 1 } } catch {}
  if ($t.Length -gt $w) { $t = $t.Substring(0, $w) }
  try { [Console]::Write("`r" + $t.PadRight($Script:CanliBoy)) } catch {}; $Script:CanliBoy = [Math]::Max($t.Length, $Script:CanliBoy)
}
function Yaz([string]$t) {
  CanliSil; $t = Cevir $t; Write-Host $t
  try { [IO.File]::AppendAllText($env:NVX_LOG, ("[" + (Get-Date -Format "HH:mm:ss") + "] " + (Maske $t) + "`r`n"), $Utf8) } catch {}
}
function Hata([string]$t) { Yaz "HATA: $t"; return $false }
function Baslik([string]$t) { Yaz ""; Yaz "== $t" }
function Cerceve([string[]]$satir) {
  CanliSil; $b = "=" * 64; Yaz ""; Yaz $b
  foreach ($l in $satir) { Yaz "  $l" }
  Yaz $b
}

# ---------- ortak ----------
function Sor([string]$t) {
  $v = $null; $t = Cevir $t
  if ([Console]::IsInputRedirected) { Write-Host -NoNewline "${t}: "; $v = [Console]::In.ReadLine() } else { $v = Read-Host $t }
  return $v
}
function Bekle { if (-not [Console]::IsInputRedirected) { Read-Host (Cevir "Devam için Enter...") | Out-Null } }
function Onay([bool]$yes) {
  if ($yes) { return $true }
  $a = Sor "Devam etmek için evet yaz"
  if ($a -and @("evet", "e", "yes", "y") -contains $a.Trim().ToLowerInvariant()) { return $true }
  return (Hata "vazgeçildi, tablete hiçbir şey yazılmadı")
}
function MB([long]$b) { return [long][Math]::Round($b / 1048576.0) }
function Sure($sw) { return ("{0:D2}:{1:D2}" -f [int][Math]::Floor($sw.Elapsed.TotalMinutes), $sw.Elapsed.Seconds) }
function Ozet([string]$f) {
  # Get-FileHash yerine .NET: PowerShell 7 penceresinden acilan 5.1'de modul yuklenmeyebiliyor
  $h = [Security.Cryptography.SHA256]::Create(); $s = [IO.File]::Open($f, [IO.FileMode]::Open, [IO.FileAccess]::Read, [IO.FileShare]::ReadWrite)
  try { return ([BitConverter]::ToString($h.ComputeHash($s)) -replace '-', '').ToLowerInvariant() } finally { $s.Dispose(); $h.Dispose() }
}
function Boyut([string]$f) {
  # acik dosyanin gercek boyu; dizin bilgisi NTFS'te gec guncellenir
  try { $s = [IO.File]::Open($f, [IO.FileMode]::Open, [IO.FileAccess]::Read, [IO.FileShare]::ReadWrite); try { return $s.Length } finally { $s.Dispose() } } catch { return 0L }
}
function TamYol([string]$p) { return $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($p) }
function Toplamlar([string]$k) {
  $r = @{}; $f = Join-Path $k "SHA256SUMS"
  if (Test-Path -LiteralPath $f) { foreach ($l in [IO.File]::ReadAllLines($f)) { if ($l -match '^([0-9a-f]{64})\s+\*?(.+)$') { $r[$Matches[2].Trim()] = $Matches[1] } } }
  return $r
}
function ToplamDenetle([string]$k) {
  $t = Toplamlar $k; if ($t.Count -eq 0) { return (Hata "SHA256SUMS yok: $k") }
  $iyi = $true
  foreach ($n in ($t.Keys | Sort-Object)) {
    $f = Join-Path $k ($n.Replace('/', [string][IO.Path]::DirectorySeparatorChar))
    if (-not (Test-Path -LiteralPath $f) -or (Ozet $f) -ne $t[$n]) { Yaz "BOZUK $n"; $iyi = $false }
  }
  return $iyi
}
function PaketDenetle {
  if ($Paket.KUR_ZIP -and (Test-Path -LiteralPath (Join-Path $Pkg $Paket.KUR_ZIP)) -and (ToplamDenetle $Pkg)) { Yaz "Paket sağlam ($($Paket.SURUM))."; return $true }
  return (Hata "paket eksik ya da bozuk; yeniden indir, kurma")
}
# Get-Command adb asagidaki Adb islevini bulur (buyuk/kucuk harf ayrimi yok); programin yolu yalniz AdbYolu ile alinir
function AdbYolu { return (Get-Command adb -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1).Source }
function Gerek { if (AdbYolu) { return $true }; return (Hata "adb bulunamadı. platform-tools'u https://developer.android.com/tools/releases/platform-tools adresinden indirip C:\platform-tools klasörüne aç.") }
function ArsivTest([string]$f) {
  Add-Type -AssemblyName System.IO.Compression.FileSystem
  try { $z = [IO.Compression.ZipFile]::OpenRead($f); try { foreach ($e in $z.Entries) { $s = $e.Open(); $s.CopyTo([IO.Stream]::Null); $s.Close() } } finally { $z.Dispose() }; Yaz "SAĞLAM $([IO.Path]::GetFileName($f))"; return $true }
  catch { Yaz "BOZUK $([IO.Path]::GetFileName($f))"; return $false }
}

# ---------- adb ----------
function Tirnak([string]$a) {
  if ($a -ne "" -and $a -notmatch '[\s"]') { return $a }
  $e = [regex]::Replace($a, '(\\*)"', '$1$1\"'); return '"' + [regex]::Replace($e, '(\\+)$', '$1$1') + '"'
}
function SunucuBaslat {
  # sunucu, cikisi yonlendirilmis bir adb'den dogarsa o cagri hic bitmez; once ayri baslatilir
  if (Get-Process -Name adb -ErrorAction SilentlyContinue) { return }
  try { $p = Start-Process -FilePath (AdbYolu) -ArgumentList "start-server" -WindowStyle Hidden -PassThru; if (-not $p.WaitForExit(15000)) { $p.Kill() } } catch {}
}
function AdbBaslat([string[]]$a) {
  $i = New-Object System.Diagnostics.ProcessStartInfo; $i.FileName = "adb"; $i.Arguments = (@($a) | ForEach-Object { Tirnak $_ }) -join ' '
  $i.UseShellExecute = $false; $i.RedirectStandardOutput = $true; $i.RedirectStandardError = $true; $i.RedirectStandardInput = $true
  $i.StandardOutputEncoding = [Text.Encoding]::UTF8; $i.StandardErrorEncoding = [Text.Encoding]::UTF8
  $p = [System.Diagnostics.Process]::Start($i); $p.StandardInput.Close()
  return [pscustomobject]@{ P = $p; O = $p.StandardOutput.ReadToEndAsync(); E = $p.StandardError.ReadToEndAsync() }
}
function Adb([int]$sn, [string[]]$a) {
  SunucuBaslat; $c = AdbBaslat $a
  if (-not $c.P.WaitForExit($sn * 1000)) { try { $c.P.Kill() } catch {}; return [pscustomobject]@{ Kod = 124; Metin = "" } }
  $c.P.WaitForExit(); return [pscustomobject]@{ Kod = $c.P.ExitCode; Metin = ($c.O.Result + $c.E.Result).Replace("`r", "").Trim() }
}
function Durum {
  $l = @((Adb 15 @("devices")).Metin -split "`n" | Where-Object { $_.Trim() -and $_ -notmatch '^(List of|\*)' })
  if ($env:ANDROID_SERIAL) { $l = @($l | Where-Object { $_.Contains($env:ANDROID_SERIAL) }) }
  if ($l.Count -eq 0) { return "yok" }; if ($l.Count -gt 1) { return "cok" }; if ($l[0] -match 'no permissions') { return "izin" }
  return ($l[0].Trim() -split '\s+')[-1]
}
function Ozellik([string]$n) { $r = Adb 10 @("shell", "getprop $n"); if ($r.Kod -eq 0) { return $r.Metin }; return "" }
function Tablet([string]$k, [int]$sn = 60) { return (Adb $sn @("shell", "sh $Ds $k")).Metin }
function Ipucu([string]$d) {
  switch ($d) {
    "yok" { Yaz "Tablet görünmüyor. Kabloyu ve portu dene. TWRP'yi tuşla aç: tablet kapalıyken Ses Açma basılı + Güç."; Yaz "Aygıt Yöneticisi'nde sarı ünlemli bir aygıt varsa sürücü eksik: README, 'Windows sürücüsü'." }
    "cok" { Yaz "Birden fazla cihaz bağlı. Yalnız E-Tab 5'i takılı bırak." }
    "unauthorized" { Yaz "Tabletin ekranındaki USB hata ayıklama izin sorusunu onayla." }
    "offline" { Yaz "Bağlantı takıldı, yeniden kuruluyor." }
  }
}
function BekleDurum([string]$ist, [int]$sn, [string]$dur = "") {
  # $dur durumu gorulurse hemen $false doner
  $sw = [Diagnostics.Stopwatch]::StartNew(); $son = ""; $yenile = 40
  while ($sw.Elapsed.TotalSeconds -lt $sn) {
    $d = Durum; if ($d -eq $ist) { CanliSil; return $true }; if ($dur -and $d -eq $dur) { break }
    if ($d -ne $son) { $son = $d; if ($d -ne "yok") { Ipucu $d } }
    if (($d -eq "yok" -or $d -eq "offline") -and $sw.Elapsed.TotalSeconds -ge $yenile) { $yenile = $sw.Elapsed.TotalSeconds + 40; Adb 10 @("kill-server") | Out-Null; SunucuBaslat }
    Canli "Bekleniyor: $ist ($(Sure $sw))"; Start-Sleep -Seconds 1
  }
  CanliSil; return $false
}
function TwrpHazir {
  Yaz "TWRP USB bağlantısının oturması bekleniyor (en çok 25 sn)..."
  for ($i = 0; $i -lt 25; $i++) { if ((Ozellik "sys.usb.state") -match 'mtp') { break }; Start-Sleep -Seconds 1 }
  Start-Sleep -Seconds 2; if (BekleDurum "recovery" 30) { return $true }; return (Hata "TWRP bağlantısı kararlı değil")
}
function TwrpAc {
  # tableti TWRP'ye yeniden baslatir; Guc tusuyla Android'e acilirsa bir kez daha gonderir
  foreach ($n in 1, 2) {
    $o = Durum; Adb 20 @("reboot", "recovery") | Out-Null; for ($i = 0; $i -lt 20; $i++) { if ((Durum) -ne $o) { break }; Start-Sleep -Seconds 1 }
    if (BekleDurum "recovery" 150 "device") { return $true }
    if ($n -eq 2 -or (Durum) -ne "device") { return $false }
    Yaz "Tablet TWRP yerine Android'e açıldı (Güç tuşuna basılmış olabilir). Yeniden TWRP'ye alınıyor, tablete dokunma."
  }
}
function TwrpAl {
  $d = Durum
  if ($d -eq "offline" -or $d -eq "unauthorized" -or $d -eq "authorizing") { Ipucu $d; BekleDurum "device" 90 | Out-Null; $d = Durum }
  if ($d -eq "recovery") { Yaz "Tablet zaten kurtarma modunda." }
  elseif ($d -eq "device") {
    $m = Ozellik "ro.product.device"; if ($m.ToLowerInvariant() -ne "etab5") { return (Hata "bağlı cihaz E-Tab 5 değil ($m)") }
    Yaz "Tablet Android $(Ozellik 'ro.build.version.release') ile açık ($(Ozellik 'ro.build.display.id')). TWRP'ye geçiliyor, yaklaşık 20-30 saniye."
    Yaz "Kurtarma (TWRP) ekranı ve ekranın kararması bu işte normaldir. İş bitene kadar Güç tuşuna basma, tablete dokunma; tablet sonunda kendisi yeniden başlar."
    if (-not (TwrpAc)) { return (Hata "TWRP açılmadı, tablete hiçbir şey yazılmadı. Tableti kapat, Ses Açma basılı + Güç ile TWRP'yi elle aç, sonra yeniden dene. TWRP hiç kurulmadıysa menüden 6 > 8'i seç.") }
  }
  elseif ($d -eq "sideload") { return (Hata "tablet sideload bekliyor; TWRP ekranında iptal edip yeniden dene") }
  elseif ($d -eq "cok") { Ipucu $d; return $false }
  else { Ipucu $d; Yaz "Tablet bekleniyor (en çok 3 dakika)..."; if (-not (BekleDurum "recovery" 180 "device")) { if ((Durum) -eq "device") { return (TwrpAl) }; return (Hata "TWRP görünmedi, tablete hiçbir şey yazılmadı") } }
  $m = Ozellik "ro.product.device"; $k = Ozellik "ro.twrp.version"
  if ($m -ne "etab5" -or -not $k.StartsWith("3.7.1_12-nvx")) { return (Hata "kurtarma modu bu projenin E-Tab 5 TWRP'si değil (cihaz: $m, sürüm: $k). Başka TWRP ile kurulmaz.") }
  if (-not (TwrpHazir)) { return $false }
  if ((Adb 30 @("push", (Join-Path (Join-Path $Pkg "device") "etab5-twrp.sh"), $Ds)).Kod -ne 0) { return (Hata "yardımcı betik kopyalanamadı") }
  $k = Tablet "kontrol"; Yaz $k
  if ($k -cmatch 'HATA') { return $false }; if ($k -cnotmatch 'VERI_MB=') { return (Hata "tablet denetimi yarım kaldı") }
  $Script:Sistem = [regex]::Match($k, '(?m)^SISTEM=(\w*)').Groups[1].Value; $Script:Kurulu = [regex]::Match($k, '(?m)^KURULU=(\w*)').Groups[1].Value; $Script:Surumu = [regex]::Match($k, '(?m)^SURUMU=([\w.]*)').Groups[1].Value; $Script:Magisk = [regex]::Match($k, '(?m)^MAGISK=(\w*)').Groups[1].Value; $pil = [regex]::Match($k, '(?m)^PIL=(\d*)').Groups[1].Value
  if ($k -notmatch '(?m)^LK=bilinen') { return (Hata "önyükleyici (lk) sınanan sürüm değil (öğretmen modeli ya da başka ROM olabilir). Yeni Android'in açılacağı bilinmiyor, bu yüzden duruldu. Hiçbir şey yazılmadı.") }
  if (-not $pil) { Yaz "UYARI: pil düzeyi okunamadı; en az %40 olduğundan emin ol." }
  elseif ([int]$pil -lt 40) { return (Hata "pil %$pil. En az %40 olsun: tableti kapatıp duvar şarjında doldur (USB, ekran açıkken pili beslemeye yetmiyor).") }
  Yaz "Tablet uygun: TWRP, bölüm düzeni ve önyükleyici doğru."; return $true
}

# ---------- tabletteki isler ----------
function Aktar([string]$e, [long]$top, [string]$yerel, [string]$uzak, [string[]]$a) {
  # $yerel: cekilen dosya (boyu bilgisayarda okunur); $uzak: gonderilen dosya (boyu tablette okunur)
  Yaz "$e ($(MB $top) MB), kabloyu çekme"; SunucuBaslat; $sw = [Diagnostics.Stopwatch]::StartNew(); $c = AdbBaslat $a; $n = 0
  while (-not $c.P.WaitForExit(2000)) {
    $b = 0L; if ($yerel) { $b = Boyut $yerel } else { $r = Adb 5 @("shell", "stat -c %s $uzak"); if ($r.Metin -match '^\d+$') { $b = [long]$r.Metin } }
    $y = [int][Math]::Min(100, [Math]::Floor($b * 100.0 / $top)); Canli "$e | $(MB $b) / $(MB $top) MB (%$y) | $(Sure $sw) | kabloyu çekme"
    if ([Math]::Floor($y / 25) -gt $n) { $n = [Math]::Floor($y / 25); Yaz "${e}: %$y ($(Sure $sw))" }
  }
  $c.P.WaitForExit()
  if ($c.P.ExitCode -eq 0) { Yaz "TAMAM $e ($(Sure $sw))"; return $true }
  Yaz ($c.O.Result + $c.E.Result).Trim(); return (Hata $e)
}
function Gonder([string]$e, [string]$f, [string]$h) { return (Aktar $e (Get-Item -LiteralPath $f).Length "" $h @("push", $f, $h)) }
function IsYap([string]$e, [string]$k) {
  # isi tablette arka planda baslatir, gunlugunu izler. Kablo oynasa da is surer.
  Yaz "$e, kabloyu çekme"; $o = Tablet "basla $k"; if ($o -notmatch 'BASLADI') { return (Hata "$e başlatılamadı: $o") }
  $sw = [Diagnostics.Stopwatch]::StartNew(); $son = 0.0; $n = 0; $dn = 0; $rc = ""; $kop = -1.0; $uy = $false
  while ($rc -eq "") {
    Start-Sleep -Seconds 2; $o = Tablet "oku $n" 20
    if ($o -notmatch '(?m)^SAY \d') {
      if ($o -match 'is gunlugu yok') { return (Hata "${e}: tablet iş bitmeden yeniden başlamış") }
      if ((Durum) -eq "device") { return (Hata "${e}: tablet iş bitmeden yeniden başlamış ve Android'e açılmış") }
      if ($kop -lt 0) { $kop = $sw.Elapsed.TotalSeconds; Yaz "Bağlantı koptu, iş tablette sürüyor. Kabloya dokunma, yeniden bağlanılıyor..." }
      if ($sw.Elapsed.TotalSeconds - $kop -ge 300) { return (Hata "${e}: 5 dakikadır bağlantı yok. Tableti KAPATMA; kabloyu çıkarıp tak ve yeniden dene.") }
      BekleDurum "recovery" 45 "device" | Out-Null; continue
    }
    $kop = -1.0
    foreach ($l in ($o -split "`n")) {
      if ($l -match '^SAY (\d+)$') { if ([int]$Matches[1] -ne $n) { $n = [int]$Matches[1]; $son = $sw.Elapsed.TotalSeconds; $uy = $false } }
      elseif ($l -match '^NVX_RC=(\d+)$') { $rc = $Matches[1] }
      elseif ($l -match '^PROGRESS (\d+) (\d+)$') {
        $c = [long]$Matches[1]; $t = [long]$Matches[2]; $y = [int][Math]::Floor($c * 100.0 / $t); Canli "$e | $(MB $c) / $(MB $t) MB (%$y) | $(Sure $sw) | kabloyu çekme"
        if ([Math]::Floor($y / 10) -gt $dn) { $dn = [Math]::Floor($y / 10); Yaz "${e}: %$y ($(Sure $sw))" }
      }
      elseif ($l -match '^SYNC ') { Yaz "${e}: diske işleniyor ve geri okunuyor..." }
      elseif ($l.Trim()) { Yaz "  $l" }
    }
    if (-not $uy -and $sw.Elapsed.TotalSeconds - $son -ge 900) { $uy = $true; Yaz "UYARI: 15 dakikadır ilerleme yok. Kabloyu ÇEKME, pencereyi KAPATMA. Tabletin ekranında soru varsa (Keep Read Only gibi) yanıtla. Günlük: $env:NVX_LOG" }
  }
  if ($rc -ne "0") { return (Hata "$e (çıkış kodu $rc)") }
  Yaz "TAMAM $e ($(Sure $sw))"; return $true
}
function SonSatir([string]$t) { return @($t -split "`n")[-1].Trim() }
function Yedekle([string]$b, [string]$tur = "") {
  [IO.Directory]::CreateDirectory($b) | Out-Null
  $bos = (New-Object IO.DriveInfo ([IO.Path]::GetPathRoot($b))).AvailableFreeSpace; if ((MB $bos) -lt 1800) { return (Hata "bilgisayarda $(MB $bos) MB boş yer var, 1800 MB gerekli ($b)") }
  $s = SonSatir (Tablet "ilk80" 120); $f = Join-Path $b "ilk80MB.bin"
  if (-not (Aktar "Yedek: diskin başı" 83886080 $f "" @("pull", "/tmp/ilk80.img", $f))) { return $false }
  Adb 10 @("shell", "rm -f /tmp/ilk80.img") | Out-Null; if ((Ozet $f) -ne $s) { return (Hata "yedek tabletle aynı değil (ilk 80 MB)") }
  $satir = @("$s  ilk80MB.bin")
  foreach ($x in @(@(8, 10485760), @(9, 10485760), @(5, 1073741824), @(6, 536870912))) {
    $p = $x[0]; $f = Join-Path $b "p$p.img"; $s = SonSatir (Tablet "ozet $p" 300); $a = @("pull", "/dev/block/mmcblk0p$p", $f)
    if (-not (Aktar "Yedek: p$p" $x[1] $f "" $a)) { Yaz "Yeniden deneniyor..."; if (-not (BekleDurum "recovery" 60) -or -not (Aktar "Yedek: p$p" $x[1] $f "" $a)) { return $false } }
    if ((Ozet $f) -ne $s) { return (Hata "yedek tabletle aynı değil (p$p)") }
    $satir += "$s  p$p.img"
  }
  if ($tur) { $tf = Join-Path $b "tur.txt"; [IO.File]::WriteAllText($tf, "$tur`n", $Utf8); $satir += "$(Ozet $tf)  tur.txt" }
  [IO.File]::WriteAllText((Join-Path $b "SHA256SUMS"), (($satir -join "`n") + "`n"), $Utf8)
  Yaz "Yedek tabletle birebir aynı: $b"
  Yaz "UYARI: ilk80MB.bin bu tabletin seri numarasını ve Wi-Fi ayarını içerir. Kimseyle paylaşma, başka tablete yazma."; return $true
}
function Ayikla([string[]]$a) {
  $r = @{ Uygula = $false; Evet = $false; Yedek = (Join-Path $Pkg ("yedek-" + (Get-Date -Format "yyyyMMdd-HHmmss"))); Kip = ""; Kaynak = ""; Rom = ""; Magisksiz = $false }
  for ($i = 0; $i -lt $a.Count; $i++) {
    if (@("--backup", "--from-backup", "--stock", "--rom") -contains $a[$i] -and $i + 1 -ge $a.Count) { Yaz "HATA: $($a[$i]) klasör ister"; return $null }
    switch ($a[$i]) {
      "--apply" { $r.Uygula = $true } "--yes" { $r.Evet = $true } "--no-backup" { $r.Yedek = "" } "--no-magisk" { $r.Magisksiz = $true }
      "--backup" { $i++; $r.Yedek = TamYol $a[$i] } "--rom" { $i++; $r.Rom = TamYol $a[$i] } "--from-backup" { $i++; $r.Kip = "yedek"; $r.Kaynak = TamYol $a[$i] } "--stock" { $i++; $r.Kip = "stok"; $r.Kaynak = TamYol $a[$i] }
      default { Yaz "HATA: bilinmeyen seçenek: $($a[$i])"; return $null }
    }
  }
  return $r
}
function Kuru([string[]]$l) { Yaz "KURU ÇALIŞTIRMA: tablete dokunulmadı. Yapılacaklar:"; foreach ($x in $l) { Yaz "  $x" }; return $true }
function YenidenBaslat { if ((Adb 20 @("reboot")).Kod -ne 0) { Yaz "Tablet yeniden başlatılamadı; TWRP'de Reboot > System'e dokun." } }

# ---------- kurulum ve guncelleme ----------
function TwrpYaz {
  $im = $Paket.TWRP_IMG
  if (-not (Gonder "TWRP kopyalanıyor" (Join-Path $Pkg $im) "/tmp/twrp.img") -or -not (IsYap "TWRP yazılıyor" "yaz-twrp /tmp/twrp.img $((Toplamlar $Pkg)[$im])")) { return (Hata "TWRP yazılamadı. Tableti KAPATMA; çalışan TWRP bellekte, yeniden dene.") }
  return $true
}
function SurumNo([string]$v) { $m = [regex]::Match($v, 'nvx(\d+)(?:\.(\d+))?'); $k = 0; if ($m.Groups[2].Value) { $k = [int]$m.Groups[2].Value }; if ($m.Value -match '^nvx1\.[1-7]$') { return 99990 + $k }; return ([int]$m.Groups[1].Value * 100000 + $k) }
function TwrpYukselt {
  # tabletteki TWRP eskiyse paketteki yazilir ve acilir (eski surum, Android kuruluyken /data'yi yanlis turde bicimliyordu)
  $yeni = $Paket.TWRP_SURUM; $v = Ozellik "ro.twrp.version"; if ($v -eq $yeni) { return $true }
  if ((SurumNo $v) -gt (SurumNo $yeni)) { Yaz "Tabletteki TWRP ($v) paketteki sürümden yeni, değiştirilmedi."; return $true }
  Yaz "TWRP yükseltiliyor: $v yerine $yeni"; if (-not (TwrpYaz)) { return $false }
  if (-not (TwrpAc)) { return (Hata "yeni TWRP açılmadı. Android'e ve verilere dokunulmadı. Tableti kapat, Ses Açma basılı + Güç ile TWRP'yi aç ve yeniden dene.") }
  if (-not (TwrpAl)) { return $false }; $v = Ozellik "ro.twrp.version"
  if ($v -ne $yeni) { return (Hata "TWRP hâlâ eski sürüm ($v). Android'e ve verilere dokunulmadı.") }; return $true
}
# Wi-Fi/Bluetooth dosyalari kapali ve MediaTek'e ait: paylasilan pakette yoktur (firmware.txt yalniz ad, boy, ozet ve yer tutar)
$FwTarif = Join-Path $Pkg "firmware.txt"; $FwKlasor = Join-Path (Join-Path $Pkg "indirilen") "firmware"
function FwListe { foreach ($l in [IO.File]::ReadAllLines($FwTarif)) { $x = $l.Trim() -split ' '; if ($x.Count -eq 5 -and $x[0] -ne "vendor") { [pscustomobject]@{ Ad = $x[0]; Boy = [int]$x[1]; Sha = $x[2]; Eba = [long]$x[4] } } } }
function FwTam { foreach ($f in (FwListe)) { $y = Join-Path $FwKlasor $f.Ad; if (-not (Test-Path -LiteralPath $y) -or (Ozet $y) -ne $f.Sha) { return $false } }; return $true }
function FwAyikla([string]$rom) {
  # yalniz gereken baytlar cikarilir, paketin kalani acilmaz
  $l = @(FwListe | Sort-Object Eba); Yaz "Paket açılıyor (yalnız Wi-Fi/Bluetooth dosyaları alınır)"
  Add-Type -AssemblyName System.IO.Compression; Add-Type -AssemblyName System.IO.Compression.FileSystem
  try {
    $z = [IO.Compression.ZipFile]::OpenRead($rom)
    try {
      $e = @($z.Entries | Where-Object { $_.FullName.Replace("\", "/") -like "*/ROM/system.img" })[0]; $s = $e.Open(); $t = New-Object byte[] 1048576; [long]$yer = 0
      try {
        foreach ($f in $l) {
          while ($yer -lt $f.Eba) { $n = $s.Read($t, 0, [int][Math]::Min([long]$t.Length, $f.Eba - $yer)); if ($n -le 0) { throw "paket kısa" }; $yer += $n }
          $b = New-Object byte[] $f.Boy; $k = 0; while ($k -lt $f.Boy) { $n = $s.Read($b, $k, $f.Boy - $k); if ($n -le 0) { throw "paket kısa" }; $k += $n }; $yer += $f.Boy
          [IO.File]::WriteAllBytes((Join-Path $FwKlasor $f.Ad), $b)
        }
      } finally { $s.Dispose() }
    } finally { $z.Dispose() }
  } catch { return (Hata "paket açılamadı: $($_.Exception.Message)") }
  if (-not (FwTam)) { return (Hata "paketten çıkan dosyaların SHA-256'sı tutmadı") }; return $true
}
function FirmwareHazirla([string]$rom, [bool]$evet) {
  # sirayla: daha once alinmis, tabletin kendisi, resmi EBA paketi
  if (-not (Test-Path -LiteralPath $FwTarif)) { return $true }; [IO.Directory]::CreateDirectory($FwKlasor) | Out-Null
  if (FwTam) { Yaz "Wi-Fi/Bluetooth dosyaları hazır."; return $true }
  if (-not $rom) {
    if ((Adb 60 @("push", $FwTarif, "/tmp/firmware.txt")).Kod -ne 0) { return (Hata "tablete dosya kopyalanamadı") }
    $r = Tablet "firmware-al /tmp/firmware.txt"; Yaz "  $r"
    if ($r -cmatch 'DOGRU') {
      foreach ($f in (FwListe)) { Adb 60 @("pull", "/tmp/nvx-fw/$($f.Ad)", (Join-Path $FwKlasor $f.Ad)) | Out-Null }
      if (FwTam) { Yaz "Wi-Fi/Bluetooth dosyaları tabletin kendisinden alındı."; return $true }; Yaz "Dosyalar tabletten alınamadı."
    }
    Yaz "Wi-Fi ve Bluetooth için resmî EBA paketi (Android 4.4.2 öğretmen sürümü, 615 MB) gerekiyor: $($Paket.EBA_URL)"
    $a = ""; if (-not $evet) { $a = Sor "İndirmek için Enter, indirdiysen dosyanın tam yolunu yaz, vazgeçmek için h" }
    if ($null -eq $a -or $a.Trim() -eq "h") { return (Hata "Wi-Fi/Bluetooth dosyaları olmadan kurulum başlatılmadı") }
    if ($a.Trim()) { $rom = TamYol $a.Trim().Trim('"') }
  }
  if ($rom) { if (-not (Test-Path -LiteralPath $rom -PathType Leaf) -or (Ozet $rom) -ne $Paket.EBA_SHA) { return (Hata "bu dosya beklenen EBA paketi değil ya da eksik inmiş: $rom") } }
  else { if (-not (Indir $Paket.EBA_AD $Paket.EBA_URL $Paket.EBA_SHA)) { return $false }; $rom = Join-Path (Join-Path $Pkg "indirilen") $Paket.EBA_AD }
  if (-not (FwAyikla $rom)) { return $false }; Yaz "Wi-Fi/Bluetooth dosyaları EBA paketinden alındı."; return $true
}
function FirmwareKoy {
  if (-not (Test-Path -LiteralPath $FwTarif)) { return $true }
  Adb 15 @("shell", "mkdir -p /tmp/nvx-fw") | Out-Null
  if ((Adb 60 @("push", $FwTarif, "/tmp/firmware.txt")).Kod -ne 0) { return $false }
  foreach ($f in (FwListe)) { if ((Adb 60 @("push", (Join-Path $FwKlasor $f.Ad), "/tmp/nvx-fw/$($f.Ad)")).Kod -ne 0) { return $false } }
  return (IsYap "Wi-Fi/Bluetooth dosyaları yerine konuyor" "firmware /tmp/firmware.txt")
}
function SurumEski([string]$a, [string]$b) { $r = '^nvx\d+(\.\d+)?$'; return ($a -match $r -and $b -match $r -and (SurumNo $a) -lt (SurumNo $b)) }
function MagiskHazirla([string]$z) {
  # yeni BOOT yazimdan once /tmp'de yamalanir; yama tutmazsa tablet degismemis olur
  if ($Script:Magisk -eq "yok") { return $true }; $e = "Yeni BOOT'a Magisk işleniyor (henüz yazılmaz)"
  if ($Script:Magisk -eq "tam") { return (IsYap $e "magisk-hazirla $Yer/kur.zip $z") }
  if (-not (Gonder "Magisk kopyalanıyor" (Join-Path (Join-Path $Pkg "indirilen") $Paket.MAGISK_AD) "/tmp/magisk.apk")) { return $false }
  return (IsYap $e "magisk-hazirla $Yer/kur.zip $z /tmp/magisk.apk $($Paket.MAGISK_SHA)")
}
function SistemYaz([string]$z) {
  # yeniden baslatmadan once hepsi tamamlanir
  if (-not (IsYap "Android kuruluyor" "kur $Yer/kur.zip $z") -or -not (FirmwareKoy)) { return $false }
  if ($Script:Magisk -eq "yok") { return $true }; return (IsYap "Magisk'li BOOT yazılıyor" "magisk-koy")
}
function EskiyiYaz([string]$b) {
  # system, vendor, BOOT; /data'ya dokunmaz
  if (-not $b) { return (Hata "yedek alınmamıştı (--no-backup)") }
  if ((-not (BekleDurum "recovery" 120 "device") -and (Durum) -ne "device") -or -not (TwrpAl)) { return (Hata "eski sistem geri yazılamadı: tablete ulaşılamadı") }
  Yaz (Tablet "topla"); $h = Tablet "hazirla 1100"; if ($h -notmatch 'DOGRU') { return (Hata "eski sistem geri yazılamadı: $h") }
  foreach ($p in 5, 6, 8) { if (-not (YazTek (Join-Path $b "p$p.img") $p)) { return $false } }; Yaz (Tablet "topla"); return $true
}
function GuncelleDogrula([string]$b) {
  # yeni sistem acildi mi; adb kapaliysa bilinemez
  $en = 300; if ($env:NVX_ACILIS_SN) { $en = [int]$env:NVX_ACILIS_SN }; $v = $Paket.SURUM
  Yaz "Android'in açılması bekleniyor (en çok 5 dakika). USB hata ayıklama kapalıysa bilgisayardan görülemez."
  if (-not (BekleDurum "device" $en)) { Cerceve @("GÜNCELLEME YAZILDI ($v)", "Tablet bilgisayardan görülemedi; ekranda Android'in açıldığını denetle.", "Açılmazsa verilerin silinmeden eski sisteme dön: menü 5 Geri dönüş > yedek: $b", "Günlük: $env:NVX_LOG"); return $true }
  $sw = [Diagnostics.Stopwatch]::StartNew(); while ((Ozellik "sys.boot_completed") -ne "1" -and $sw.Elapsed.TotalSeconds -lt $en) { Start-Sleep -Seconds 2 }
  if ((Ozellik "sys.boot_completed") -eq "1" -and (Ozellik "ro.build.display.id").EndsWith("-$v")) {
    if ($Script:Magisk -ne "yok" -and -not (MagiskVar)) { Yaz "UYARI: Android açıldı ama Magisk çalışmıyor. Menüden 2'yi (Magisk ekle) seç; tamamlanana kadar tableti yeniden başlatma." }
    Cerceve @("GÜNCELLENDİ: $v, KABLOYU ÇEKEBİLİRSİN", "Android açıldı; verilerin, hesapların ve uygulamaların yerinde.", "Yedek: $b", "Günlük: $env:NVX_LOG"); return $true
  }
  Cerceve @("ANDROID AÇILMADI", "Verilerin duruyor. Eski sisteme veriler silinmeden dönmek için: menü 5 Geri dönüş > yedek", "Yedek: $b", "Günlük: $env:NVX_LOG"); return $false
}
function Kurulum([string]$kip, [string[]]$a) {
  $s = Ayikla $a; if ($null -eq $s) { return $false }; if (-not (Gerek)) { return $false }
  Baslik "1/6 Paket denetimi"; if (-not (PaketDenetle)) { return $false }
  if ($Paket.DURUM -ne "kararli") { Yaz "UYARI: bu paket DENEME sürümü ($($Paket.SURUM))." }
  $yn = if ($s.Yedek) { $s.Yedek } else { "alınmayacak" }; $kur = ($kip -eq "kur")
  if (-not $s.Uygula -and -not $kur) {
    return (Kuru @("2/6 Onay", "3/6 TWRP'ye geçiş; cihaz, sürüm, önyükleyici ve pil denetimi", "4/6 Yedek (1,6 GB, geri dönüş için): $yn", "5/6 ZIP /data içine kopyalanır (1,1 GB boş yer gerekir); Magisk kuruluysa yeni BOOT'a önceden işlenir",
      "6/6 system (p5), vendor (p6) ve BOOT (p8) yazılır, geri okunur; hata olursa eski sistem yedekten geri yazılır", "Dokunulmayanlar: uygulamalar, hesaplar, dosyalar, Google uygulamaları (Magisk modülü), TWRP, preloader, lk, NVRAM, PRO_INFO, PROTECT"))
  }
  if (-not $s.Uygula) {
    $bes = "5/6 TWRP eskiyse RECOVERY'ye $($Paket.TWRP_SURUM) yazılır ve açılır; /data biçimlenir (TÜM veriler silinir), ZIP kopyalanır"
    return (Kuru @("2/6 Onay", "3/6 TWRP'ye geçiş; cihaz, bölüm düzeni, önyükleyici ve pil denetimi", "4/6 Wi-Fi/Bluetooth dosyaları pakette yoksa tabletten, orada da yoksa resmî EBA paketinden alınır; yedek (1,6 GB): $yn", $bes,
      "6/6 system (p5), vendor (p6), en son BOOT (p8) yazılır ve geri okunur; tablet yeniden başlar", "Dokunulmayanlar: preloader, lk, NVRAM, PRO_INFO, PROTECT"))
  }
  Baslik "2/6 Onay"
  if ($kur) { Yaz "Tabletteki HER ŞEY silinir ve $($Paket.SURUM) kurulur. TWRP eskiyse o da yenilenir ($($Paket.TWRP_SURUM)). Kurulum yaklaşık 20 dakika sürer; bilgisayarı uyutma." }
  else {
    Yaz "Yalnız sistem yenilenir ($($Paket.SURUM)). Uygulamalar, hesaplar, dosyalar ve varsa Magisk ile Google uygulamaları kalır. Önemli dosyalarını yine de önce bilgisayara al."
    if (-not $s.Yedek) { Yaz "UYARI: yedek olmadan hata olursa eski sisteme dönülemez." }; if ($s.Magisksiz) { Yaz "UYARI: Magisk kaldırılacak; Google uygulamaları da çalışmaz, Google hesabı tabletten düşebilir." }
  }
  Yaz "Yedek: $yn"; if (-not (Onay $s.Evet)) { return $false }
  Baslik "3/6 TWRP"; if (-not (TwrpAl)) { return $false }
  if (-not $kur -and $Script:Sistem -ne "erofs") { return (Hata "tablette bu projenin Android'i kurulu değil; güncelleme değil Kur seçilmeli. Hiçbir şey yazılmadı.") }
  if (-not $kur -and $Script:Kurulu -ne "nvx") { return (Hata "tabletteki sürüm (kur0.1) başka bir sertifikayla imzalı; veriler korunarak geçilemez. Dosyalarını bilgisayara al ve Kur'u seç. Hiçbir şey yazılmadı.") }
  $tur = ""
  if ($kur) { $Script:Magisk = "yok" }
  else {
    if (SurumEski $Paket.SURUM $Script:Surumu) { return (Hata "tabletteki sürüm ($Script:Surumu) bu paketten ($($Paket.SURUM)) yeni; veriler korunarak eskiye dönülmez. Hiçbir şey yazılmadı.") }
    if (-not $Script:Magisk) { $Script:Magisk = "yok" }; $su = if ($Script:Surumu) { $Script:Surumu } else { "?" }; $tur = "guncelle $su"
    Yaz "Sürüm: $su yerine $($Paket.SURUM). Magisk: $Script:Magisk"; if ($s.Magisksiz) { $Script:Magisk = "yok" }
    if ($Script:Magisk -eq "eksik" -and -not (Indir $Paket.MAGISK_AD $Paket.MAGISK_URL $Paket.MAGISK_SHA)) { return (Hata "Magisk dosyası olmadan güncellenmez (Google uygulamaları çalışmaz). Hiçbir şey yazılmadı.") }
  }
  if (-not (FirmwareHazirla $s.Rom $s.Evet)) { return (Hata "tablete hiçbir şey yazılmadı") }
  Baslik "4/6 Yedek"
  if ($s.Yedek) { if (-not (Yedekle $s.Yedek $tur)) { return (Hata "yedek alınamadı, tablete hiçbir şey yazılmadı") } } else { Yaz "Atlandı (--no-backup)." }
  Baslik "5/6 Hazırlık"
  if ($kur -and -not (TwrpYukselt)) { return $false }
  if ($kur -and -not (IsYap "/data biçimleniyor (7-12 dakika ilerleme görünmez)" "format-data")) { return $false }
  $h = Tablet $(if ($kur) { "hazirla 900" } else { "hazirla 1100" }); Yaz "  $h"; if ($h -notmatch 'DOGRU') { return (Hata "tablette yer hazırlanamadı") }
  $zip = Join-Path $Pkg $Paket.KUR_ZIP
  if (-not (Gonder "ZIP kopyalanıyor" $zip "$Yer/kur.zip")) { Tablet "topla" | Out-Null; return $false }
  $zs = (Toplamlar $Pkg)[$Paket.KUR_ZIP]
  if ($kur) { $Script:Magisk = "yok" } # TWRP yukseltmesinden sonraki denetim yeniden okur
  if (-not (MagiskHazirla $zs)) { Yaz (Tablet "topla"); Hata "Magisk yeni BOOT'a işlenemedi. Sistem değişmedi; tablet eski haliyle açılıyor." | Out-Null; YenidenBaslat; return $false }
  Baslik "6/6 Kurulum"
  if (-not (SistemYaz $zs)) {
    if (-not $kur) {
      Yaz "Güncelleme tamamlanamadı; eski sistem yedekten geri yazılıyor, veriler korunur. Kabloyu çekme."
      if (EskiyiYaz $s.Yedek) { YenidenBaslat; Cerceve @("GÜNCELLENEMEDİ, ESKİ SİSTEM GERİ YAZILDI", "Tablet eski sürümüyle açılıyor; veriler yerinde.", "Günlük: $env:NVX_LOG") }
      else { Cerceve @("GÜNCELLEME BİTMEDİ", "Tableti KAPATMA ve yeniden başlatma: TWRP açık ve çalışıyor. Veriler duruyor.", "Menüden 4'ü (Sistemi güncelle) yeniden dene ya da 5 Geri dönüş > yedek: $yn", "Günlük: $env:NVX_LOG") }
      return $false
    }
    Cerceve @("KURULUM BİTMEDİ", "Tableti KAPATMA ve yeniden başlatma: TWRP açık ve çalışıyor.", "Önce menüden yeniden Kur'u dene. Olmazsa Geri dönüş > yedeğe dön.", "Eski sistemin yedeği İLK denemenin klasöründe, sakla: $yn", "Tablet kapanırsa: kapalıyken Ses Açma basılı + Güç yine TWRP'yi açar.", "Günlük: $env:NVX_LOG"); return $false
  }
  Yaz (Tablet "topla"); YenidenBaslat
  if (-not $kur) { Start-Sleep -Seconds 6; return (GuncelleDogrula $yn) }
  Cerceve @("KURULUM TAMAMLANDI, KABLOYU ÇEKEBİLİRSİN", "Tablet yeniden başlıyor. İlk açılış birkaç dakika sürebilir.", "Magisk ya da Google uygulamaları istersen: ilk kurulum ekranlarını bitir, USB hata ayıklamayı aç, menüden seç.", "Açılmazsa: tableti kapat, Ses Açma basılı + Güç ile TWRP'yi aç, menüden Geri dönüş'ü seç.", "Yedek: $yn", "Günlük: $env:NVX_LOG"); return $true
}
function TwrpGuncelle([string[]]$a) {
  $s = Ayikla $a; if ($null -eq $s -or -not (Gerek) -or -not (PaketDenetle)) { return $false }; $v = $Paket.TWRP_SURUM
  if (-not $s.Uygula) { return (Kuru @("TWRP'ye geçiş ve denetim", "RECOVERY (p9) $v ile yazılır ve geri okunur; başka bölüme dokunulmaz")) }
  Yaz "Yalnız RECOVERY bölümü yazılır ($v). Android'e ve verilere dokunulmaz."; if (-not (Onay $s.Evet) -or -not (TwrpAl)) { return $false }
  if ((Ozellik "ro.twrp.version") -eq $v) { Yaz "Tabletteki TWRP zaten $v; yazmaya gerek yok."; return $true }
  if (-not (TwrpYaz)) { return $false }
  Yaz "Yeni TWRP bir sonraki açılışta gelir (TWRP'de Reboot > Recovery)."; return $true
}

function AndroidOtursun([int]$sn) {
  # yeniden baslamadan sonra: baglanti gelir, bir kez dusup geri gelebilir; acilis bitip 5 sn kararli kalana kadar bekler
  $sw = [Diagnostics.Stopwatch]::StartNew()
  while ($sw.Elapsed.TotalSeconds -lt $sn) {
    if (-not (BekleDurum "device" 60)) { continue }
    if ((Ozellik "sys.boot_completed") -ne "1") { Start-Sleep -Seconds 2; continue }
    Start-Sleep -Seconds 5; if ((Durum) -eq "device" -and (Ozellik "sys.boot_completed") -eq "1") { return $true }
  }
  return $false
}
function SurucuKur([bool]$oto, [bool]$evet) {
  # tabletin acilis kipine Windows'un kendi seri surucusunu atar (nvx-surucu.ps1, yonetici izni). Aygit yalniz birkac saniye
  # gorundugu icin yardimci pencere once acilir, tablet sonra yeniden baslatilir
  Yaz ""; Yaz "Windows'ta eksik bir ayar var (bir kez yapılır): tablet için Windows'un kendi seri sürücüsü seçilecek."
  Yaz "Bir şey indirilmez. Windows 'Bu uygulamanın değişiklik yapmasına izin veriyor musunuz?' diye sorunca Evet de."
  if (-not (Onay $evet)) { return $false }
  if ($oto) { Yaz "Tabletin açılması bekleniyor..."; if (-not (AndroidOtursun 240)) { return (Hata "tablet Android'e dönmedi") } }
  try { $p = Start-Process -FilePath "powershell.exe" -Verb RunAs -PassThru -ArgumentList @("-NoProfile", "-ExecutionPolicy", "Bypass", "-File", ('"' + (Join-Path $Pkg "nvx-surucu.ps1") + '"'), $Script:Dil); $null = $p.Handle }
  catch { return (Hata "yönetici izni verilmedi, sürücü ayarlanmadı. Tablete hiçbir şey yazılmadı.") }
  Start-Sleep -Seconds 6
  if ($oto) {
    for ($i = 1; $i -le 3 -and -not $p.HasExited; $i++) {
      Yaz "Tablet yeniden başlatılıyor (sürücü için, $i. deneme). Kabloya ve tuşlara dokunma."; Adb 20 @("reboot") | Out-Null
      if (-not $p.WaitForExit(20000)) { AndroidOtursun 60 | Out-Null }
    }
  } else { Yaz "ŞİMDİ TABLETİ YENİDEN BAŞLAT YA DA KAPAT, kablo takılı kalsın: Güç tuşuna basılı tut, menüden seç; menü çıkmazsa ekran kararınca bırak. Kapandı ve ilerlemediyse tuşa basmadan kabloyu çekip yeniden tak." }
  if (-not $p.WaitForExit(240000) -or $p.ExitCode -ne 0) { return (Hata "sürücü ayarlanamadı. Tablete hiçbir şey yazılmadı. Android açılınca aynı adımı yeniden seç.") }
  Yaz "Sürücü hazır. Başka bir USB girişine takarsan bu adım bir kez daha istenebilir."
  if ($oto) { Yaz "Tabletin açılması bekleniyor..."; if (-not (AndroidOtursun 240)) { return (Hata "tablet Android'e dönmedi") } }
  else { Yaz "Android'in açılmasını bekle; tableti bir kez daha yeniden başlatman istenecek." }
  return $true
}
function IlkTwrpKos([string]$py, [string[]]$p, [bool]$oto, [bool]$evet) {
  & $py @p | ForEach-Object { Yaz $_ }; $Script:PyKod = $LASTEXITCODE
  if ($Script:PyKod -eq 3 -and (SurucuKur $oto $evet)) { & $py @p | ForEach-Object { Yaz $_ }; $Script:PyKod = $LASTEXITCODE }
}
function IlkTwrp([string[]]$a) {
  # TWRP'yi ilk kez USB'den yazar (ilk-twrp.py). USB hata ayiklama aciksa tableti betik yeniden baslatir, degilse elle. Python kurulmaz, python.org'un tasinabilir paketi kullanilir
  $s = Ayikla $a; if ($null -eq $s -or -not (PaketDenetle)) { return $false }; $v = $Paket.TWRP_SURUM; $ind = Join-Path $Pkg "indirilen"; $oto = $false
  Yaz "TWRP'nin ilk yazılışı: yalnız stok Android 4.4.2 yazılımlı E-Tab 5 içindir. Android'e ve verilere dokunulmaz."
  if (-not (Indir $Paket.DA_AD $Paket.DA_URL $Paket.DA_SHA) -or -not (Indir $Paket.PY_AD $Paket.PY_URL $Paket.PY_SHA)) { return $false }
  $pk = Join-Path $ind "python"; if (Test-Path -LiteralPath $pk) { Remove-Item -LiteralPath $pk -Recurse -Force }
  Add-Type -AssemblyName System.IO.Compression.FileSystem; [IO.Compression.ZipFile]::ExtractToDirectory((Join-Path $ind $Paket.PY_AD), $pk); $py = Join-Path $pk "python.exe"
  $p = @("-X", "utf8", (Join-Path $Pkg "ilk-twrp.py"), "--da", (Join-Path $ind $Paket.DA_AD), "--imaj", (Join-Path $Pkg $Paket.TWRP_IMG), "--sha", (Toplamlar $Pkg)[$Paket.TWRP_IMG])
  if (AdbYolu) {
    $d = Durum; if ($d -eq "cok") { Ipucu $d; return $false }
    if ($d -eq "unauthorized" -or $d -eq "offline" -or $d -eq "authorizing") { Ipucu $d; BekleDurum "device" 90 | Out-Null; $d = Durum }
    if ($d -eq "device" -or $d -eq "recovery") {
      $m = Ozellik "ro.product.device"; if ($m.ToLowerInvariant() -ne "etab5") { return (Hata "bağlı cihaz E-Tab 5 değil ($m)") }
      $oto = $true; $p += @("--adb", (AdbYolu)); Yaz "Tablet bağlı: betik onu kendisi yeniden başlatacak, tuşa basman gerekmiyor."
    }
  }
  if (-not $oto) { Yaz "Tablette USB hata ayıklama kapalı görünüyor. Sorun değil, bu adım onsuz da yapılır: tableti birazdan sen yeniden başlatacaksın. Kablo takılı kalsın." }
  if (-not $s.Uygula) { Yaz "DENETİM: tabletten yalnız okunur, hiçbir şey yazılmaz. Sonunda tablet yeniden başlar."; IlkTwrpKos $py $p $oto $s.Evet; $k = ($Script:PyKod -eq 0); if ($k -and $oto) { Yaz "Tabletin açılması bekleniyor..."; if (AndroidOtursun 240) { Yaz "Tablet açıldı. TWRP henüz yoksa menüden 9'u seç." } } elseif ($k) { Yaz "Android açılınca, TWRP henüz yoksa menüden 9'u seç." }; return $k }
  $yn = Join-Path $Pkg ("yedek-ilk-" + (Get-Date -Format "yyyyMMdd-HHmmss"))
  Yaz "Tablet, önyükleyici ve bölüm düzeni denetlenir; eski RECOVERY yedeklenir ($yn); $v yazılıp geri okunur."; if (-not (Onay $s.Evet)) { return $false }
  $p += @("--yedek", $yn, "--yaz"); IlkTwrpKos $py $p $oto $s.Evet; if ($Script:PyKod -ne 0) { return $false }
  if ($oto) {
    Yaz "TWRP adımı tamam. Android'in açılması bekleniyor (en çok 4 dakika), sonra TWRP'ye geçilecek. Bağlantının bu sırada kopup gelmesi normaldir."
    if ((AndroidOtursun 240) -and (TwrpAl)) { if ($Script:Tam) { Yaz "TWRP hazır ve açık. Kurulum kendiliğinden sürüyor."; return $true }; Cerceve @("TWRP HAZIR VE AÇIK", "Kabloyu çıkarma. Kurulum için menüden 1'i (Tam kurulum) seç.", "Günlük: $env:NVX_LOG"); return $true }
    Yaz "TWRP kendiliğinden açılamadı; elle aç."
  }
  if ($Script:Tam) {
    Cerceve @("TWRP TAMAM, ŞİMDİ ELLE AÇ", " 1. Android açılınca tableti kendi menüsünden kapat, kabloyu çek.", " 2. Ses Açma basılı + Güç ile TWRP'yi aç.", " 3. Kabloyu tak ve bekle: betik TWRP'yi görünce kuruluma kendisi devam eder.")
    $sn = if ($env:NVX_ELLE_SN) { [int]$env:NVX_ELLE_SN } else { 900 }
    if ((BekleDurum "recovery" $sn "device") -or (Durum) -eq "device") { return $true }; return (Hata "TWRP 15 dakika içinde görünmedi. Android'e ve verilere dokunulmadı. TWRP'yi açınca menüden yeniden 1'i seç.")
  }
  Cerceve @("TWRP YAZILDI", "Şimdi TWRP'yi elle aç:", " 1. Android açılınca tableti kendi menüsünden kapat, kabloyu çek.", " 2. Ses Açma basılı + Güç ile TWRP'yi aç.", " 3. Kabloyu tak, menüden 1'i (Tam kurulum) seç.", "Günlük: $env:NVX_LOG"); return $true
}

# ---------- istege bagli: Magisk ve Google uygulamalari (pakette yok, resmi adresten iner) ----------
function Indir([string]$ad, [string]$url, [string]$sha) {
  # indirilen klasorune; SHA-256 tutmazsa dosya kullanilmaz
  $d = Join-Path $Pkg "indirilen"; [IO.Directory]::CreateDirectory($d) | Out-Null; if (-not $ad -or $sha.Length -ne 64) { return (Hata "pakette bu dosyanın bilgisi yok") }
  $f = Join-Path $d $ad; if ((Test-Path -LiteralPath $f) -and (Ozet $f) -eq $sha) { Yaz "Hazır: $ad (SHA-256 doğru)"; return $true }
  Yaz "İndiriliyor: $url (bitene kadar ilerleme görünmez, pencereyi kapatma)"; $y = "$f.yarim"; $iyi = $false
  try { [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor 3072 } catch {}
  for ($i = 0; $i -lt 3 -and -not $iyi; $i++) { try { $w = New-Object Net.WebClient; try { $w.DownloadFile($url, $y); $iyi = $true } finally { $w.Dispose() } } catch { Start-Sleep -Seconds 2 } }
  if (-not $iyi) { Remove-Item -LiteralPath $y -ErrorAction SilentlyContinue; return (Hata "indirilemedi. İnternet bağlantısını denetle ya da dosyayı bu adresten kendin indirip indirilen klasörüne koy.") }
  if ((Ozet $y) -ne $sha) { Remove-Item -LiteralPath $y; return (Hata "indirilen dosyanın SHA-256'sı tutmadı, kullanılmadı") }
  Move-Item -LiteralPath $y -Destination $f -Force; Yaz "İndirildi: $ad (SHA-256 doğru)"; return $true
}
function AndroidBekle {
  $en = 300; $bg = 600; if ($env:NVX_ACILIS_SN) { $en = [int]$env:NVX_ACILIS_SN; $bg = $en }
  for ($i = 0; $i -lt 20; $i++) { if ((Durum) -ne "recovery") { break }; Start-Sleep -Seconds 1 }
  Yaz "Android bekleniyor (en çok 10 dakika). Gelmezse tablette USB hata ayıklama kapalıdır:"
  Yaz "  Ayarlar > Tablet hakkında > Derleme numarasına 7 kez dokun; Sistem > Geliştirici seçenekleri > USB hata ayıklama; çıkan soruyu onayla."
  if (-not (BekleDurum "device" $bg)) { return (Hata "Android'e bağlanılamadı") }
  $sw = [Diagnostics.Stopwatch]::StartNew(); while ((Ozellik "sys.boot_completed") -ne "1" -and $sw.Elapsed.TotalSeconds -lt $en) { Start-Sleep -Seconds 2 }
  if ((Ozellik "sys.boot_completed") -ne "1") { return (Hata "Android açılışı bitmedi") }
  if ((Ozellik "ro.build.display.id") -notmatch '-nvx') { return (Hata "tablette bu projenin Android'i (nvx) çalışmıyor") }; return $true
}
function MagiskVar { return ((Adb 10 @("shell", "magisk -v")).Metin -cmatch 'MAGISK') }
function MagiskKur([string[]]$a) {
  $s = Ayikla $a; if ($null -eq $s -or -not (Gerek)) { return $false }; Baslik "Magisk 1/4 Paket ve dosya"; if (-not (PaketDenetle)) { return $false }
  if (-not $s.Uygula) { return (Kuru @("$($Paket.MAGISK_AD) resmî adresten indirilir, SHA-256 denetlenir: $($Paket.MAGISK_URL)", "TWRP'de yalnız BOOT (p8) Magisk'in kendi betiğiyle yamalanır, yazılır, geri okunur", "Android açılınca Magisk uygulaması kurulur; veriler korunur")) }
  if (-not (Indir $Paket.MAGISK_AD $Paket.MAGISK_URL $Paket.MAGISK_SHA)) { return $false }
  Baslik "Magisk 2/4 Onay"; Yaz "Tablete root (Magisk) eklenir. Veriler korunur, yalnız BOOT yazılır. Root, bankacılık gibi bazı uygulamaları çalıştırmayabilir."; if (-not (Onay $s.Evet)) { return $false }
  Baslik "Magisk 3/4 BOOT"; if (-not (TwrpAl)) { return $false }; if ($Script:Kurulu -ne "nvx") { return (Hata "önce menüden Android 15'i kur") }
  $apk = Join-Path (Join-Path $Pkg "indirilen") $Paket.MAGISK_AD
  if (-not (Gonder "Magisk kopyalanıyor" $apk "/tmp/magisk.apk") -or -not (IsYap "BOOT yamalanıyor" "magisk /tmp/magisk.apk $($Paket.MAGISK_SHA) $($Paket.BOOT_BOY) $($Paket.BOOT_SHA)")) { return (Hata "Magisk eklenemedi. Tableti KAPATMA; yeniden dene ya da menüden 4'ü (Yalnız sistemi güncelle) seçip BOOT'u yeniden yaz.") }
  Baslik "Magisk 4/4 Uygulama"; YenidenBaslat; if (-not (AndroidBekle)) { return $false }
  $r = Adb 180 @("install", "-r", $apk); Yaz $r.Metin; if ($r.Kod -ne 0) { return (Hata "Magisk uygulaması kurulamadı") }
  if (-not (MagiskVar)) { return (Hata "Android açıldı ama Magisk çalışmıyor") }
  Cerceve @("MAGISK KURULDU", "Tablette Magisk uygulamasını bir kez aç: bildirim sorusuna izin ver, 'Ek kurulum gerekli' çıkarsa iptal et.", "Google uygulamalarını kurmayacaksan ya da kurulumu bittiyse Kabuk iznini kapatman önerilir: Magisk > solda Süper kullanıcı > Kabuk (Shell) anahtarı.", "Magisk'i kaldırmak için README'deki 'Kaldırma' satırına bak."); return $true
}
function RootBekle {
  # Magisk 31 adb'nin root istegini sormadan reddeder; izin uygulamadan verilir
  $sw = [Diagnostics.Stopwatch]::StartNew(); $ilk = $true; $en = 300; if ($env:NVX_ROOT_SN) { $en = [int]$env:NVX_ROOT_SN }
  while ((Adb 15 @("shell", "su -c 'id -u'")).Metin -ne "0") {
    if ($ilk) { $ilk = $false; Yaz "Tablette Magisk uygulamasını aç: 1) Bildirim sorusuna izin ver. 2) 'Ek kurulum gerekli' çıkarsa iptal et. 3) Solda 'Süper kullanıcı'ya, sonra sol üstteki + işaretine dokun, 'Kabuk' (Shell) satırını seçip izin ver. Listede kapalı duruyorsa ve açınca algılanmazsa kaydı silip + ile yeniden ekle."; Yaz "Ekran 1 dakikada kapanır; kapanırsa Güç'e basıp devam et."; Yaz "Betik izni görünce kendiliğinden sürer; iş bitince izni kapatman hatırlatılır." }
    if ($sw.Elapsed.TotalSeconds -ge $en) {
      # sure dolunca bastan baslatmak yerine yeniden sorar
      $a = Sor "Kabuk (Shell) izni henüz görünmüyor. Yeniden beklemek için Enter, çıkmak için h"
      if ($null -eq $a -or $a -match '^\s*h') { return (Hata "Kabuk (Shell) izni verilmedi. Sonra yeniden seçersen Magisk ve inen dosyalar hazır, kaldığı yerden sürer.") }; $sw.Restart()
    }; Start-Sleep -Seconds 3
  }
  return $true
}
$Gs = "/data/local/tmp/etab5-gapps.sh"; $GsXml = "/data/local/tmp/etab5-gms-ek.xml"
function Gs([string]$k) { return (Adb 60 @("shell", "su -c 'sh $Gs $k'")).Metin }
function GsKoy {
  $d = Join-Path $Pkg "device"
  if ((Adb 60 @("push", (Join-Path $d "etab5-gapps.sh"), $Gs)).Kod -ne 0 -or (Adb 60 @("push", (Join-Path $d "etab5-gms-ek.xml"), $GsXml)).Kod -ne 0) { return (Hata "tablete dosya kopyalanamadı") }; return $true
}
function GappsGeri {
  # Android acilmadi: modul kapatilir, tablet eski haliyle acilir
  $r = ""; Yaz "Android, Google uygulamalarıyla açılmadı. Modül kapatılıp tablet önceki haline döndürülüyor; veriler korunur."
  if ((Durum) -eq "device") { $r = Gs "kapat" }
  if ($r -cnotmatch 'DOGRU') {
    Yaz "Tablete Android'den ulaşılamadı. Tableti kapat (Güç tuşuna 15 sn bas), Ses Açma basılı + Güç ile TWRP'yi aç; betik bekliyor."
    if ((BekleDurum "recovery" 900) -and (Adb 60 @("push", (Join-Path (Join-Path $Pkg "device") "etab5-gapps.sh"), "/tmp/etab5-gapps.sh")).Kod -eq 0) { $r = (Adb 60 @("shell", "sh /tmp/etab5-gapps.sh kapat")).Metin }
  }
  Yaz "  $r"; if ($r -cnotmatch 'DOGRU') { return (Hata "modül kapatılamadı. TWRP'yi açıp yeniden dene ya da Magisk'i kaldır: README, 'Kaldırma'.") }
  YenidenBaslat; Start-Sleep -Seconds 6; if (-not (AndroidBekle)) { return $false }
  Cerceve @("GOOGLE UYGULAMALARI KAPATILDI, TABLET ÇALIŞIYOR", "LiteGapps açılışı engellediği için modülü kapattık; Android, Magisk ve veriler yerinde.", "Modülü Magisk > Modüller'den yeniden açma, tablet yine açılmaz.", "Magisk > solda Süper kullanıcı > Kabuk (Shell) iznini kapat.", "Günlük: $env:NVX_LOG"); return $false
}
function GsfGoster {
  # kimlik yalniz ekranda gosterilir (Write-Host); gunluge ve dosyaya yazilmaz
  if (-not (Gerek) -or -not (AndroidBekle)) { return $false }; if (-not (MagiskVar)) { return (Hata "bunun için Magisk ve Google uygulamaları kurulu olmalı") }
  if (-not (RootBekle) -or -not (GsKoy)) { return $false }; $r = Gs "kimlik"
  if ($r -cnotmatch '^KIMLIK (\d+)') { return (Hata "kimlik henüz oluşmamış. Tableti internete bağla, birkaç dakika bekle ve yeniden dene.") }
  Yaz "GSF kimliğin (yalnız ekranda gösterilir, kimseyle paylaşma):"; Write-Host "  $($Matches[1])"
  Yaz "1) https://www.google.com/android/uncertified adresine tablette kullanacağın Google hesabıyla gir."; Yaz "2) Numarayı yazıp Kayıt'a tıkla. 3) 10-30 dakika bekle, tableti yeniden başlat."; Yaz "4) Magisk > solda Süper kullanıcı > Kabuk (Shell) iznini kapat."; return $true
}
function GappsKur([string[]]$a) {
  $s = Ayikla $a; if ($null -eq $s -or -not (Gerek)) { return $false }; $g = "/sdcard/Download/litegapps.zip"; Baslik "Google 1/3 Paket ve dosya"; if (-not (PaketDenetle)) { return $false }
  if (-not $s.Uygula) { return (Kuru @("Magisk kurulu değilse önce o eklenir (BOOT yazılır)", "$($Paket.GAPPS_AD) resmî adresten indirilir, SHA-256 denetlenir: $($Paket.GAPPS_URL)", "Magisk modülü olarak kurulur (system bölümü değişmez, veriler korunur), tablet yeniden başlar")) }
  if (-not (Indir $Paket.GAPPS_AD $Paket.GAPPS_URL $Paket.GAPPS_SHA)) { return $false }
  Yaz "Google uygulamaları eklenir; Magisk yoksa önce o kurulur. Veriler korunur."; if (-not (Onay $s.Evet)) { return $false }
  if ((Durum) -ne "device" -or -not (MagiskVar)) { if (-not (MagiskKur @("--apply", "--yes"))) { return $false } }
  Baslik "Google 2/3 Kurulum"; if (-not (AndroidBekle)) { return $false }
  if (-not (Gonder "LiteGapps kopyalanıyor" (Join-Path (Join-Path $Pkg "indirilen") $Paket.GAPPS_AD) $g)) { return $false }; if (-not (RootBekle)) { Yaz "Elle kurmak için tablette Magisk'i aç: solda Modüller > + (ya da 'Depolamadan yükle') > İndirilenler > litegapps.zip, bitince 'Yeniden başlat'."; return $false }; Yaz "Modül kuruluyor (birkaç dakika sürebilir), kabloyu çekme"
  # Play'e OpenGL surumu bosken girildiyse eski uyumluluk bilgisi Play verisinde kalir
  $eski = (-not (Ozellik "ro.opengles.version")) -and ((Adb 20 @("shell", "pm list packages")).Metin -match 'com\.android\.vending')
  $r = Adb 900 @("shell", "su -c 'magisk --install-module $g'"); Yaz $r.Metin; if ($r.Kod -ne 0) { Yaz "Elle kurmak için tablette Magisk'i aç: solda Modüller > + (ya da 'Depolamadan yükle') > İndirilenler > litegapps.zip, bitince 'Yeniden başlat'."; Yaz "Magisk > Süper kullanıcı > Kabuk (Shell) iznini kapatmayı unutma; açık kalırsa USB'den bağlanan herkes root olur."; return (Hata "LiteGapps modülü kurulamadı (kod $($r.Kod))") }
  $e = ""; if (GsKoy) { $e = Gs "ek $GsXml" }; Yaz "  $e"
  if ($e -cnotmatch 'DOGRU') { Yaz (Gs "kapat"); return (Hata "LiteGapps'in eksik izin satırı eklenemedi. Android açılmayabileceği için modül kapatıldı, tablet yeniden başlatılmadı.") }
  Adb 20 @("shell", "rm -f $g") | Out-Null; Baslik "Google 3/3 Yeniden başlatma"; YenidenBaslat; Start-Sleep -Seconds 6; if (-not (AndroidBekle)) { GappsGeri | Out-Null; return $false }
  if ($eski) {
    if ((Adb 30 @("shell", "pm clear com.android.vending")).Kod -eq 0) { Yaz "Play Store'un verisi temizlendi (YouTube, Chrome ve Haritalar görünsün diye); Google hesabın duruyor." }
    else { Yaz "UYARI: Play Store'un verisi temizlenemedi. Ayarlar > Uygulamalar > Google Play Store > Depolama > Verileri temizle." }
  }
  if (-not (Ozellik "ro.opengles.version")) { Yaz "UYARI: ro.opengles.version boş kaldı; Play'de YouTube, Chrome ve Haritalar görünmeyebilir." }
  if ((Adb 20 @("shell", "pm list packages")).Metin -notmatch 'com\.google\.android\.gms|com\.android\.vending') { return (Hata "Android açıldı ama Google uygulamaları görünmüyor") }
  Cerceve @("GOOGLE UYGULAMALARI KURULDU", "Magisk > solda Süper kullanıcı > Kabuk (Shell) iznini şimdi geri al (Google Play kaydı yapacaksan hemen ardından); açık kalırsa USB'den bağlanan herkes root olur.", "Google girişi 'sertifikalı değil' diye engellenirse (yoksa gerekmez): tableti internete bağla, birkaç dakika bekle, menüden 7'yi (Google Play kaydı) seç.", "Play Store'a ilk girişten sonra ekran siyah kalırsa tableti yeniden başlat."); return $true
}

# ---------- geri donus ----------
$Stoklar = @{ # yalniz bu imajlar kabul edilir
  "561a1e6fb4f3d9558777960311d1031c56bee8280c8d3cac3606637e7f0455b1" = "system 4.4.2"; "c37fb4ab1598affb50345e6c186c8a7d9eb23e857bb7564de39f18230b01ab25" = "system 4.4.2"
  "76a88ef27e52f7ff36c40f311df2dc384e659a2d667614f5102cbe60464157ea" = "boot 4.4.2"; "71c2e487df43eac434bee27d9e5c41ada6e088791c0134d77d84d10e99f31554" = "system 5.1"
  "c22914b48d6b7721c121054be7c554de779b49a490fef52bdbb350ba5958036f" = "boot 5.1" }
function YazTek([string]$f, [int]$p) {
  if (-not (Gonder "p$p kopyalanıyor" $f "$Yer/i.img") -or -not (IsYap "p$p yazılıyor" "yaz $Yer/i.img $p $(Ozet $f)")) { return $false }
  Adb 20 @("shell", "rm -f $Yer/i.img") | Out-Null; return $true
}
function GeriDon([string[]]$a) {
  $s = Ayikla $a; if ($null -eq $s -or -not (Gerek)) { return $false }
  if (-not $s.Kip) { return (Hata "kullanım: nvx.cmd restore (--from-backup KLASÖR | --stock KLASÖR) [--apply]") }
  Baslik "1/4 Dosya denetimi"; $k = $s.Kaynak; $koru = $false
  if ($s.Kip -eq "yedek") {
    foreach ($p in 5, 6, 8) { if (-not (Test-Path -LiteralPath (Join-Path $k "p$p.img"))) { return (Hata "$k içinde p$p.img yok") } }
    if (-not (ToplamDenetle $k)) { return (Hata "yedek bozuk") }; Yaz "Yedek sağlam: $k"; $sys = Join-Path $k "p5.img"; $bt = Join-Path $k "p8.img"; $tf = Join-Path $k "tur.txt"
    if ((Test-Path -LiteralPath $tf) -and [IO.File]::ReadAllText($tf).StartsWith("guncelle")) { $koru = $true; Yaz "Bu, güncelleme yedeği ($([IO.File]::ReadAllText($tf).Trim().Split(' ')[1])): sistem geri yazılır, veriler korunur." }
  } else {
    $sys = Join-Path $k "system.img"; $bt = Join-Path $k "boot.img"
    if (-not (Test-Path -LiteralPath $sys) -or -not (Test-Path -LiteralPath $bt)) { return (Hata "klasörde system.img ve boot.img olmalı") }
    $vs = [string]$Stoklar[(Ozet $sys)]; $vb = [string]$Stoklar[(Ozet $bt)]
    if (-not $vs.StartsWith("system ") -or $vb -ne $vs.Replace("system", "boot")) { return (Hata "bunlar tanınan E-Tab 5 öğrenci stok imajları değil ya da sürümleri farklı (system: '$vs', boot: '$vb')") }
    Yaz "Stok Android $($vs.Substring(7)) tanındı."; if ($vs -eq "system 5.1") { Yaz "UYARI: 5.1 paketi hiçbir tablette denenmedi." }
  }
  if ($koru) {
    if (-not $s.Uygula) { return (Kuru @("2/4 Onay ve TWRP", "3/4 system (p5), vendor (p6), en son BOOT (p8) yazılır, geri okunur", "4/4 Tablet yeniden başlar; /data'ya (uygulamalar, hesaplar, dosyalar) dokunulmaz")) }
    Baslik "2/4 Onay ve TWRP"; Yaz "Güncellemeden önceki sistem geri yazılır; veriler korunur."; if (-not (Onay $s.Evet) -or -not (TwrpAl)) { return $false }
    Baslik "3/4 Yazma"; if (-not (EskiyiYaz $k)) { Cerceve @("GERİ DÖNÜŞ BİTMEDİ", "Tableti KAPATMA; TWRP açık. Aynı adımı yeniden dene. Veriler duruyor.", "Günlük: $env:NVX_LOG"); return $false }
    Baslik "4/4 Yeniden başlatma"; YenidenBaslat; Cerceve @("GERİ DÖNÜŞ TAMAMLANDI, VERİLER KORUNDU", "Tablet güncellemeden önceki sürümle açılıyor."); return $true
  }
  if (-not $s.Uygula) { return (Kuru @("2/4 Onay ve TWRP", "3/4 system (p5) ve cache/vendor (p6), en son BOOT (p8) yazılır, geri okunur", "4/4 /data biçimlenir (TÜM veriler silinir), tablet yeniden başlar", "RECOVERY'deki TWRP, NVRAM, PRO_INFO ve PROTECT'e dokunulmaz")) }
  Baslik "2/4 Onay ve TWRP"; Yaz "Tabletteki HER ŞEY silinir ve eski sistem geri yazılır."; if (-not (Onay $s.Evet) -or -not (TwrpAl)) { return $false }
  Baslik "3/4 Yazma"
  if ((Tablet "hazirla 1100") -notmatch 'DOGRU') {
    if (-not (IsYap "/data biçimleniyor (7-12 dakika ilerleme görünmez)" "format-data")) { return $false }
    $h = Tablet "hazirla 1100"; if ($h -notmatch 'DOGRU') { return (Hata "tablette yer hazırlanamadı: $h") }
  }
  $iyi = YazTek $sys 5
  if ($iyi) { if ($s.Kip -eq "yedek") { $iyi = YazTek (Join-Path $k "p6.img") 6 } else { $iyi = IsYap "cache hazırlanıyor" "stok-cache" } }
  if ($iyi) { $iyi = YazTek $bt 8 }
  if (-not $iyi) { Cerceve @("GERİ DÖNÜŞ BİTMEDİ", "Tableti KAPATMA; TWRP açık. Aynı adımı yeniden dene.", "Günlük: $env:NVX_LOG"); return $false }
  Baslik "4/4 Veri bölümü"; if (-not (IsYap "/data biçimleniyor (10 dakika ilerleme görünmeyebilir)" "data-otomatik")) { return $false }
  YenidenBaslat; Cerceve @("GERİ DÖNÜŞ TAMAMLANDI", "Tablet eski sistemiyle açılıyor; ilk açılış birkaç dakika sürebilir.", "Stok Android'de dokunmatik yanıt vermezse: kapat, kabloyu çek, 30 sn bekle, kablosuz aç."); return $true
}

# ---------- menuler ----------
function TamKurulum([string[]]$a) {
  # tek adim: TWRP yoksa once onu yazar, ardindan temiz kurulum; onay bir kez, basta
  $s = Ayikla $a; if ($null -eq $s -or -not (Gerek) -or -not (PaketDenetle)) { return $false }; $ilk = $false
  if (-not $s.Uygula) {
    return (Kuru @("1/3 Onay (bir kez)", "2/3 TWRP yoksa USB'den yazılır ($($Paket.TWRP_SURUM), yalnız RECOVERY) ve açılır", "3/3 Temiz kurulum: yedek alınır, /data biçimlenir (TÜM veriler silinir), system, vendor ve BOOT yazılır", "Dokunulmayanlar: preloader, lk, NVRAM, PRO_INFO, PROTECT"))
  }
  $d = Durum
  if ($d -eq "yok") { Yaz "Tablet görünmüyor. Kablo takılı değilse şimdi tak (20 saniye bekleniyor)."; BekleDurum "device" 20 "recovery" | Out-Null; $d = Durum }
  if ($d -eq "offline" -or $d -eq "unauthorized" -or $d -eq "authorizing") { Ipucu $d; BekleDurum "device" 90 | Out-Null; $d = Durum }
  if ($d -eq "cok" -or $d -eq "izin") { Ipucu $d; return $false }
  if ($d -eq "device") {
    $m = Ozellik "ro.product.device"; if ($m.ToLowerInvariant() -ne "etab5") { return (Hata "bağlı cihaz E-Tab 5 değil ($m)") }
    $ilk = ((Ozellik "ro.build.version.release") -match '^(4\.|$)')
  } elseif ($d -ne "recovery" -and $d -ne "sideload") { $ilk = $true }
  Yaz "TAM KURULUM: tabletteki HER ŞEY silinir ve $($Paket.SURUM) (Android 15) kurulur. Bir kez onaylarsın, gerisini betik yapar."
  if ($ilk) { Yaz "Önce TWRP denetlenir, yoksa yazılır. Sonra Android kurulur. Windows yönetici izni sorarsa Evet de." }
  Yaz "Yaklaşık 25 dakika sürer. Pil en az %40 olsun, bilgisayarı uyutma. Wi-Fi dosyaları tablette bulunmazsa resmî EBA paketi (615 MB) indirilir."
  Yaz "Tablet birkaç kez yeniden başlar, bağlantı kopup gelir; bu normaldir. Betik istemedikçe tuşlara basma, kabloyu çekme."
  if (-not (Onay $s.Evet)) { return $false }
  if ($ilk) {
    Baslik "TWRP adımı"; $Script:Tam = $true; $iyi = IlkTwrp @("--apply", "--yes"); $Script:Tam = $false
    if (-not $iyi) { Cerceve @("TAM KURULUM TWRP ADIMINDA DURDU", "Android'e ve verilere dokunulmadı.", "Yukarıda yazan nedeni gider, sonra menüden yeniden 1'i seç.", "Günlük: $env:NVX_LOG"); return $false }
  }
  if (Kurulum "kur" (@($a) + @("--apply", "--yes"))) { return $true }
  Yaz "Tam kurulum tamamlanmadı. Yukarıda yazanı yap, sonra menüden yeniden 1'i seç. TWRP yazıldıysa yeniden yazılmaz."; return $false
}

function Baglanti {
  if (-not (Gerek)) { return }; Yaz ((Adb 10 @("version")).Metin -split "`n")[0]; $d = Durum; Yaz "Durum: $d"; Ipucu $d
  if ($d -eq "device" -or $d -eq "recovery") { Yaz "Cihaz: $(Ozellik 'ro.product.device'), Android $(Ozellik 'ro.build.version.release') $(Ozellik 'ro.build.display.id') $(Ozellik 'ro.twrp.version')" }
}
function Sec([string]$t, [switch]$Klasor) {
  $t = Cevir $t
  Add-Type -AssemblyName System.Windows.Forms; $o = New-Object System.Windows.Forms.Form; $o.TopMost = $true; $o.ShowInTaskbar = $false; $o.WindowState = "Minimized"
  try {
    if ($Klasor) { $d = New-Object System.Windows.Forms.FolderBrowserDialog; $d.Description = $t; $d.SelectedPath = $Pkg; if ($d.ShowDialog($o) -eq "OK") { return $d.SelectedPath } }
    else { $d = New-Object System.Windows.Forms.OpenFileDialog; $d.Title = $t; $d.InitialDirectory = $Pkg; if ($d.ShowDialog($o) -eq "OK") { return $d.FileName } }
  } finally { $o.Dispose() }
  Yaz "Seçilmedi."; return ""
}
function BromBilgi {
  Yaz "SON ÇARE: tablet açılmıyor ve TWRP'ye de girmiyor"
  Yaz " 1. Tableti kapat (Güç tuşuna 15 sn bas), kabloyu çek, 30 sn bekle. Kapalıyken Ses Açma basılı + Güç ile TWRP'yi bir kez daha dene."
  Yaz " 2. Olmazsa: preloader ve lk hiç yazılmadığı için tablet USB'den mtkclient ile kurtarılabilir. Bu yol yanlış"
  Yaz "    kullanılırsa tableti bozar; bu menü onu kendisi çalıştırmaz. Adımlar README'de, 'Son çare' bölümünde."
  Yaz " Başka bir tabletin NVRAM, PRO_INFO ya da PROTECT dosyasını ASLA yazma: seri no ve Wi-Fi ayarı kalıcı bozulur."
}
function Menu([string]$b, [string[]]$l, [string]$alt = "") {
  Write-Host ""; Write-Host "================================================================"
  Write-Host "  $(Cevir $b)"; if ($alt) { Write-Host "  $(Cevir $alt)" }
  Write-Host "----------------------------------------------------------------"
  foreach ($x in $l) { Write-Host "  $(Cevir $x)" }
  Write-Host "----------------------------------------------------------------"
  $c = Sor "Seçim"; if ($null -eq $c) { return "0" }; return $c.Trim()
}
function AnaMenu {
  $ek = if ($Paket.DURUM -eq "kararli") { "" } else { ", DENEME" }; Yaz "Günlük: $env:NVX_LOG"
  while ($true) {
    switch (Menu "General Mobile E-Tab 5 — Android 15 Kurulum ($($Paket.SURUM)$ek)" @("1  Tam kurulum: TWRP ve Android 15'i kur (her şey silinir, onay sorar)", "2  Magisk ekle (root, isteğe bağlı)", "3  Google uygulamalarını ekle (isteğe bağlı, Magisk'i de kurar)", "4  Yalnız sistemi güncelle (veriler, hesaplar ve uygulamalar kalır)", "5  Geri dönüş (yedek veya stok Android)", "6  Doğrulama, test ve TWRP", "7  Google Play kaydı için kimliği göster", "8  English", "0  Çıkış") "Tek adımda kurulum: 1. Sonra isteğe bağlı: 2 -> 3") {
      "1" { TamKurulum @("--apply") | Out-Null; Bekle }
      "2" { if (MagiskKur @()) { MagiskKur @("--apply") | Out-Null }; Bekle }
      "3" { if (GappsKur @()) { GappsKur @("--apply") | Out-Null }; Bekle }
      "7" { GsfGoster | Out-Null; Bekle }
      "8" { DilSec $(if ($Script:Dil -eq "en") { "tr" } else { "en" }) }
      "4" { if (Kurulum "guncelle" @()) { Kurulum "guncelle" @("--apply") | Out-Null }; Bekle }
      "6" { do { $c = Menu "DOĞRULAMA, TEST VE TWRP" @("1  Paket dosyalarını denetle", "2  Bağlantıyı dene", "3  Tableti TWRP'ye al ve denetle (yazmaz)", "4  İndirdiğim bir dosyanın SHA-256'sı", "5  Bir ZIP'i sına", "6  Bir yedek klasörünü denetle", "7  Tabletteki TWRP'yi güncelle (yalnız RECOVERY yazılır, onay sorar)", "8  Tablette TWRP yoksa: denetle (yalnız okur)", "9  Tablette TWRP yoksa: TWRP'yi ilk kez yaz (onay sorar)", "0  Geri")
          switch ($c) {
            "1" { PaketDenetle | Out-Null; Bekle } "2" { Baglanti; Bekle } "3" { if (Gerek) { TwrpAl | Out-Null }; Bekle } "4" { $f = Sec "Dosya"; if ($f) { Yaz (Ozet $f) }; Bekle } "5" { $f = Sec "ZIP"; if ($f) { ArsivTest $f | Out-Null }; Bekle }
            "6" { $f = Sec "Yedek klasörü" -Klasor; if ($f -and (ToplamDenetle $f)) { Yaz "Yedek sağlam." }; Bekle } "7" { if (TwrpGuncelle @()) { TwrpGuncelle @("--apply") | Out-Null }; Bekle }
            "8" { IlkTwrp @() | Out-Null; Bekle } "9" { IlkTwrp @("--apply") | Out-Null; Bekle } } } while ($c -ne "0") }
      "5" { do { $c = Menu "GERİ DÖNÜŞ (tablet TWRP'de)" @("1  Kurulumdan önceki yedeğe dön (yedek-... klasörü)", "2  Stok Android'e dön (system.img ve boot.img olan klasör)", "3  Tablet hiç açılmıyorsa", "0  Geri")
          switch ($c) {
            "1" { $f = Sec "Yedek klasörü" -Klasor; if ($f -and (GeriDon @("--from-backup", $f))) { GeriDon @("--from-backup", $f, "--apply") | Out-Null }; Bekle }
            "2" { $f = Sec "Stok klasörü" -Klasor; if ($f -and (GeriDon @("--stock", $f))) { GeriDon @("--stock", $f, "--apply") | Out-Null }; Bekle } "3" { BromBilgi; Bekle } } } while ($c -ne "0") }
      "0" { return }
    }
  }
}

# ---------- komut satiri ----------
$Yardim = @'
nvx.cmd - E-Tab 5 (MT6592) Android 15 setup helper. Without arguments it opens the menu.
  nvx.cmd verify   [--package | --hash FILE | --archive FILE | --backup FOLDER]
  nvx.cmd check                                switch the tablet to TWRP and check it (does not write)
  nvx.cmd full     [--apply] [--yes]           full installation: writes TWRP if missing, then install (menu 1)
  nvx.cmd install  [--apply] [--yes] [--backup FOLDER | --no-backup] [--rom etab_5ROMyukleme.zip]
  nvx.cmd update   [--apply] [--yes] [--backup FOLDER | --no-backup]   (data is kept)
  nvx.cmd twrp     [--apply] [--yes]           replace the TWRP in RECOVERY with the one in the package
  nvx.cmd ilktwrp  [--apply] [--yes]           write TWRP for the first time (stock 4.4.2, USB); without --apply it only reads
  nvx.cmd magisk   [--apply] [--yes]           download the official Magisk and patch BOOT (data is kept)
  nvx.cmd gapps    [--apply] [--yes]           download LiteGapps and install it as a Magisk module
  nvx.cmd playid                               GSF ID for Google Play registration (shown only on the screen)
  nvx.cmd restore  (--from-backup FOLDER | --stock FOLDER) [--apply] [--yes]
  nvx.cmd lang     tr|en
Without --apply it is a dry run: nothing is written to the tablet.
'@
if ($args.Count -eq 0) { AnaMenu; exit 0 }
$k = $args[0]; $kalan = [string[]]@($args | Select-Object -Skip 1); $iyi = $false
switch ($k) {
  "verify" {
    $n = if ($kalan.Count -gt 0) { $kalan[0] } else { "--package" }
    if ($n -ne "--package" -and $kalan.Count -lt 2) { Yaz "HATA: dosya ya da klasör gerekli"; exit 2 }
    switch ($n) { "--package" { $iyi = PaketDenetle } "--hash" { Yaz (Ozet (TamYol $kalan[1])); $iyi = $true } "--archive" { $iyi = ArsivTest (TamYol $kalan[1]) } "--backup" { $iyi = ToplamDenetle (TamYol $kalan[1]); if ($iyi) { Yaz "Yedek sağlam." } } default { exit 2 } }
  }
  "check" { $iyi = (Gerek) -and (TwrpAl) } "full" { $iyi = TamKurulum $kalan } "install" { $iyi = Kurulum "kur" $kalan } "magisk" { $iyi = MagiskKur $kalan } "gapps" { $iyi = GappsKur $kalan } "playid" { $iyi = GsfGoster } "update" { $iyi = Kurulum "guncelle" $kalan }
  "twrp" { $iyi = TwrpGuncelle $kalan } "ilktwrp" { $iyi = IlkTwrp $kalan } "restore" { $iyi = GeriDon $kalan }
  "lang" { if (@("tr", "en") -contains $kalan[0]) { DilSec $kalan[0]; $iyi = $true } else { Yaz "Kullanım: nvx.cmd lang tr|en"; exit 2 } }
  default { if ($Script:Dil -eq "en") { Write-Host $Yardim } else { foreach ($l in (Get-Content -LiteralPath $PSCommandPath -TotalCount 14 -Encoding UTF8)) { Write-Host $l } }; exit 2 }
}
if ($iyi) { exit 0 } else { exit 1 }
