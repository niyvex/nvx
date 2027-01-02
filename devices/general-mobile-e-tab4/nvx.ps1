# nvx.ps1 - E-Tab 4 (Exynos 4412) nvx1.1 Windows tool and menu.
# All Windows helpers (checksums, timeout, file picker, USB driver fix, firmware extraction,
# stock zip preparation, install, RAM test, restore, optional Magisk/LiteGapps) live here.
# Run with no arguments (or via nvx.cmd) for the interactive menu, or pass a subcommand:
#   nvx.ps1 verify   [-Package | -Fw | -Hash FILE | -Archive FILE | -Sums DIR]
#   nvx.ps1 usb-fix  [-Undo] [-Check] [-Quiet] [-Log FILE]
#   nvx.ps1 firmware [-Zip FILE] [-Adb] [-Out DIR] [-Mfc FILE]
#   nvx.ps1 fastboot
#   nvx.ps1 install  [--apply] [--ram-test] [--yes] [--firmware DIR] [--backup DIR]
#   nvx.ps1 update   [--apply] [--yes] [--firmware DIR] [--backup DIR]   (system only, data kept)
#   nvx.ps1 restore  (--from-backup DIR | --stock-zip ZIP) [--apply] [--yes]
#   nvx.ps1 magisk   APK [--litegapps ZIP]
$ErrorActionPreference = "Stop"
$ProgressPreference = "SilentlyContinue"
try {
  [Console]::OutputEncoding = [Text.Encoding]::UTF8
  [Console]::InputEncoding  = [Text.Encoding]::UTF8
} catch {}

$Script:Utf8NoBom    = New-Object Text.UTF8Encoding($false)
$Script:Pkg          = $PSScriptRoot
$Script:FwDir        = Join-Path $Script:Pkg "fw"
$Script:DeviceScript = Join-Path $Script:Pkg "device\willow-twrp.sh"
$Script:TwrpImg      = "twrp-3.7.0_9-nvx1.img"
$Script:Bl02Img      = "bl02-v3-nvx1.img"
$Script:Bl02RamImg   = "bl02-ram-nvx1.img"
$Script:BootImg      = "boot-7.1.1-nvx1.3.img"
$Script:SystemImg    = "system-10go-nvx1.3.img"
$Script:UrlStock     = "https://cdnvideo.eba.gov.tr/ETAB4/Yandan_sarjli_etab4.zip"
$Script:StockZipPath = ""
$Script:MagiskPath   = ""
$Script:LiteGappsPath = ""

# Pre-check CLI -Log override (used when elevated usb-fix inherits parent log path)
for ($li = 0; $li -lt $args.Count - 1; $li++) {
  if ($args[$li] -imatch '^--?log$' -and $args[$li + 1]) { $env:NVX_LOG = $args[$li + 1]; break }
}

$logsDir = Join-Path $Script:Pkg "logs"
[IO.Directory]::CreateDirectory($logsDir) | Out-Null
if (-not $env:NVX_LOG) {
  $env:NVX_LOG = Join-Path $logsDir ("nvx1-" + (Get-Date -Format "yyyyMMdd-HHmmss") + ".log")
  [IO.File]::WriteAllText($env:NVX_LOG, ("nvx1 menu " + (Get-Date -Format "yyyy-MM-dd HH:mm:ss") + "`r`n"), $Script:Utf8NoBom)
}

# Warn if package path approaches Windows MAX_PATH (260 chars)
if ($Script:Pkg.Length -gt 180) {
  Write-Host "UYARI: Paket klasör yolu çok uzun ($($Script:Pkg.Length) karakter)."
  Write-Host "       Windows 260 karakter sınırına takılmamak için paketi C:\etab4 gibi kısa bir klasöre çıkarın."
}

# Auto-locate platform-tools (adb/fastboot) if not yet in PATH
if (-not (Get-Command adb -ErrorAction SilentlyContinue) -or -not (Get-Command fastboot -ErrorAction SilentlyContinue)) {
  $ptCands = @(
    "C:\platform-tools",
    (Join-Path $Script:Pkg "platform-tools"),
    (Join-Path $env:LOCALAPPDATA "Android\Sdk\platform-tools")
  )
  foreach ($pt in $ptCands) {
    if ($pt -and (Test-Path -LiteralPath (Join-Path $pt "adb.exe")) -and (Test-Path -LiteralPath (Join-Path $pt "fastboot.exe"))) {
      $env:Path = "$pt;$env:Path"
      break
    }
  }
}

# ---------- string, filesystem, logging, timeout, prompts, picker ----------

function Test-ContainsIgnoreCase([string]$Text, [string]$Needle) {
  if ($null -eq $Text -or $null -eq $Needle) { return $false }
  return ($Text.IndexOf($Needle, [StringComparison]::OrdinalIgnoreCase) -ge 0)
}

function Test-StartsWithIgnoreCase([string]$Text, [string]$Prefix) {
  if ($null -eq $Text -or $null -eq $Prefix) { return $false }
  return $Text.StartsWith($Prefix, [StringComparison]::OrdinalIgnoreCase)
}

function Test-EndsWithIgnoreCase([string]$Text, [string]$Suffix) {
  if ($null -eq $Text -or $null -eq $Suffix) { return $false }
  return $Text.EndsWith($Suffix, [StringComparison]::OrdinalIgnoreCase)
}

function Copy-DirFiles([string]$SrcDir, [string]$DstDir) {
  [IO.Directory]::CreateDirectory($DstDir) | Out-Null
  foreach ($item in [IO.Directory]::GetFiles($SrcDir)) {
    $name = [IO.Path]::GetFileName($item)
    [IO.File]::Copy($item, (Join-Path $DstDir $name), $true)
  }
}

function Write-LinesLF([string]$Path, [string[]]$Lines) {
  $text = if ($Lines -and $Lines.Count -gt 0) { ($Lines -join "`n") + "`n" } else { "" }
  [IO.File]::WriteAllText($Path, $text, $Script:Utf8NoBom)
}

function Format-WinArg([string]$Arg) {
  if ($null -eq $Arg -or $Arg -eq "") { return '""' }
  if ($Arg -notmatch '[\s"]') { return $Arg }
  $escaped = [regex]::Replace($Arg, '(\\*)"', '$1$1\"')
  $escaped = [regex]::Replace($escaped, '(\\+)$', '$1$1')
  return '"' + $escaped + '"'
}

function Mask-Sensitive([string]$Text) {
  if ($null -eq $Text) { return "" }
  $r = $Text
  if ($env:USERPROFILE) { $r = $r.Replace($env:USERPROFILE, "~") }
  # GSF / Android ID (Google Play registration) - never in a log
  $r = [regex]::Replace($r, '(?i)(android_id\D{0,3})\d{6,}', '$1<gsf>')
  $r = [regex]::Replace($r, '(?<![0-9A-Fa-f:])(?:[0-9A-Fa-f]{2}:){5}[0-9A-Fa-f]{2}(?![0-9A-Fa-f:])', '<mac>')
  # serial numbers: 12+ upper-case letters/digits WITH at least one digit (plain words such as
  # TAMAMLANAMADI stay readable)
  $r = [regex]::Replace($r, '(?<![0-9A-Za-z-])(?!SMDKEXYNOS)(?=[A-Z]*[0-9])[A-Z0-9]{12,}(?![0-9A-Za-z-])', '<seri>')
  return $r
}

$Script:LiveLineLen   = 0

function Set-NvxTitle([string]$Title) {
  try { [Console]::Title = $Title } catch {}
}

function Format-MB([long]$Bytes) {
  return [string]::Format([Globalization.CultureInfo]::InvariantCulture, "{0:F1}", ($Bytes / 1048576.0))
}

function Format-Elapsed([TimeSpan]$Ts) {
  return ("{0:D2}:{1:D2}" -f [int][Math]::Floor($Ts.TotalMinutes), $Ts.Seconds)
}

function Clear-LiveStatus {
  if ($Script:LiveLineLen -gt 0 -and -not [Console]::IsOutputRedirected) {
    try {
      [Console]::Write("`r" + (" " * $Script:LiveLineLen) + "`r")
    } catch {}
  }
  $Script:LiveLineLen = 0
}

function Write-LiveStatus([string]$Text) {
  if ([Console]::IsOutputRedirected) { return }
  $w = 119
  try { if ([Console]::WindowWidth -gt 20) { $w = [Console]::WindowWidth - 1 } } catch {}
  $s = if ($Text.Length -gt $w) { $Text.Substring(0, $w) } else { $Text }
  $pad = if ($s.Length -lt $Script:LiveLineLen) { $s + (" " * ($Script:LiveLineLen - $s.Length)) } else { $s }
  try { [Console]::Write("`r$pad") } catch {}
  $Script:LiveLineLen = $s.Length
}

function Write-NvxLog([string]$Line) {
  Clear-LiveStatus
  Write-Host $Line
  if ($env:NVX_LOG) {
    $ts = (Get-Date -Format "HH:mm:ss")
    try { [IO.File]::AppendAllText($env:NVX_LOG, ("[$ts] " + (Mask-Sensitive $Line) + "`r`n"), $Script:Utf8NoBom) } catch {}
  }
}

function Append-NvxLogOnly([string]$Line) {
  if ($env:NVX_LOG) {
    $ts = (Get-Date -Format "HH:mm:ss")
    try { [IO.File]::AppendAllText($env:NVX_LOG, ("[$ts] " + (Mask-Sensitive $Line) + "`r`n"), $Script:Utf8NoBom) } catch {}
  }
}

function Show-NvxBanner([string]$Kind, [string]$Title, [string[]]$Lines = @()) {
  Clear-LiveStatus
  $col = if ($Kind -eq "OK") { "Green" } else { "Red" }
  $bar = "=" * 64
  Write-Host ""
  Write-Host $bar -ForegroundColor $col
  Write-Host ("  " + $Title) -ForegroundColor $col
  foreach ($l in $Lines) {
    if ($l) { Write-Host ("  " + $l) -ForegroundColor $col }
  }
  Write-Host $bar -ForegroundColor $col
  Append-NvxLogOnly "[$Kind] $Title"
  foreach ($l in $Lines) { if ($l) { Append-NvxLogOnly "  $l" } }
}

function Start-AdbServerSafe {
  if (Get-Process -Name adb -ErrorAction SilentlyContinue) { return }
  $adbCmd = Get-Command adb -ErrorAction SilentlyContinue
  if (-not $adbCmd) { return }
  try {
    $p = Start-Process -FilePath $adbCmd.Source -ArgumentList "start-server" -WorkingDirectory $env:TEMP -WindowStyle Hidden -PassThru
    if ($p) {
      if (-not $p.WaitForExit(10000)) { try { $p.Kill() } catch {} }
    }
  } catch {}
}

function Invoke-WithTimeout {
  param([int]$Sec, [string]$Exe, [string[]]$CmdArgs = @())
  if ($Exe -eq "adb") { Start-AdbServerSafe }
  $psi = New-Object System.Diagnostics.ProcessStartInfo
  $psi.FileName = $Exe
  $psi.Arguments = (@($CmdArgs) | ForEach-Object { Format-WinArg $_ }) -join ' '
  $psi.UseShellExecute = $false
  $psi.RedirectStandardOutput = $true
  $psi.RedirectStandardError  = $true
  $psi.StandardOutputEncoding = [Text.Encoding]::UTF8
  $psi.StandardErrorEncoding  = [Text.Encoding]::UTF8
  $p = [System.Diagnostics.Process]::Start($psi)
  $o = $p.StandardOutput.ReadToEndAsync()
  $e = $p.StandardError.ReadToEndAsync()
  if (-not $p.WaitForExit($Sec * 1000)) {
    try { $p.Kill() } catch {}
    $msg = "TIMEOUT: $Exe $($CmdArgs -join ' ') ($Sec s)"
    return [pscustomobject]@{ ExitCode = 124; Output = $msg }
  }
  $p.WaitForExit()
  $text = ($o.Result + $e.Result).TrimEnd()
  return [pscustomobject]@{ ExitCode = $p.ExitCode; Output = $text }
}

# Magisk 31.1 has no root request pop-up any more: "su" from adb is refused at once
# (exit 13, "Permission denied") until Shell is granted in the Magisk app beforehand.
function Test-ShellSu {
  $r = Invoke-WithTimeout 10 "adb" @("shell", "su -c id -u")
  return ($r.ExitCode -eq 0 -and $r.Output.Trim() -eq "0")
}
function Wait-ShellSu {
  if (Test-ShellSu) { return $true }
  Write-NvxLog "Root izni gerekiyor (Magisk 31 artik soru sormuyor). Tablette:"
  Write-NvxLog "  Magisk -> Super kullanici (Superuser) -> sagdaki + -> 'Kabuk' (Shell) -> izin ver"
  Write-NvxLog "Izin verilince otomatik devam eder (en fazla 5 dakika bekler)..."
  Invoke-WithTimeout 5 "adb" @("shell", "input keyevent 224") | Out-Null
  for ($i = 0; $i -lt 150; $i++) {
    if (Test-ShellSu) { Write-NvxLog "OK   Shell root izni var."; return $true }
    Start-Sleep -Seconds 2
  }
  Write-NvxLog "HATA: 5 dakikada Shell root izni gelmedi."
  return $false
}

function Read-Choice([string]$Prompt) {
  try {
    $val = $null
    if ([Console]::IsInputRedirected) {
      Write-Host -NoNewline "${Prompt}: "
      $val = [Console]::In.ReadLine()
    } else {
      $val = Read-Host $Prompt
    }
    if ($null -ne $val) { $val = $val.Trim(); Append-NvxLogOnly "[menu] ${Prompt}: $val" }
    return $val
  } catch { return $null }
}

function Pause-Menu {
  if ([Environment]::UserInteractive -and -not [Console]::IsInputRedirected) {
    try { Read-Host "Devam için Enter..." | Out-Null } catch {}
  }
}

function Confirm-Yes([string]$Prompt) {
  $a = Read-Choice $Prompt
  if ($null -eq $a) { return $false }
  $v = $a.Trim().ToLowerInvariant()
  return ($v -eq "y" -or $v -eq "yes" -or $v -eq "e" -or $v -eq "evet")
}

function Test-AnswerNo([string]$Answer) {
  if ([string]::IsNullOrWhiteSpace($Answer)) { return $false }
  $v = $Answer.Trim().ToLowerInvariant().Replace([char]0x0131, 'i').Replace([char]0x0130, 'i')
  return ($v -eq "h" -or $v -eq "hayir" -or $v -eq "n" -or $v -eq "no")
}

function Select-PathDialog {
  param([string]$Title = "Dosya seç", [switch]$Dir)
  Add-Type -AssemblyName System.Windows.Forms
  $start = Join-Path $Script:Pkg "downloads"
  if (-not (Test-Path -LiteralPath $start)) {
    $start = Join-Path ([Environment]::GetFolderPath('UserProfile')) "Downloads"
  }
  $owner = New-Object System.Windows.Forms.Form
  $owner.TopMost = $true
  $owner.ShowInTaskbar = $false
  $owner.WindowState = [System.Windows.Forms.FormWindowState]::Minimized
  try {
    if ($Dir) {
      $d = New-Object System.Windows.Forms.FolderBrowserDialog
      $d.Description = $Title
      $d.SelectedPath = $start
      if ($d.ShowDialog($owner) -eq [System.Windows.Forms.DialogResult]::OK) { return $d.SelectedPath }
    } else {
      $d = New-Object System.Windows.Forms.OpenFileDialog
      $d.Title = $Title
      $d.InitialDirectory = $start
      if ($d.ShowDialog($owner) -eq [System.Windows.Forms.DialogResult]::OK) { return $d.FileName }
    }
  } finally { $owner.Dispose() }
  Write-Host "Seçilmedi."
  return ""
}

# ---------- checksums and archive verification ----------

function Get-Sha256([string]$Path) {
  if ($Path -and (Test-Path -LiteralPath $Path)) {
    # .NET directly, no Get-FileHash: under Windows PowerShell 5.1 started from a PowerShell 7 window the
    # Utility module that provides Get-FileHash may not load (PS7 module path inherited).
    $full = (Resolve-Path -LiteralPath $Path).ProviderPath
    $sha = [Security.Cryptography.SHA256]::Create()
    $fs = [IO.File]::Open($full, [IO.FileMode]::Open, [IO.FileAccess]::Read, [IO.FileShare]::ReadWrite)
    try { return ([BitConverter]::ToString($sha.ComputeHash($fs)) -replace '-', '').ToLowerInvariant() }
    finally { $fs.Dispose(); $sha.Dispose() }
  }
  return ""
}

function Test-Checksums([string]$Dir, [switch]$Log) {
  $sumFile = Join-Path $Dir "SHA256SUMS"
  if (-not (Test-Path -LiteralPath $sumFile)) {
    $m = "SHA256SUMS yok: $Dir"
    if ($Log) { Write-NvxLog $m } else { Write-Host $m }
    return $false
  }
  $bad = $false
  foreach ($l in Get-Content -LiteralPath $sumFile) {
    if ($l -notmatch '^([0-9a-fA-F]{64})\s+\*?(.+)$') { continue }
    $wantHash = $Matches[1].ToLowerInvariant()
    $rel = $Matches[2].TrimEnd("`r")
    $f = Join-Path $Dir ($rel -replace '/', '\')
    if ((Test-Path -LiteralPath $f) -and ((Get-Sha256 $f) -eq $wantHash)) {
      $line = "OK   $rel"
    } else {
      $line = "BAD  $rel"; $bad = $true
    }
    if ($Log) { Write-NvxLog $line } else { Write-Host $line }
  }
  if ($bad) {
    $m = "BOZUK: yeniden indir, kurma"
    if ($Log) { Write-NvxLog $m } else { Write-Host $m }
    return $false
  }
  if ($Log) { Write-NvxLog "TAM" } else { Write-Host "TAM" }
  return $true
}

function Test-ArchiveFile([string]$Path) {
  Add-Type -AssemblyName System.IO.Compression.FileSystem
  $n = [IO.Path]::GetFileName($Path)
  if (Test-EndsWithIgnoreCase $Path ".rar") { Write-Host "?      $n (rar içeriği test edilmiyor)"; return $true }
  try {
    $z = [IO.Compression.ZipFile]::OpenRead($Path)
    foreach ($e in $z.Entries) { $s = $e.Open(); $s.CopyTo([IO.Stream]::Null); $s.Close() }
    $z.Dispose()
    Write-Host "OK     $n (arşiv sağlam)"
    return $true
  } catch {
    Write-Host "BOZUK  ${n}: yeniden indir"
    return $false
  }
}

function Invoke-Verify {
  param([switch]$Package, [string]$Hash, [string]$Archive, [switch]$Fw, [string]$Sums)
  if ($Package) { return [int](-not (Test-Checksums $Script:Pkg)) }
  if ($Sums) {
    if (Test-Path -LiteralPath (Join-Path $Sums "SHA256SUMS")) {
      return [int](-not (Test-Checksums (Resolve-Path -LiteralPath $Sums).Path))
    }
    Write-Host "SHA256SUMS yok: $Sums"; return 1
  }
  if ($Fw) {
    if (Test-Path -LiteralPath (Join-Path $Script:FwDir "SHA256SUMS")) {
      return [int](-not (Test-Checksums $Script:FwDir))
    }
    Write-Host "henüz yok (Kurulum > Adım 1)"; return 0
  }
  if ($Hash) {
    Write-Host (Get-Sha256 $Hash)
    Write-Host "Bu değer yayın sayfasındaki SHA-256 ile aynı olmalı."
    return 0
  }
  if ($Archive) { return [int](-not (Test-ArchiveFile $Archive)) }
  return 0
}

# ---------- Windows USB driver GUID fix (18D1:0002) ----------

function Test-IsFastbootUsbId([string]$Id) {
  return (Test-StartsWithIgnoreCase $Id 'USB\VID_18D1&PID_0002\')
}

function Invoke-UsbFix {
  param([switch]$Undo, [switch]$Quiet, [switch]$Check)
  $want = "{F72FE0D4-CBCB-407D-8814-9ED673D0DD6B}"
  $root = "HKLM:\SYSTEM\CurrentControlSet\Enum\USB\VID_18D1&PID_0002"
  if ($Check) {
    $bad = 0
    try {
      foreach ($k in @(Get-ChildItem -LiteralPath $root -ErrorAction SilentlyContinue)) {
        $svc = (Get-ItemProperty -LiteralPath $k.PSPath -Name Service -ErrorAction SilentlyContinue).Service
        if (-not [string]::Equals($svc, "WinUSB", [StringComparison]::OrdinalIgnoreCase)) { continue }
        $g = @((Get-ItemProperty -LiteralPath (Join-Path $k.PSPath "Device Parameters") -Name DeviceInterfaceGUIDs -ErrorAction SilentlyContinue).DeviceInterfaceGUIDs)
        $hasWant = $false
        foreach ($x in $g) { if ([string]::Equals($x, $want, [StringComparison]::OrdinalIgnoreCase)) { $hasWant = $true; break } }
        if (-not $hasWant) { $bad++ }
      }
    } catch { $bad++ }
    return [int]($bad -gt 0)
  }

  $dir  = Join-Path $env:LOCALAPPDATA "nvx1"
  $save = Join-Path $dir "usb-fix-backup.txt"
  if (-not (Test-Path -LiteralPath $root)) {
    Write-NvxLog "Windows bu tableti (18D1:0002) henüz hiç görmedi. Tableti fastboot'a alıp takın, Zadig ile WinUSB kurun, sonra tekrar çalıştırın."
    if (-not $Quiet) { Pause-Menu }
    return 1
  }

  # Read-only pre-check: if not -Undo and every WinUSB entry already has $want, no UAC needed.
  if (-not $Undo) {
    $needsWrite = $false
    $summary = @()
    foreach ($k in @(Get-ChildItem -LiteralPath $root -ErrorAction SilentlyContinue)) {
      $inst = $k.PSChildName; $id = "USB\VID_18D1&PID_0002\$inst"
      $svc = (Get-ItemProperty -LiteralPath $k.PSPath -Name Service -ErrorAction SilentlyContinue).Service
      if (-not [string]::Equals($svc, "WinUSB", [StringComparison]::OrdinalIgnoreCase)) {
        $summary += "  $id : WinUSB yok (servis '$svc'), atlandı. Zadig ile WinUSB kurun (README)."; continue
      }
      $cur = @((Get-ItemProperty -LiteralPath (Join-Path $k.PSPath "Device Parameters") -Name DeviceInterfaceGUIDs -ErrorAction SilentlyContinue).DeviceInterfaceGUIDs)
      $hasWant = $false
      foreach ($x in $cur) { if ([string]::Equals($x, $want, [StringComparison]::OrdinalIgnoreCase)) { $hasWant = $true; break } }
      if ($hasWant) { $summary += "  $id : zaten tamam" } else { $needsWrite = $true }
    }
    if (-not $needsWrite) {
      foreach ($s in $summary) { Write-NvxLog $s }
      Write-NvxLog "Değişen kayıt: 0. Yedek: $save"
      $fb = Invoke-WithTimeout 5 "fastboot" @("devices")
      Write-NvxLog "fastboot devices:"
      if ($fb.Output) { Write-NvxLog $fb.Output }
      if (-not $Quiet) { Pause-Menu }
      return 0
    }
  }

  $me = [Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()
  if (-not $me.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    Write-NvxLog "Yönetici izni isteniyor (USB düzeltmesi)... / Asking for administrator rights..."
    $a = @("-NoProfile", "-ExecutionPolicy", "Bypass", "-File", (Format-WinArg $PSCommandPath), "usb-fix")
    if ($Undo)  { $a += "-Undo" }
    if ($Quiet) { $a += "-Quiet" }
    if ($env:NVX_LOG) { $a += @("-Log", (Format-WinArg $env:NVX_LOG)) }
    try {
      $p = Start-Process powershell -Verb RunAs -ArgumentList $a -Wait -PassThru
      return $p.ExitCode
    } catch {
      Write-NvxLog "Yönetici izni verilmedi; USB düzeltmesi yapılmadı."
      return 1
    }
  }

  [IO.Directory]::CreateDirectory($dir) | Out-Null
  $copy = Join-Path $Script:Pkg "usb-fix-backup.txt"
  $old = @{}
  foreach ($f in @($save, $copy)) {
    if (Test-Path -LiteralPath $f) {
      foreach ($l in Get-Content -LiteralPath $f) {
        if ($l -match '^(.+?)\|(.*)$') { if (-not $old.ContainsKey($Matches[1])) { $old[$Matches[1]] = $Matches[2] } }
        elseif ($l -match '^\{')       { if (-not $old.ContainsKey('*'))         { $old['*'] = $l } }
      }
    }
  }

  $n = 0
  foreach ($k in Get-ChildItem -LiteralPath $root) {
    $inst = $k.PSChildName; $id = "USB\VID_18D1&PID_0002\$inst"
    $svc = (Get-ItemProperty -LiteralPath $k.PSPath -Name Service -ErrorAction SilentlyContinue).Service
    if (-not [string]::Equals($svc, "WinUSB", [StringComparison]::OrdinalIgnoreCase)) {
      Write-NvxLog "  $id : WinUSB yok (servis '$svc'), atlandı. Zadig ile WinUSB kurun (README)."; continue
    }
    $key = Join-Path $k.PSPath "Device Parameters"
    if (-not (Test-Path -LiteralPath $key)) { New-Item -Path $key | Out-Null }
    $cur = @((Get-ItemProperty -LiteralPath $key -Name DeviceInterfaceGUIDs -ErrorAction SilentlyContinue).DeviceInterfaceGUIDs)
    $hasWant = $false
    foreach ($x in $cur) { if ([string]::Equals($x, $want, [StringComparison]::OrdinalIgnoreCase)) { $hasWant = $true; break } }
    if ($Undo) {
      $v = if ($old.ContainsKey($inst)) { $old[$inst] } elseif ($old.ContainsKey('*')) { $old['*'] } else { $null }
      if ($v) {
        Set-ItemProperty -LiteralPath $key -Name DeviceInterfaceGUIDs -Type MultiString -Value ($v -split ';')
        Write-NvxLog "  $id : geri alındı ($v)"; $n++
      } else { Write-NvxLog "  $id : kayıtlı eski değer yok" }
    } else {
      if ($cur.Count -gt 0 -and -not $hasWant -and -not $old.ContainsKey($inst)) {
        $line = "$inst|$($cur -join ';')"
        [IO.File]::AppendAllText($save, ($line + "`r`n"), $Script:Utf8NoBom)
        $old[$inst] = $cur -join ';'
      }
      if ($hasWant) { Write-NvxLog "  $id : zaten tamam" }
      else {
        Set-ItemProperty -LiteralPath $key -Name DeviceInterfaceGUIDs -Type MultiString -Value $want
        Write-NvxLog "  $id : GUID yazıldı"; $n++
      }
    }
  }
  foreach ($d in @(Get-PnpDevice -PresentOnly -ErrorAction SilentlyContinue | Where-Object { Test-IsFastbootUsbId $_.InstanceId })) {
    try {
      Disable-PnpDevice -InstanceId $d.InstanceId -Confirm:$false
      Start-Sleep -Seconds 2
      Enable-PnpDevice -InstanceId $d.InstanceId -Confirm:$false
    } catch { Write-NvxLog "  yeniden başlatılamadı: $($d.InstanceId) (çıkarıp takın)" }
  }
  Start-Sleep -Seconds 3
  Write-NvxLog "Değişen kayıt: $n. Yedek: $save"
  $fb = Invoke-WithTimeout 5 "fastboot" @("devices")
  Write-NvxLog "fastboot devices:"
  if ($fb.Output) { Write-NvxLog $fb.Output }
  if (-not $Quiet) { Pause-Menu }
  return 0
}

# ---------- firmware extraction ----------

function Invoke-ExtractFirmware {
  param([string]$Zip = "", [switch]$Adb, [string]$Out = $Script:FwDir, [string]$Mfc = "")
  $mfcSha = "d4994caeae4b76002a9fc566dbebd5f42906f9c9b97c60b007e2474acfa15e10"
  $mfcUrls = @(
    "https://git.kernel.org/pub/scm/linux/kernel/git/firmware/linux-firmware.git/plain/s5p-mfc.fw",
    "https://gitlab.com/kernel-firmware/linux-firmware/-/raw/main/s5p-mfc.fw"
  )
  $files = @(
    @("system/vendor/firmware/fw_bcmdhd.bin", "brcmfmac4334-sdio.bin", "d365d41f89406477a8003f5206a8fbbfddfa0ba8a45fdc5f4374d6ca7c4af3e6"),
    @("system/etc/wifi/bcmdhd.cal",           "brcmfmac4334-sdio.txt", "69331a205eb6f9f42eea0b341de5556446c90b315e9c3a9ca8fec7576706266d"),
    @("system/vendor/firmware/bcm4334.hcd",   "BCM4334B0.hcd",         "c4c4fbe408850209e45b4b21d165de7dc6d79b056c1f286c0894fb85e9d8a3c8")
  )
  $cache = Join-Path $env:LOCALAPPDATA "nvx1\fw"

  function Test-FwComplete([string]$Dir) {
    if ((Get-Sha256 (Join-Path $Dir "s5p-mfc.fw")) -ne $mfcSha) { return $false }
    foreach ($f in $files) {
      if ((Get-Sha256 (Join-Path (Join-Path $Dir "brcm") $f[1])) -ne $f[2]) { return $false }
    }
    return $true
  }

  function Finish-Fw {
    $sums = @()
    foreach ($f in $files) { $sums += "$($f[2])  brcm/$($f[1])" }
    $sums += "$mfcSha  s5p-mfc.fw"
    Write-LinesLF (Join-Path $Out "SHA256SUMS") $sums
    try {
      $o = (Resolve-Path -LiteralPath $Out).Path.TrimEnd('\')
      $cacheExists = Test-Path -LiteralPath $cache
      $samePath = $cacheExists -and [string]::Equals($o, (Resolve-Path -LiteralPath $cache).Path.TrimEnd('\'), [StringComparison]::OrdinalIgnoreCase)
      if (-not $samePath) {
        Copy-DirFiles (Join-Path $o "brcm") (Join-Path $cache "brcm")
        [IO.File]::Copy((Join-Path $o "s5p-mfc.fw"), (Join-Path $cache "s5p-mfc.fw"), $true)
        [IO.File]::Copy((Join-Path $o "SHA256SUMS"), (Join-Path $cache "SHA256SUMS"), $true)
      }
    } catch { Write-NvxLog "UYARI özel kopya ($cache) yazılamadı: $($_.Exception.Message)" }
    Write-NvxLog "done: $Out (keep these files private; they are not part of the release)"
    return 0
  }

  [IO.Directory]::CreateDirectory((Join-Path $Out "brcm")) | Out-Null

  # 0) reuse previously checked firmware (Out, fw-ozel next to package, %LOCALAPPDATA%\nvx1\fw)
  if (-not $Mfc) {
    if (Test-FwComplete $Out) { Write-NvxLog "OK    firmware zaten var ve doğrulandı: $Out"; return (Finish-Fw) }
    $pkgParent = Split-Path (Resolve-Path -LiteralPath $Out).Path -Parent
    $up2 = Split-Path $pkgParent -Parent
    $up3 = if ($up2) { Split-Path $up2 -Parent } else { "" }
    $cands = @((Join-Path $pkgParent "fw-ozel"))
    foreach ($u in @($up2, $up3)) { if ($u) { $cands += (Join-Path $u "fw-ozel") } }
    foreach ($c in @($cands + $cache)) {
      if (-not (Test-FwComplete $c)) { continue }
      $c = (Resolve-Path -LiteralPath $c).Path
      $a = "e"
      if ([Environment]::UserInteractive) {
        $a = Read-Choice "Mevcut firmware bulundu ve doğrulandı ($c), kullanılsın mı? [E/h]"
      }
      if (Test-AnswerNo $a) { continue }
      Copy-DirFiles (Join-Path $c "brcm") (Join-Path $Out "brcm")
      [IO.File]::Copy((Join-Path $c "s5p-mfc.fw"), (Join-Path $Out "s5p-mfc.fw"), $true)
      if (Test-FwComplete $Out) { Write-NvxLog "OK    mevcut firmware kopyalandı: $c"; return (Finish-Fw) }
    }
  }
  if (-not $Adb -and -not $Zip) {
    Write-NvxLog "Hazır firmware yok: resmî stok zip gerekiyor (-Zip FILE ya da -Adb)."
    return 3
  }

  $tmp = Join-Path ([IO.Path]::GetTempPath()) ([Guid]::NewGuid())
  [IO.Directory]::CreateDirectory($tmp) | Out-Null
  $fail = $false; $z = $null
  try {
    $todo = @()
    for ($i = 0; $i -lt $files.Count; $i++) {
      $f = $files[$i]
      if ((Get-Sha256 (Join-Path (Join-Path $Out "brcm") $f[1])) -eq $f[2]) { Write-NvxLog "OK    $($f[1]) (zaten var)" }
      else { $todo += $i }
    }
    if ($todo.Count -gt 0) {
      if (-not $Adb) {
        Add-Type -AssemblyName System.IO.Compression.FileSystem
        $z = [IO.Compression.ZipFile]::OpenRead((Resolve-Path -LiteralPath $Zip).Path)
        $hasCal = $z.Entries | Where-Object { [string]::Equals($_.FullName, "system/etc/wifi/bcmdhd.cal", [StringComparison]::Ordinal) } | Select-Object -First 1
        if (-not $hasCal) {
          $inner = $z.Entries | Where-Object { [regex]::IsMatch($_.FullName, 'ota.*signed\.zip$', [Text.RegularExpressions.RegexOptions]::IgnoreCase -bor [Text.RegularExpressions.RegexOptions]::CultureInvariant) } | Select-Object -First 1
          if (-not $inner) { throw "Bu zip'in içinde stok güncelleme (fatihVE_mehmet-ota-...zip) yok: $Zip" }
          $p = Join-Path $tmp "ota.zip"
          [IO.Compression.ZipFileExtensions]::ExtractToFile($inner, $p, $true)
          $z.Dispose()
          $z = [IO.Compression.ZipFile]::OpenRead($p)
        }
      } elseif ((Get-AdbState) -ne "device") {
        throw "Tablet adb 'device' durumunda görünmüyor."
      }
      foreach ($i in $todo) {
        $f = $files[$i]
        $dst = Join-Path (Join-Path $Out "brcm") $f[1]
        if ($Adb) { Invoke-WithTimeout 30 "adb" @("pull", "/$($f[0])", $dst) | Out-Null }
        else {
          $e = $z.Entries | Where-Object { [string]::Equals($_.FullName, $f[0], [StringComparison]::Ordinal) } | Select-Object -First 1
          if ($e) { [IO.Compression.ZipFileExtensions]::ExtractToFile($e, $dst, $true) }
        }
        if ((Get-Sha256 $dst) -eq $f[2]) { Write-NvxLog "OK    $($f[1])" }
        else { Write-NvxLog "BAD   $($f[1]): stok dosya beklenen dosya değil"; Remove-Item -Force -LiteralPath $dst -ErrorAction SilentlyContinue; $fail = $true }
      }
      if ($z) { $z.Dispose(); $z = $null }
    }

    $mfcDst = Join-Path $Out "s5p-mfc.fw"
    if ($Mfc) {
      if ((Get-Sha256 $Mfc) -eq $mfcSha) { [IO.File]::Copy($Mfc, $mfcDst, $true) }
      else { Write-NvxLog "BAD   s5p-mfc.fw: seçilen dosya yanlış ($Mfc). Kullanmayın." }
    } elseif ((Get-Sha256 $mfcDst) -ne $mfcSha) {
      try { [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12 } catch {}
      foreach ($u in $mfcUrls) {
        $part = "$mfcDst.part"
        try { Invoke-WebRequest -UseBasicParsing -UserAgent "nvx-firmware-fetch" -TimeoutSec 60 -Uri $u -OutFile $part } catch {}
        if ((Get-Sha256 $part) -eq $mfcSha) {
          if (Test-Path -LiteralPath $mfcDst) { Remove-Item -Force -LiteralPath $mfcDst }
          Move-Item -Force -LiteralPath $part -Destination $mfcDst
          break
        }
        Remove-Item -Force -LiteralPath $part -ErrorAction SilentlyContinue
      }
      if ((Get-Sha256 $mfcDst) -ne $mfcSha -and [Environment]::UserInteractive) {
        Write-Host ""
        Write-Host "s5p-mfc.fw (video çözücü) indirilemedi. Tarayıcıyla şu adresten indirin:"
        Write-Host "  $($mfcUrls[1])"
        Write-Host "  (ya da $($mfcUrls[0]))"
        $a = Read-Choice "İndirdiyseniz Enter'a basın, dosya seçme penceresi açılacak (vazgeçmek için h)"
        if ($null -ne $a -and -not (Test-AnswerNo $a)) {
          $sel = Select-PathDialog -Title "İndirdiğiniz s5p-mfc.fw dosyasını seçin"
          if ($sel) {
            if ((Get-Sha256 $sel) -eq $mfcSha) { [IO.File]::Copy($sel, $mfcDst, $true) }
            else { Write-NvxLog "BAD   s5p-mfc.fw: seçilen dosya yanlış (yarım indirme ya da başka dosya). Kullanmayın." }
          }
        }
      }
    }
    if ((Get-Sha256 $mfcDst) -eq $mfcSha) { Write-NvxLog "OK    s5p-mfc.fw" }
    else {
      Remove-Item -Force -LiteralPath $mfcDst -ErrorAction SilentlyContinue; $fail = $true
      if (-not $Mfc) { Write-NvxLog "EKSİK s5p-mfc.fw: indirilemedi. Adım 1'i tekrar çalıştırın; diğer dosyalar korunur." }
    }

    $sums = @()
    foreach ($f in $files) { $h = Get-Sha256 (Join-Path (Join-Path $Out "brcm") $f[1]); if ($h -eq $f[2]) { $sums += "$h  brcm/$($f[1])" } }
    if ((Get-Sha256 $mfcDst) -eq $mfcSha) { $sums += "$mfcSha  s5p-mfc.fw" }
    Write-LinesLF (Join-Path $Out "SHA256SUMS") $sums
  } catch {
    Write-NvxLog "HATA  $($_.Exception.Message)"; $fail = $true
  } finally {
    if ($z) { $z.Dispose() }
    Remove-Item -Recurse -Force -LiteralPath $tmp -ErrorAction SilentlyContinue
  }
  if ($fail) { Write-NvxLog "Firmware eksik; kuruluma geçmeyin. Adım 1'i tekrar deneyin."; return 1 }
  return (Finish-Fw)
}

# ---------- stock OTA zip preparation for TWRP ----------

function Invoke-PrepareStockZip {
  param([string]$Zip, [string]$Out, [string]$Mmc)
  if ($Mmc -notmatch '^mmcblk[01]$') { throw "bad MMC: $Mmc" }
  Add-Type -AssemblyName System.IO.Compression, System.IO.Compression.FileSystem
  $S = 'META-INF/com/google/android/updater-script'
  [IO.File]::Copy((Resolve-Path -LiteralPath $Zip).Path, $Out, $true)
  $z = [System.IO.Compression.ZipFile]::Open((Resolve-Path -LiteralPath $Out).Path, 'Update')
  $ord = [StringComparison]::Ordinal
  try {
    $e = $z.GetEntry($S); if (-not $e) { throw "no updater-script in $Zip" }
    $r = New-Object System.IO.StreamReader($e.Open()); $text = $r.ReadToEnd(); $r.Close()
    $res = New-Object System.Collections.Generic.List[string]; $skip = $false
    foreach ($l in ($text -split "`r?`n")) {
      $t = $l.Trim()
      if ($skip -or $t.StartsWith('assert(', $ord)) { $skip = -not $t.EndsWith(');', $ord); continue }
      if ($t.StartsWith('format(', $ord) -or $t.StartsWith('ifelse(', $ord) -or $t.StartsWith('unmount("/cache")', $ord) -or
          $t.StartsWith('delete(', $ord) -or $t.StartsWith('run_program(', $ord) -or ($t.IndexOf('secured_', $ord) -ge 0)) { continue }
      if ($t.StartsWith('package_extract_file("bootlogo.bmp"', $ord)) { $l = 'package_extract_file("bootlogo.bmp", "/dev/block/mmcblk0p7");' }
      $res.Add($l.Replace('"/system', '"/stock').Replace('mmcblk0', $Mmc))
    }
    if ($res.Count -gt 0 -and $res[$res.Count - 1] -eq '') { $res.RemoveAt($res.Count - 1) }
    $new = ($res -join "`n") + "`n"
    foreach ($need in @(
      "mount(`"ext4`", `"EMMC`", `"/dev/block/${Mmc}p9`", `"/stock`");",
      'package_extract_dir("system", "/stock");',
      "package_extract_file(`"boot.img`", `"/dev/block/${Mmc}p5`");",
      "package_extract_file(`"bootlogo.bmp`", `"/dev/block/${Mmc}p7`");",
      'unmount("/stock");'
    )) { if ($new.IndexOf($need, $ord) -lt 0) { throw "updater-script check failed: missing $need" } }
    foreach ($bad in @('format(', 'assert(', 'boot0', '/system')) {
      if ($new.IndexOf($bad, $ord) -ge 0) { throw "updater-script check failed: still has $bad" }
    }
    if ($Mmc -ne 'mmcblk0' -and ($new.IndexOf('mmcblk0', $ord) -ge 0)) { throw 'updater-script check failed: still has mmcblk0' }
    foreach ($x in @($z.Entries | Where-Object {
      (Test-StartsWithIgnoreCase $_.FullName 'META-INF/') -and
      (-not [string]::Equals($_.FullName, $S, $ord)) -and
      (-not (Test-EndsWithIgnoreCase $_.FullName 'update-binary'))
    })) {
      $x.Delete()
    }
    $e.Delete(); $n = $z.CreateEntry($S)
    $w = New-Object System.IO.StreamWriter($n.Open(), $Script:Utf8NoBom)
    $w.Write($new); $w.Close()
  } finally { $z.Dispose() }
  Write-NvxLog "stock zip ready: $Out ($($res.Count) lines in updater-script)"
}

# ---------- device wait helpers ----------

function Wait-Fastboot([int]$Seconds) {
  for ($i = 1; $i -le $Seconds; $i++) {
    $r = Invoke-WithTimeout 5 "fastboot" @("devices")
    if ($r.ExitCode -eq 0 -and $r.Output) {
      foreach ($line in ($r.Output -split "`r?`n")) {
        if ($line -match '^\s*(\S+)\s+fastboot') {
          Write-NvxLog "Tablet fastboot modunda: $($Matches[1])"
          return $Matches[1]
        }
      }
    }
    Start-Sleep -Seconds 1
  }
  return ""
}

function Wait-Bl02 {
  $fixed = $false
  for ($i = 1; $i -le 60; $i++) {
    $fb = ""
    $r = Invoke-WithTimeout 5 "fastboot" @("devices")
    if ($r.ExitCode -eq 0 -and $r.Output) {
      foreach ($line in ($r.Output -split "`r?`n")) {
        if ($line -match '^\s*(\S+)\s+fastboot') { $fb = $Matches[1]; break }
      }
    }
    if ($fb) {
      $gv = Invoke-WithTimeout 5 "fastboot" @("getvar", "nvj-version")
      if (Test-ContainsIgnoreCase $gv.Output 'BL02') { return $true }
    } elseif ($i -ge 8 -and -not $fixed) {
      $present = @(Get-PnpDevice -PresentOnly -ErrorAction SilentlyContinue | Where-Object { Test-IsFastbootUsbId $_.InstanceId })
      if ($present.Count -gt 0) {
        $fixed = $true
        Write-NvxLog "Tablet USB'de görünüyor ama fastboot onu görmüyor (BL02 yeni bir USB kaydı). USB düzeltmesi çalışıyor; yönetici izni sorulursa Evet deyin."
        Invoke-UsbFix -Quiet | Out-Null
      }
    }
    Start-Sleep -Seconds 1
  }
  return $false
}

function Get-AdbState {
  $r = Invoke-WithTimeout 5 "adb" @("get-state")
  if ($r.ExitCode -eq 0 -and $r.Output) { return $r.Output.Trim() }
  return ""
}

function Wait-AdbState([string]$State, [int]$Seconds) {
  for ($i = 1; $i -le $Seconds; $i++) {
    if ((Get-AdbState) -eq $State) { return $true }
    Start-Sleep -Seconds 1
  }
  return $false
}

function Wait-TwrpReady {
  # TWRP first enumerates as PID_4EE7 (adb) and switches to PID_4EE2 (mtp,adb) ~10-20 s later,
  # resetting USB once. Wait until sys.usb.state reports mtp,adb (or 25 s) so pull/push won't drop.
  Write-NvxLog "TWRP USB oturması bekleniyor (en çok 25 sn)..."
  $mtpSeen = $false
  for ($i = 1; $i -le 25; $i++) {
    $r = Invoke-WithTimeout 5 "adb" @("shell", "getprop", "sys.usb.state")
    if ($r.ExitCode -eq 0 -and (Test-ContainsIgnoreCase $r.Output "mtp")) {
      $mtpSeen = $true
      break
    }
    Start-Sleep -Seconds 1
  }
  Start-Sleep -Seconds 2
  if (-not (Wait-AdbState "recovery" 20)) { return $false }
  if ($mtpSeen) { Write-NvxLog "TWRP USB hazır (mtp,adb)." }
  else { Write-NvxLog "TWRP USB hazır (adb)." }
  return $true
}

function Run-CmdStep([bool]$Apply, [string]$Exe, [string[]]$CmdArgs, [int]$TimeoutSec = 0, [switch]$Live) {
  $display = "$Exe " + (($CmdArgs | ForEach-Object { Format-WinArg $_ }) -join ' ')
  if (-not $Apply) {
    Write-NvxLog "DRYRUN: $display"
    return 0
  }
  if ($Exe -eq "adb") { Start-AdbServerSafe }
  if ($TimeoutSec -gt 0) {
    $res = Invoke-WithTimeout $TimeoutSec $Exe $CmdArgs
    if ($res.Output) {
      foreach ($l in ($res.Output -split "`r?`n")) { Write-NvxLog $l }
    }
    return $res.ExitCode
  }
  if ($Live) {
    # Stream directly to console so adb pull/push shows real-time progress without buffering in RAM
    Append-NvxLogOnly ("+ " + $display)
    $old = $ErrorActionPreference
    $ErrorActionPreference = "Continue"
    try {
      & $Exe @CmdArgs
      $rc = $LASTEXITCODE
      Append-NvxLogOnly ("  -> exit=$rc")
      return $rc
    } finally { $ErrorActionPreference = $old }
  }
  $old = $ErrorActionPreference
  $ErrorActionPreference = "Continue"
  try {
    & $Exe @CmdArgs 2>&1 | ForEach-Object { Write-NvxLog ([string]$_) }
    return $LASTEXITCODE
  } finally { $ErrorActionPreference = $old }
}

function Get-Etab4PartBytes([int]$Part) {
  switch ($Part) {
    5 { return 10452992L }
    6 { return 10452992L }
    8 { return 466583552L }
    9 { return 733970432L }
  }
  $r = Invoke-WithTimeout 10 "adb" @("shell", "sh", "/tmp/willow-twrp.sh", "part-size", "$Part")
  if ($r.ExitCode -eq 0 -and ($r.Output.Trim() -match '^\d+$')) { return [long]$matches[0] }
  return 0L
}

function Invoke-AdbPullProgress {
  param([bool]$Apply, [string]$StepTag, [string]$Label, [string]$RemotePath, [string]$LocalPath, [long]$TotalBytes = 0L)
  if (-not $Apply) {
    Write-NvxLog "DRYRUN: adb pull $(Format-WinArg $RemotePath) $(Format-WinArg $LocalPath)"
    return 0
  }
  Start-AdbServerSafe
  $totMb = if ($TotalBytes -gt 0) { Format-MB $TotalBytes } else { "?" }
  Append-NvxLogOnly ("+ adb pull " + (Format-WinArg $RemotePath) + " " + (Format-WinArg $LocalPath) + " (beklenen=${totMb} MB)")
  $psi = New-Object System.Diagnostics.ProcessStartInfo
  $psi.FileName = "adb"
  $psi.Arguments = (Format-WinArg "pull") + " " + (Format-WinArg $RemotePath) + " " + (Format-WinArg $LocalPath)
  $psi.UseShellExecute = $false
  $psi.RedirectStandardOutput = $true
  $psi.RedirectStandardError  = $true
  $psi.StandardOutputEncoding = [Text.Encoding]::UTF8
  $psi.StandardErrorEncoding  = [Text.Encoding]::UTF8
  $sw = [Diagnostics.Stopwatch]::StartNew()
  $p = [System.Diagnostics.Process]::Start($psi)
  $o = $p.StandardOutput.ReadToEndAsync()
  $e = $p.StandardError.ReadToEndAsync()
  $spin = @("|", "/", "-", "\"); $si = 0
  $swStill = [Diagnostics.Stopwatch]::StartNew(); $warned = $false; $prevCur = -1L; $logDec = 0
  while (-not $p.WaitForExit(400)) {
    $cur = 0L
    try { if (Test-Path -LiteralPath $LocalPath) { $cur = (Get-Item -LiteralPath $LocalPath).Length } } catch {}
    if ($cur -ne $prevCur) { $prevCur = $cur; $swStill.Restart(); $warned = $false }
    elseif (-not $warned -and $swStill.Elapsed.TotalMinutes -ge 3) {
      $warned = $true
      Write-NvxLog "UYARI: 3 dakikadir yedek alinmiyor (dosya buyumuyor). Kabloyu CEKMEYIN; bu adimda henuz tablete bir sey yazilmadi. 10 dakika daha degismezse pencereyi kapatip tableti Guc tusuyla kapatabilir, Adim 2'den yeniden baslayabilirsiniz. Gunluk: $env:NVX_LOG"
    }
    $sec = [Math]::Max(0.1, $sw.Elapsed.TotalSeconds)
    $spd = [string]::Format([Globalization.CultureInfo]::InvariantCulture, "{0:F1}", ($cur / 1048576.0 / $sec))
    $el  = Format-Elapsed $sw.Elapsed
    $curMb = Format-MB $cur
    if ($TotalBytes -gt 0) {
      $pct = [Math]::Min(100, [int][Math]::Floor($cur * 100.0 / $TotalBytes))
      $line = "[$StepTag] $Label | $curMb / $totMb MB (%$pct) | $spd MB/s | $el - DEVAM EDIYOR (kabloyu cekmeyin)"
      # the live line is not logged: one log line per 10 %
      if ([int][Math]::Floor($pct / 10) -gt $logDec) { $logDec = [int][Math]::Floor($pct / 10); Append-NvxLogOnly "[$StepTag] ${Label}: %$pct ($curMb / $totMb MB, $el)" }
      Set-NvxTitle "E-Tab 4 [$StepTag $Label %$pct - DEVAM EDIYOR - CEKMEYIN]"
    } else {
      $ch = $spin[$si % 4]; $si++
      $line = "[$StepTag] $Label $ch | $curMb MB | $spd MB/s | $el - DEVAM EDIYOR (kabloyu cekmeyin)"
      Set-NvxTitle "E-Tab 4 [$StepTag $Label - DEVAM EDIYOR - CEKMEYIN]"
    }
    Write-LiveStatus $line
  }
  $p.WaitForExit()
  Clear-LiveStatus
  $outText = ($o.Result + "`n" + $e.Result).Trim()
  $finalBytes = 0L
  try { if (Test-Path -LiteralPath $LocalPath) { $finalBytes = (Get-Item -LiteralPath $LocalPath).Length } } catch {}
  $secTot = [Math]::Max(0.1, $sw.Elapsed.TotalSeconds)
  $secStr = [string]::Format([Globalization.CultureInfo]::InvariantCulture, "{0:F1}", $secTot)
  $spdStr = [string]::Format([Globalization.CultureInfo]::InvariantCulture, "{0:F1}", ($finalBytes / 1048576.0 / $secTot))
  $finMb  = Format-MB $finalBytes
  if ($p.ExitCode -eq 0) {
    Write-NvxLog ("OK   [$StepTag] ${Label}: $finMb / $totMb MB ($secStr sn, $spdStr MB/s)")
  } else {
    Write-NvxLog ("HATA [$StepTag] $Label (rc=$($p.ExitCode), $finMb / $totMb MB, $secStr sn)")
    if ($outText) {
      foreach ($l in ($outText -split "`r?`n")) { if ($l.Trim()) { Write-NvxLog "     $l" } }
    }
  }
  return $p.ExitCode
}

function Invoke-AdbPushWithInfo {
  param([bool]$Apply, [string]$StepTag, [string]$Label, [string]$LocalPath, [string]$RemotePath)
  if (-not $Apply) {
    Write-NvxLog "DRYRUN: adb push $(Format-WinArg $LocalPath) $(Format-WinArg $RemotePath)"
    return 0
  }
  $totBytes = 0L
  try {
    if (Test-Path -LiteralPath $LocalPath -PathType Container) {
      $totBytes = ((Get-ChildItem -LiteralPath $LocalPath -Recurse -File | Measure-Object -Property Length -Sum).Sum)
    } elseif (Test-Path -LiteralPath $LocalPath) {
      $totBytes = (Get-Item -LiteralPath $LocalPath).Length
    }
  } catch {}
  $mbStr = Format-MB $totBytes
  Write-NvxLog "[$StepTag] Kopyalaniyor: $Label ($mbStr MB) - DEVAM EDIYOR (kabloyu cekmeyin)"
  Set-NvxTitle "E-Tab 4 [$StepTag $Label ($mbStr MB) - DEVAM EDIYOR - CEKMEYIN]"
  $sw = [Diagnostics.Stopwatch]::StartNew()
  $rc = Run-CmdStep $true "adb" @("push", $LocalPath, $RemotePath) -Live
  $secTot = [Math]::Max(0.1, $sw.Elapsed.TotalSeconds)
  $secStr = [string]::Format([Globalization.CultureInfo]::InvariantCulture, "{0:F1}", $secTot)
  $spdStr = [string]::Format([Globalization.CultureInfo]::InvariantCulture, "{0:F1}", ($totBytes / 1048576.0 / $secTot))
  if ($rc -eq 0) {
    Write-NvxLog "OK   [$StepTag] ${Label}: $mbStr MB ($secStr sn, $spdStr MB/s)"
  } else {
    Write-NvxLog "HATA [$StepTag] $Label kopyalanamadi (rc=$rc, $secStr sn)"
  }
  return $rc
}

function Invoke-AdbShellProgress {
  param([bool]$Apply, [string]$StepTag, [string]$Label, [string]$ShellCmd)
  if (-not $Apply) {
    Write-NvxLog "DRYRUN: adb shell $(Format-WinArg $ShellCmd)"
    return 0
  }
  Start-AdbServerSafe
  Write-NvxLog "[$StepTag] $Label - DEVAM EDIYOR (kabloyu cekmeyin)"
  Set-NvxTitle "E-Tab 4 [$StepTag $Label - DEVAM EDIYOR - CEKMEYIN]"
  Append-NvxLogOnly ("+ adb shell " + (Format-WinArg $ShellCmd))
  $psi = New-Object System.Diagnostics.ProcessStartInfo
  $psi.FileName = "adb"
  $psi.Arguments = "shell " + (Format-WinArg $ShellCmd)
  $psi.UseShellExecute = $false
  $psi.RedirectStandardOutput = $true
  $psi.RedirectStandardError  = $true
  $psi.StandardOutputEncoding = [Text.Encoding]::UTF8
  $psi.StandardErrorEncoding  = [Text.Encoding]::UTF8
  $sw = [Diagnostics.Stopwatch]::StartNew()
  $p = [System.Diagnostics.Process]::Start($psi)
  $errTask = $p.StandardError.ReadToEndAsync()
  $lineTask = $p.StandardOutput.ReadLineAsync()
  $spin = @("|", "/", "-", "\"); $si = 0
  $lastPos = -1L; $lastTot = 0L; $lastPct = -1; $logDec = 0
  $swStill = [Diagnostics.Stopwatch]::StartNew(); $warned = $false
  while ($true) {
    if ($lineTask.Wait(400)) {
      $line = $lineTask.Result
      if ($null -eq $line) { break }
      if ($line -match '^PROGRESS\s+(\d+)\s+(\d+)\s*$') {
        $newPos = [long]$matches[1]; $lastTot = [long]$matches[2]
        if ($newPos -ne $lastPos) { $swStill.Restart(); $warned = $false }
        $lastPos = $newPos
        if ($lastTot -gt 0) { $lastPct = [Math]::Min(100, [int][Math]::Floor($lastPos * 100.0 / $lastTot)) }
        # the live line is not logged: one log line per 10 %
        if ($lastTot -gt 0 -and [int][Math]::Floor($lastPct / 10) -gt $logDec) {
          $logDec = [int][Math]::Floor($lastPct / 10)
          Append-NvxLogOnly ("[$StepTag] ${Label}: %$lastPct (" + (Format-MB $lastPos) + " / " + (Format-MB $lastTot) + " MB, " + (Format-Elapsed $sw.Elapsed) + ")")
        }
      } elseif ($line -match '^STALL\s+\d+') {
        # device-side notice; the timer below shows the warning
      } elseif ($line -match '^SYNC\s') {
        Write-NvxLog "[$StepTag] $Label - tampon diske yaziliyor (sync), bekleyin..."
        $swStill.Restart()
      } elseif ($line.Trim()) {
        $swStill.Restart()
        Write-NvxLog $line
      }
      $lineTask = $p.StandardOutput.ReadLineAsync()
      continue
    }
    $el = Format-Elapsed $sw.Elapsed
    # watchdog: only warns, never stops a write (3 min without progress; steps without a
    # percentage, such as the 5-minute stock install, get 12 min)
    $stillMin = [int][Math]::Floor($swStill.Elapsed.TotalMinutes)
    $limit = if ($lastPos -ge 0) { 3 } else { 12 }
    if ($stillMin -ge $limit -and -not $warned) {
      $warned = $true
      Write-NvxLog ("UYARI: " + $stillMin + " dakikadir ilerleme yok (p9 SHA-256 geri-okuma dogrulamasi 10-15 dk sessiz surebilir). Kabloyu CEKMEYIN, pencereyi KAPATMAYIN. 20 dakika dolarsa ekranin fotografini cekin ve gunluk dosyasiyla destek isteyin: " + $env:NVX_LOG)
    }
    if ($lastPos -ge 0 -and $lastTot -gt 0) {
      $curMb = Format-MB $lastPos; $totMb = Format-MB $lastTot
      $sec = [Math]::Max(0.1, $sw.Elapsed.TotalSeconds)
      $spd = [string]::Format([Globalization.CultureInfo]::InvariantCulture, "{0:F1}", ($lastPos / 1048576.0 / $sec))
      Write-LiveStatus "[$StepTag] $Label | $curMb / $totMb MB (%$lastPct) | $spd MB/s | $el - DEVAM EDIYOR (kabloyu cekmeyin)"
      Set-NvxTitle "E-Tab 4 [$StepTag $Label %$lastPct - DEVAM EDIYOR - CEKMEYIN]"
    } else {
      $ch = $spin[$si % 4]; $si++
      Write-LiveStatus "[$StepTag] $Label $ch | $el - DEVAM EDIYOR (kabloyu cekmeyin)"
    }
  }
  $p.WaitForExit()
  Clear-LiveStatus
  $errText = $errTask.Result.Trim()
  if ($errText) {
    foreach ($l in ($errText -split "`r?`n")) { if ($l.Trim()) { Write-NvxLog $l } }
  }
  $secStr = [string]::Format([Globalization.CultureInfo]::InvariantCulture, "{0:F1}", $sw.Elapsed.TotalSeconds)
  Append-NvxLogOnly ("  -> [$StepTag] $Label exit=$($p.ExitCode) ($secStr sn)")
  return $p.ExitCode
}

function Show-Conn {
  Write-NvxLog ""
  if (-not (Get-Command adb -ErrorAction SilentlyContinue))      { Write-NvxLog "adb yok: platform-tools'u kur ve Path'e ekle (örn. C:\platform-tools)" }
  if (-not (Get-Command fastboot -ErrorAction SilentlyContinue)) { Write-NvxLog "fastboot yok: platform-tools'u kur ve Path'e ekle (örn. C:\platform-tools)" }
  Write-NvxLog "adb:"
  if (Get-Command adb -ErrorAction SilentlyContinue) {
    $ar = Invoke-WithTimeout 8 "adb" @("devices", "-l")
    if ($ar.Output) { foreach ($l in ($ar.Output -split "`r?`n")) { Write-NvxLog $l } }
  }
  Write-NvxLog "fastboot:"
  if (Get-Command fastboot -ErrorAction SilentlyContinue) {
    $fb = Invoke-WithTimeout 5 "fastboot" @("devices")
    if ($fb.Output) { foreach ($l in ($fb.Output -split "`r?`n")) { Write-NvxLog $l } }
  }
}

# ---------- install and RAM test ----------

function Invoke-Install {
  param([switch]$Apply, [switch]$RamTest, [switch]$Yes, [string]$Firmware = "", [string]$Backup = "")
  if ($RamTest) { $Apply = $true; $Yes = $true }
  if (-not $Backup) { $Backup = Join-Path $Script:Pkg ("backup-" + (Get-Date -Format "yyyyMMdd-HHmmss")) }

  Write-NvxLog "== 1/9 tools and checksums"
  foreach ($t in @("adb", "fastboot")) {
    if (-not (Get-Command $t -ErrorAction SilentlyContinue)) { Write-NvxLog "ERROR: $t not found (C:\platform-tools)"; return 1 }
  }
  if (-not (Test-Checksums $Script:Pkg -Log)) { Write-NvxLog "ERROR: SHA256SUMS check failed"; return 1 }
  if ($Firmware) {
    if (-not (Test-Checksums $Firmware -Log)) { Write-NvxLog "ERROR: firmware SHA256SUMS failed"; return 1 }
  } else {
    Write-NvxLog "WARNING: no --firmware: Wi-Fi and Bluetooth will not work"
  }

  if ($RamTest) { Write-NvxLog "== RAM test: nothing is written / RAM testi: hiçbir şey yazılmaz" }
  Write-NvxLog "== 2/9 confirmation"
  Write-NvxLog "This will ERASE all user data and write p5, p6, p8, p9. Old partitions go to $Backup."
  if ($Apply -and -not $Yes) {
    if (-not (Confirm-Yes "Type yes (or evet) to continue")) { Write-NvxLog "cancelled"; return 1 }
  }

  Write-NvxLog "== 3/9 start TWRP from RAM (nothing written yet)"
  $alreadyTwrp = ($Apply -and -not $RamTest -and ((Get-AdbState) -eq "recovery"))
  if ($alreadyTwrp) {
    Write-NvxLog "Tablet zaten TWRP (recovery) modunda; fastboot adımı atlanıyor."
    if (-not (Wait-TwrpReady)) { Write-NvxLog "ERROR: TWRP USB kararlı değil; hiçbir şey yazılmadı."; return 1 }
  } else {
    $bl02RamPath = Join-Path $Script:Pkg $Script:Bl02RamImg
    $twrpPath    = Join-Path $Script:Pkg $Script:TwrpImg
    $rc = Run-CmdStep $Apply "fastboot" @("boot", $bl02RamPath) 90
    if ($Apply) {
      if ($rc -ne 0) { Write-NvxLog "ERROR: fastboot boot $Script:Bl02RamImg failed (rc=$rc)"; return 1 }
      Write-NvxLog "waiting for the secondary boot loader (up to 60 s)..."
      if (-not (Wait-Bl02)) {
        Write-NvxLog "ERROR: BL02 did not appear in 60 s; nothing was written. / HATA: İkinci U-Boot BL02 60 sn'de görünmedi, tablete hiçbir şey yazılmadı. Güç tuşuna uzun basıp kapatın, Adım 2 ile fastboot'a alıp tekrar deneyin; günlük dosyasını gönderin."
        return 1
      }
    }
    $rc = Run-CmdStep $Apply "fastboot" @("boot", $twrpPath) 90
    if ($Apply) {
      if ($rc -ne 0) { Write-NvxLog "ERROR: fastboot boot $Script:TwrpImg failed (rc=$rc)"; return 1 }
      Write-NvxLog "waiting for TWRP (up to 120 s)..."
      if (-not (Wait-AdbState "recovery" 120)) {
        Write-NvxLog "ERROR: TWRP did not come up in 120 s; nothing was written. / HATA: TWRP 120 sn'de açılmadı, tablete hiçbir şey yazılmadı. Güç tuşuna uzun basıp kapatın, Adım 2'den tekrar deneyin; günlük dosyasını gönderin."
        return 1
      }
      if (-not (Wait-TwrpReady)) {
        Write-NvxLog "ERROR: TWRP USB connection dropped; nothing was written."
        return 1
      }
    }
  }
  $rc = Run-CmdStep $Apply "adb" @("push", $Script:DeviceScript, "/tmp/willow-twrp.sh")
  if ($Apply -and $rc -ne 0) { Write-NvxLog "ERROR: adb push willow-twrp.sh failed"; return 1 }

  $mmc = "mmcblkN"
  if ($Apply) {
    $det = Invoke-WithTimeout 15 "adb" @("shell", "sh", "/tmp/willow-twrp.sh", "detect")
    if ($det.ExitCode -eq 0 -and $det.Output) { $mmc = $det.Output.Trim() }
  }
  Write-NvxLog "eMMC: $mmc"
  if ($Apply -and $mmc -notmatch '^mmcblk[01]$') { Write-NvxLog "ERROR: eMMC layout check failed ($mmc)"; return 1 }
  if ($RamTest) {
    Write-NvxLog "RAM testi tamam: BL02 ve TWRP RAM'den açıldı, eMMC bulundu; tablete hiçbir şey yazılmadı. Tablet yeniden başlıyor."
    Invoke-WithTimeout 15 "adb" @("shell", "reboot") | Out-Null
    return 0
  }

  Write-NvxLog "== 4/9 backup to $Backup (p5, p6, p8 ~445 MB, p9 ~700 MB; birkaç dakika sürebilir)"
  if ($Apply) { [IO.Directory]::CreateDirectory($Backup) | Out-Null } else { Write-NvxLog "DRYRUN: mkdir `"$Backup`"" }
  foreach ($p in @(5, 6, 8, 9)) {
    $dst = Join-Path $Backup "p$p.img"
    $pBytes = if ($Apply) { Get-Etab4PartBytes $p } else { 0L }
    $rc = Invoke-AdbPullProgress $Apply "4/9" "Yedek p$p" "/dev/block/${mmc}p$p" $dst $pBytes
    if ($Apply -and $rc -ne 0) {
      Write-NvxLog "UYARI: backup pull p$p kesildi (rc=$rc); TWRP USB beklenip 1 kez yeniden deneniyor..."
      if ((Wait-AdbState "recovery" 30) -and (Wait-TwrpReady)) {
        $rc = Invoke-AdbPullProgress $Apply "4/9" "Yedek p$p" "/dev/block/${mmc}p$p" $dst $pBytes
      }
    }
    if ($Apply -and $rc -ne 0) { Write-NvxLog "ERROR: backup pull p$p failed"; return 1 }
  }
  if ($Apply) {
    $bsums = foreach ($p in @(5, 6, 8, 9)) { "$(Get-Sha256 (Join-Path $Backup "p$p.img"))  p$p.img" }
    Write-LinesLF (Join-Path $Backup "SHA256SUMS") $bsums
  }

  Write-NvxLog "== 5/9 format /data (no discard) and stage"
  if ((Invoke-AdbShellProgress $Apply "5/9" "/data bicimlendiriliyor" "sh /tmp/willow-twrp.sh format-data") -ne 0 -and $Apply) { return 1 }
  if ((Run-CmdStep $Apply "adb" @("shell", "sh /tmp/willow-twrp.sh stage")) -ne 0 -and $Apply) { return 1 }

  Write-NvxLog "== 6/9 copy images"
  foreach ($pair in @(
    @($Script:TwrpImg,   "/data/stage/twrp.img",   "TWRP imaji (twrp.img)"),
    @($Script:SystemImg, "/data/stage/system.img", "Sistem imaji (system.img)"),
    @($Script:BootImg,   "/data/stage/boot.img",   "Cekirdek imaji (boot.img)"),
    @($Script:Bl02Img,   "/data/stage/bl02.img",   "Onyukleyici (bl02.img)")
  )) {
    if ((Invoke-AdbPushWithInfo $Apply "6/9" $pair[2] (Join-Path $Script:Pkg $pair[0]) $pair[1]) -ne 0 -and $Apply) { return 1 }
  }
  if ($Firmware) {
    if ((Invoke-AdbPushWithInfo $Apply "6/9" "Wi-Fi/BT firmware (brcm)" (Join-Path $Firmware "brcm") "/data/stage/fw/brcm") -ne 0 -and $Apply) { return 1 }
    $mfc = Join-Path $Firmware "s5p-mfc.fw"
    if (Test-Path -LiteralPath $mfc) {
      if ((Invoke-AdbPushWithInfo $Apply "6/9" "Video firmware (s5p-mfc.fw)" $mfc "/data/stage/fw/s5p-mfc.fw") -ne 0 -and $Apply) { return 1 }
    }
  }

  Write-NvxLog "== 7/9 write and verify"
  if ((Invoke-AdbShellProgress $Apply "7/9" "p6 yaziliyor (twrp.img)"   "sh /tmp/willow-twrp.sh write /data/stage/twrp.img 6")   -ne 0 -and $Apply) { return 1 }
  if ((Invoke-AdbShellProgress $Apply "7/9" "p9 yaziliyor (system.img)" "sh /tmp/willow-twrp.sh write /data/stage/system.img 9") -ne 0 -and $Apply) { return 1 }
  if ($Firmware) {
    if ((Invoke-AdbShellProgress $Apply "7/9" "Firmware p9'a kopyalaniyor" "sh /tmp/willow-twrp.sh fw /data/stage/fw") -ne 0 -and $Apply) { return 1 }
  }
  if ((Invoke-AdbShellProgress $Apply "7/9" "p8 yedek boot yaziliyor"   "sh /tmp/willow-twrp.sh write /data/stage/boot.img 8 64") -ne 0 -and $Apply) { return 1 }
  if ((Invoke-AdbShellProgress $Apply "7/9" "p8 ana boot yaziliyor"     "sh /tmp/willow-twrp.sh write /data/stage/boot.img 8")    -ne 0 -and $Apply) { return 1 }
  if ((Invoke-AdbShellProgress $Apply "7/9" "p5 yaziliyor (bl02.img)"   "sh /tmp/willow-twrp.sh write /data/stage/bl02.img 5")   -ne 0 -and $Apply) { return 1 }

  Write-NvxLog "== 8/9 clean /data again"
  if ((Invoke-AdbShellProgress $Apply "8/9" "/data temizleniyor" "sh /tmp/willow-twrp.sh format-data") -ne 0 -and $Apply) { return 1 }

  Write-NvxLog "== 9/9 done. Keep $Backup (nvx.cmd restore --from-backup uses it)."
  Run-CmdStep $Apply "adb" @("shell", "reboot") | Out-Null
  if ($Apply -and -not $RamTest) {
    Set-NvxTitle "E-Tab 4 Kurulum [TAMAMLANDI - 9/9]"
    Show-NvxBanner "OK" "KURULUM TAMAMLANDI (9/9) - KABLOYU ARTIK CEKEBILIRSINIZ" @(
      "Tablet yeniden basliyor (ilk acilis 1-2 dakika surebilir).",
      "Yedek klasoru: $Backup (guvenli bir yerde saklayin)",
      "Gunluk: $env:NVX_LOG"
    )
  }
  return 0
}

# ---------- system update (nvx1.1): only p9, user data kept ----------

function Invoke-Update {
  param([switch]$Apply, [switch]$Yes, [string]$Firmware = "", [string]$Backup = "")
  if (-not $Backup) { $Backup = Join-Path $Script:Pkg ("backup-update-" + (Get-Date -Format "yyyyMMdd-HHmmss")) }

  Write-NvxLog "== 1/7 tools and checksums"
  foreach ($t in @("adb", "fastboot")) {
    if (-not (Get-Command $t -ErrorAction SilentlyContinue)) { Write-NvxLog "ERROR: $t not found (C:\platform-tools)"; return 1 }
  }
  if (-not (Test-Checksums $Script:Pkg -Log)) { Write-NvxLog "ERROR: SHA256SUMS check failed"; return 1 }
  if ($Firmware -and -not ((Test-Path -LiteralPath (Join-Path $Firmware "SHA256SUMS")) -and (Test-Checksums $Firmware))) {
    Write-NvxLog "firmware folder not verified: the firmware already in the tablet's system partition is reused"
    $Firmware = ""
  }

  Write-NvxLog "== 2/7 confirmation"
  Write-NvxLog "The system partition (p9) is replaced by $($Script:SystemImg) and boot (p8) by $($Script:BootImg)."
  Write-NvxLog "Apps, settings and photos (/data) are KEPT. Requires nvx1 or newer installed."
  Write-NvxLog "If Magisk / LiteGapps are installed, reinstall Magisk after booting (menu 4 -> Magisk or Magisk app)."
  Write-NvxLog "A copy of the old p9 and first 16 MiB of p8 is saved first to: $Backup"
  if ($Apply -and -not $Yes) {
    if (-not (Confirm-Yes "Type yes (or evet) to continue")) { Write-NvxLog "cancelled"; return 1 }
  }

  Write-NvxLog "== 3/7 start TWRP from RAM (nothing written yet)"
  if ($Apply -and ((Get-AdbState) -eq "recovery")) {
    Write-NvxLog "Tablet zaten TWRP (recovery) modunda; fastboot adımı atlanıyor."
    if (-not (Wait-TwrpReady)) { Write-NvxLog "ERROR: TWRP USB kararlı değil; hiçbir şey yazılmadı."; return 1 }
  } else {
    $rc = Run-CmdStep $Apply "fastboot" @("boot", (Join-Path $Script:Pkg $Script:Bl02RamImg)) 90
    if ($Apply) {
      if ($rc -ne 0) { Write-NvxLog "ERROR: fastboot boot $Script:Bl02RamImg failed (rc=$rc)"; return 1 }
      Write-NvxLog "waiting for the secondary boot loader (up to 60 s)..."
      if (-not (Wait-Bl02)) { Write-NvxLog "ERROR: BL02 did not appear in 60 s; nothing was written. / HATA: BL02 60 sn'de görünmedi, tablete hiçbir şey yazılmadı."; return 1 }
    }
    $rc = Run-CmdStep $Apply "fastboot" @("boot", (Join-Path $Script:Pkg $Script:TwrpImg)) 90
    if ($Apply) {
      if ($rc -ne 0) { Write-NvxLog "ERROR: fastboot boot $Script:TwrpImg failed (rc=$rc)"; return 1 }
      Write-NvxLog "waiting for TWRP (up to 120 s)..."
      if (-not (Wait-AdbState "recovery" 120)) { Write-NvxLog "ERROR: TWRP did not come up in 120 s; nothing was written. / HATA: TWRP 120 sn'de açılmadı, tablete hiçbir şey yazılmadı."; return 1 }
      if (-not (Wait-TwrpReady)) { Write-NvxLog "ERROR: TWRP USB connection dropped; nothing was written."; return 1 }
    }
  }
  $rc = Run-CmdStep $Apply "adb" @("push", $Script:DeviceScript, "/tmp/willow-twrp.sh")
  if ($Apply -and $rc -ne 0) { Write-NvxLog "ERROR: adb push willow-twrp.sh failed"; return 1 }
  $mmc = "mmcblkN"
  if ($Apply) {
    $det = Invoke-WithTimeout 15 "adb" @("shell", "sh", "/tmp/willow-twrp.sh", "detect")
    if ($det.ExitCode -eq 0 -and $det.Output) { $mmc = $det.Output.Trim() }
  }
  Write-NvxLog "eMMC: $mmc"
  if ($Apply -and $mmc -notmatch '^mmcblk[01]$') { Write-NvxLog "ERROR: eMMC layout check failed ($mmc)"; return 1 }

  Write-NvxLog "== 4/7 backup of the current system (p9, ~700 MB) and boot (p8, 16 MiB) to $Backup"
  if ($Apply) { [IO.Directory]::CreateDirectory($Backup) | Out-Null } else { Write-NvxLog "DRYRUN: mkdir `"$Backup`"" }
  $dst = Join-Path $Backup "p9.img"
  $dstP8 = Join-Path $Backup "p8.img"
  $pBytes = if ($Apply) { Get-Etab4PartBytes 9 } else { 0L }
  $rc = Invoke-AdbPullProgress $Apply "4/7" "Yedek p9" "/dev/block/${mmc}p9" $dst $pBytes
  if ($Apply -and $rc -ne 0) {
    Write-NvxLog "UYARI: backup pull p9 kesildi (rc=$rc); TWRP USB beklenip 1 kez yeniden deneniyor..."
    if ((Wait-AdbState "recovery" 30) -and (Wait-TwrpReady)) { $rc = Invoke-AdbPullProgress $Apply "4/7" "Yedek p9" "/dev/block/${mmc}p9" $dst $pBytes }
  }
  if ($Apply -and $rc -ne 0) { Write-NvxLog "ERROR: backup pull p9 failed; nothing was written"; return 1 }
  if ($Apply) {
    if ((Run-CmdStep $Apply "adb" @("shell", "dd if=/dev/block/${mmc}p8 of=/tmp/p8-bak.img bs=1048576 count=16")) -ne 0) { Write-NvxLog "ERROR: backup dd p8 failed"; return 1 }
    if ((Run-CmdStep $Apply "adb" @("pull", "/tmp/p8-bak.img", $dstP8)) -ne 0) { Write-NvxLog "ERROR: backup pull p8 failed"; return 1 }
    Run-CmdStep $Apply "adb" @("shell", "rm -f /tmp/p8-bak.img") | Out-Null
    Write-LinesLF (Join-Path $Backup "SHA256SUMS") @("$(Get-Sha256 $dst)  p9.img", "$(Get-Sha256 $dstP8)  p8.img")
  } else {
    Write-NvxLog "DRYRUN: adb pull /dev/block/${mmc}p8 `"$dstP8`""
  }

  Write-NvxLog "== 5/7 staging on /data WITHOUT formatting (needs 900 MB free) and firmware"
  if ((Run-CmdStep $Apply "adb" @("shell", "sh /tmp/willow-twrp.sh stage-keep 900")) -ne 0 -and $Apply) {
    Write-NvxLog "ERROR: not enough room on /data or /data does not mount; nothing was written"; return 1
  }
  if ($Firmware) {
    if ((Invoke-AdbPushWithInfo $Apply "5/7" "Wi-Fi/BT firmware (brcm)" (Join-Path $Firmware "brcm") "/data/stage/fw/brcm") -ne 0 -and $Apply) { return 1 }
    $mfc = Join-Path $Firmware "s5p-mfc.fw"
    if (Test-Path -LiteralPath $mfc) {
      if ((Invoke-AdbPushWithInfo $Apply "5/7" "Video firmware (s5p-mfc.fw)" $mfc "/data/stage/fw/s5p-mfc.fw") -ne 0 -and $Apply) { return 1 }
    }
  } else {
    if ((Run-CmdStep $Apply "adb" @("shell", "sh /tmp/willow-twrp.sh fw-save /data/stage/fw")) -ne 0 -and $Apply) {
      Run-CmdStep $Apply "adb" @("shell", "sh /tmp/willow-twrp.sh unstage") | Out-Null
      Write-NvxLog "ERROR: no firmware in the tablet's p9 and no verified firmware folder (menu 1 -> 1); nothing was written"; return 1
    }
  }

  Write-NvxLog "== 6/7 copy $($Script:SystemImg) and $($Script:BootImg)"
  if ((Invoke-AdbPushWithInfo $Apply "6/7" "Sistem imaji (system.img)" (Join-Path $Script:Pkg $Script:SystemImg) "/data/stage/system.img") -ne 0 -and $Apply) { return 1 }
  if ((Invoke-AdbPushWithInfo $Apply "6/7" "Cekirdek imaji (boot.img)" (Join-Path $Script:Pkg $Script:BootImg) "/data/stage/boot.img") -ne 0 -and $Apply) { return 1 }

  Write-NvxLog "== 7/7 write p9 + p8, verify, firmware, clean up"
  if ((Invoke-AdbShellProgress $Apply "7/7" "p9 yaziliyor (system.img)" "sh /tmp/willow-twrp.sh write /data/stage/system.img 9") -ne 0 -and $Apply) { return 1 }
  if ((Invoke-AdbShellProgress $Apply "7/7" "p8 yaziliyor (boot.img)" "sh /tmp/willow-twrp.sh write /data/stage/boot.img 8") -ne 0 -and $Apply) { return 1 }
  if ((Invoke-AdbShellProgress $Apply "7/7" "Firmware p9'a kopyalaniyor" "sh /tmp/willow-twrp.sh fw /data/stage/fw") -ne 0 -and $Apply) { return 1 }
  if ((Run-CmdStep $Apply "adb" @("shell", "sh /tmp/willow-twrp.sh unstage")) -ne 0 -and $Apply) { return 1 }
  Write-NvxLog "Backup of the old p9 and p8 (16 MiB): $Backup"
  Write-NvxLog "NOTE: If Magisk + LiteGapps were installed, reinstall Magisk after reboot (menu 4 -> Magisk or Magisk app)."
  Run-CmdStep $Apply "adb" @("shell", "reboot") | Out-Null
  if ($Apply) {
    Set-NvxTitle "E-Tab 4 Guncelleme [TAMAMLANDI - 7/7]"
    Show-NvxBanner "OK" "GUNCELLEME TAMAMLANDI (7/7) - KABLOYU ARTIK CEKEBILIRSINIZ" @(
      "Tablet yeniden basliyor; ilk acilis uygulamalari hazirladigi icin 2-5 dakika surebilir.",
      "Veriler ve uygulamalar korundu. Magisk kuruluysa acilista Magisk'i yeniden yukleyin.",
      "Eski p9 ve p8 yedegi: $Backup",
      "Gunluk: $env:NVX_LOG"
    )
  }
  return 0
}

# ---------- restore (from backup or stock Android 4.2.2) ----------

function Invoke-Restore {
  param([string]$FromBackup = "", [string]$StockZip = "", [switch]$Apply, [switch]$Yes)
  $mode = if ($FromBackup) { "backup" } elseif ($StockZip) { "stock" } else { "" }
  if (-not $mode) { Write-NvxLog "usage: nvx.cmd restore (--from-backup DIR | --stock-zip ZIP) [--apply]"; return 2 }
  foreach ($t in @("adb", "fastboot")) {
    if (-not (Get-Command $t -ErrorAction SilentlyContinue)) { Write-NvxLog "ERROR: $t not found (C:\platform-tools)"; return 1 }
  }
  if (-not (Test-Checksums $Script:Pkg -Log)) { Write-NvxLog "ERROR: package SHA256SUMS check failed"; return 1 }
  if ($mode -eq "backup") {
    if (Test-Path -LiteralPath (Join-Path $FromBackup "SHA256SUMS")) {
      if (-not (Test-Checksums $FromBackup -Log)) { Write-NvxLog "ERROR: backup SHA256SUMS check failed"; return 1 }
    }
    foreach ($p in @(5, 6, 8, 9)) {
      if (-not (Test-Path -LiteralPath (Join-Path $FromBackup "p$p.img"))) {
        Write-NvxLog "ERROR: $(Join-Path $FromBackup "p$p.img") missing"; return 1
      }
    }
  } else {
    if (-not (Test-Path -LiteralPath $StockZip)) { Write-NvxLog "ERROR: $StockZip missing"; return 1 }
  }
  if ($Apply -and -not $Yes) {
    Write-NvxLog "Tablettaki TUM veriler (/data) silinecek. / ALL data on the tablet (/data) will be erased."
    if (-not (Confirm-Yes "Type yes (or evet) to write the tablet")) { Write-NvxLog "cancelled"; return 1 }
  }

  Write-NvxLog "== TWRP from RAM (nothing written yet)"
  $st = Get-AdbState
  if ($Apply -and $st -eq "device") {
    # started from Android: move to fastboot first, as the install does
    if ((Step-Fastboot) -ne 0) { Write-NvxLog "ERROR: tablet not in fastboot; nothing was written. / HATA: Tablet fastboot'a gecmedi, hicbir sey yazilmadi."; return 1 }
    $st = Get-AdbState
  }
  if ($st -ne "recovery") {
    $bl02Up = $false
    if ($Apply) {
      $gv = Invoke-WithTimeout 5 "fastboot" @("getvar", "nvj-version")
      if (Test-ContainsIgnoreCase $gv.Output 'BL02') { $bl02Up = $true }
    }
    if (-not $bl02Up) {
      Run-CmdStep $Apply "fastboot" @("boot", (Join-Path $Script:Pkg $Script:Bl02RamImg)) 90 | Out-Null
      if ($Apply -and -not (Wait-Bl02)) {
        Write-NvxLog "ERROR: BL02 did not appear in 60 s; nothing was written. / HATA: İkinci U-Boot BL02 60 sn'de görünmedi, tablete hiçbir şey yazılmadı. Güç tuşuna uzun basıp kapatın, Adım 2 ile fastboot'a alıp tekrar deneyin; günlük dosyasını gönderin."
        return 1
      }
    }
    Run-CmdStep $Apply "fastboot" @("boot", (Join-Path $Script:Pkg $Script:TwrpImg)) 90 | Out-Null
    if ($Apply -and -not (Wait-AdbState "recovery" 120)) {
      Write-NvxLog "ERROR: TWRP did not come up in 120 s; nothing was written. / HATA: TWRP 120 sn'de açılmadı, tablete hiçbir şey yazılmadı. Güç tuşuna uzun basıp kapatın, Adım 2'den tekrar deneyin; günlük dosyasını gönderin."
      return 1
    }
  }
  if ($Apply -and -not (Wait-TwrpReady)) { Write-NvxLog "ERROR: TWRP USB connection dropped; nothing was written."; return 1 }

  Run-CmdStep $Apply "adb" @("push", $Script:DeviceScript, "/tmp/willow-twrp.sh") | Out-Null
  $mmc = "mmcblk1"
  if ($Apply) {
    $det = Invoke-WithTimeout 15 "adb" @("shell", "sh", "/tmp/willow-twrp.sh", "detect")
    if ($det.ExitCode -eq 0 -and $det.Output) { $mmc = $det.Output.Trim() }
  }
  Write-NvxLog "eMMC: $mmc"
  if ($mmc -notmatch '^mmcblk[01]$') { Write-NvxLog "ERROR: eMMC layout check failed ($mmc)"; return 1 }

  if ($mode -eq "backup") {
    # /tmp is only ~499 MB tmpfs while p9.img is 700 MB; stage on /data/nvx-restore (13 GB)
    if ((Run-CmdStep $Apply "adb" @("shell", "sh /tmp/willow-twrp.sh restore-stage")) -ne 0 -and $Apply) { return 1 }
    foreach ($p in @(9, 8, 6, 5)) {
      if ((Invoke-AdbPushWithInfo $Apply "3/5" "Yedek p$p.img kopyalaniyor" (Join-Path $FromBackup "p$p.img") "/data/nvx-restore/r.img") -ne 0 -and $Apply) { return 1 }
      if ((Invoke-AdbShellProgress $Apply "3/5" "p$p yedekten yaziliyor" "sh /tmp/willow-twrp.sh write /data/nvx-restore/r.img $p && rm -f /data/nvx-restore/r.img") -ne 0 -and $Apply) { return 1 }
    }
    Run-CmdStep $Apply "adb" @("shell", "rmdir /data/nvx-restore 2>/dev/null || true") | Out-Null
    # p10 still holds Android 10 data in an ext4 the stock 3.0 kernel cannot mount, and MISC may
    # hold a recovery command: format p10 for stock and clear MISC (audit finding 3)
    if ((Invoke-AdbShellProgress $Apply "4/5" "/data stok icin bicimlendiriliyor, MISC temizleniyor" "sh /tmp/willow-twrp.sh clean-after-restore") -ne 0 -and $Apply) { return 1 }
  } else {
    $sz = Join-Path $env:TEMP "etab4-stock.zip"
    try { Invoke-PrepareStockZip -Zip $StockZip -Out $sz -Mmc $mmc }
    catch { Write-NvxLog "ERROR: could not prepare the stock zip: $($_.Exception.Message)"; return 1 }
    try {
      if ((Invoke-AdbPushWithInfo $Apply "3/5" "Stok Android 4.2.2 zip" $sz "/tmp/stock.zip") -ne 0 -and $Apply) { return 1 }
      if ((Invoke-AdbShellProgress $Apply "3/5" "Stok Android 4.2.2 kuruluyor (~5 dk)" "sh /tmp/willow-twrp.sh stock /tmp/stock.zip") -ne 0 -and $Apply) { return 1 }
      Run-CmdStep $Apply "adb" @("shell", "rm -f /tmp/stock.zip") | Out-Null
    } finally { Remove-Item -Force -LiteralPath $sz -ErrorAction SilentlyContinue }
  }

  Run-CmdStep $Apply "adb" @("shell", "reboot") | Out-Null
  if ($mode -eq "stock") {
    Write-NvxLog "The tablet starts stock Android 4.2.2. On that first start stock Android replaces TWRP with the"
    Write-NvxLog "stock recovery. To install this project again: USB debugging on, adb reboot fastboot, nvx.cmd."
  }
  if ($Apply) {
    Set-NvxTitle "E-Tab 4 Geri Donus [TAMAMLANDI]"
    Show-NvxBanner "OK" "GERI DONUS TAMAMLANDI - KABLOYU ARTIK CEKEBILIRSINIZ" @(
      "Tablet yeniden basliyor.",
      "Gunluk: $env:NVX_LOG"
    )
  }
  return 0
}

# ---------- optional Magisk + LiteGapps ----------

function Test-MagiskActive {
  $r = Invoke-WithTimeout 8 "adb" @("shell", "magisk -v 2>/dev/null")
  if ($r.ExitCode -eq 0 -and $r.Output -match 'MAGISK') { return $r.Output.Trim() }
  return ""
}

function Invoke-Magisk {
  param([string]$Apk = "", [string]$LiteGapps = "")
  if ($LiteGapps -and -not (Test-Path -LiteralPath $LiteGapps)) {
    Write-NvxLog "ERROR: $LiteGapps missing"; return 1
  }
  $st = Get-AdbState
  if ($st -ne "device") { Write-NvxLog "ERROR: tablet not in Android with USB debugging"; return 1 }

  $activeMagisk = Test-MagiskActive
  if ($activeMagisk) {
    Write-NvxLog "Magisk zaten aktif ($activeMagisk); 1/4-3/4 adimlari atlaniyor."
  } else {
    if (-not $Apk -or -not (Test-Path -LiteralPath $Apk)) {
      Write-NvxLog "usage: nvx.cmd magisk Magisk-vXX.apk [--litegapps ZIP]"; return 2
    }

    Write-NvxLog "== 1/4 Magisk app and boot.img"
    if ((Run-CmdStep $true "adb" @("install", "-r", "-g", $Apk)) -ne 0) { return 1 }
    Invoke-WithTimeout 10 "adb" @("shell", "pm grant com.topjohnwu.magisk android.permission.READ_EXTERNAL_STORAGE 2>/dev/null; pm grant com.topjohnwu.magisk android.permission.WRITE_EXTERNAL_STORAGE 2>/dev/null") | Out-Null
    Run-CmdStep $true "adb" @("shell", "rm -f /sdcard/Download/magisk_patched-*.img") | Out-Null
    if ((Invoke-AdbPushWithInfo $true "1/4" "Cekirdek (boot.img)" (Join-Path $Script:Pkg $Script:BootImg) "/sdcard/Download/boot.img") -ne 0) { return 1 }
    Write-NvxLog 'On the tablet: open Magisk, next to "Magisk" tap Install, "Select and Patch a File",'
    Write-NvxLog 'Download, boot.img, LET''S GO. Waiting for "All done" (up to 10 minutes)...'
    $remote = ""
    $swWait = [Diagnostics.Stopwatch]::StartNew()
    for ($i = 1; $i -le 300; $i++) {
      Write-LiveStatus ("[1/4] Tablet uzerinde Magisk yamasi bekleniyor... " + (Format-Elapsed $swWait.Elapsed) + " / 10:00 - DEVAM EDIYOR")
      Set-NvxTitle ("E-Tab 4 Magisk [1/4 Yama bekleniyor " + (Format-Elapsed $swWait.Elapsed) + "]")
      $lsRes = Invoke-WithTimeout 10 "adb" @("shell", "ls /sdcard/Download/magisk_patched-*.img 2>/dev/null")
      $cand = @(($lsRes.Output -split "`r?`n") | Where-Object { $_ -match 'magisk_patched-.*\.img' }) | Select-Object -Last 1
      if ($cand) { $remote = $cand.Trim(); break }
      Start-Sleep -Seconds 2
    }
    Clear-LiveStatus
    if (-not $remote) { Write-NvxLog "ERROR: no patched image appeared; nothing was written"; return 1 }
    Start-Sleep -Seconds 3
    $m = Join-Path $env:TEMP "magisk_patched.img"
    if ((Invoke-AdbPullProgress $true "1/4" "Yamali boot indiriliyor" $remote $m 10485760L) -ne 0) { return 1 }
    $hdr = [Text.Encoding]::ASCII.GetString([IO.File]::ReadAllBytes($m)[0..7])
    if ($hdr -ne "ANDROID!") { Remove-Item -Force -LiteralPath $m -ErrorAction SilentlyContinue; Write-NvxLog "ERROR: patched image looks wrong; nothing was written"; return 1 }

    Write-NvxLog "== 2/4 write p8 from TWRP"
    Run-CmdStep $true "adb" @("reboot", "recovery") | Out-Null
    if (-not (Wait-AdbState "recovery" 120)) { Write-NvxLog "ERROR: TWRP did not come up; nothing was written"; return 1 }
    if (-not (Wait-TwrpReady)) { Write-NvxLog "ERROR: TWRP USB connection dropped; nothing was written"; return 1 }
    Run-CmdStep $true "adb" @("push", $Script:DeviceScript, "/tmp/willow-twrp.sh") | Out-Null
    Run-CmdStep $true "adb" @("push", $m, "/tmp/m.img") -Live | Out-Null
    $rc = Invoke-AdbShellProgress $true "2/4" "p8 Magisk boot yaziliyor" "sh /tmp/willow-twrp.sh write /tmp/m.img 8"
    Remove-Item -Force -LiteralPath $m -ErrorAction SilentlyContinue
    if ($rc -ne 0) { return 1 }
    Run-CmdStep $true "adb" @("shell", "reboot") | Out-Null

    Write-NvxLog "== 3/4 wait for Android"
    if (-not (Wait-AdbState "device" 180)) { Write-NvxLog "ERROR: Android did not come up in 180 s. Check the tablet screen; send the log."; return 1 }
    $swBoot = [Diagnostics.Stopwatch]::StartNew()
    for ($bi = 1; $bi -le 60; $bi++) {
      Write-LiveStatus ("[3/4] Android acilisi bekleniyor... " + (Format-Elapsed $swBoot.Elapsed) + " / 02:00 - DEVAM EDIYOR")
      $bc = Invoke-WithTimeout 5 "adb" @("shell", "getprop", "sys.boot_completed")
      if ($bc.ExitCode -eq 0 -and $bc.Output.Trim() -eq "1") { break }
      Start-Sleep -Seconds 2
    }
    for ($wi = 1; $wi -le 10; $wi++) {
      Write-LiveStatus ("[3/4] Magisk servisi hazirlaniyor... ${wi}/10 sn - DEVAM EDIYOR")
      Start-Sleep -Seconds 1
    }
    Clear-LiveStatus
    Run-CmdStep $true "adb" @("shell", "magisk -v 2>/dev/null || echo Magisk not active") | Out-Null
  }

  Write-NvxLog "== 4/4 Google apps (optional)"
  if (-not $LiteGapps) {
    if ($activeMagisk) {
      Set-NvxTitle "E-Tab 4 Magisk [TAMAMLANDI]"
      Show-NvxBanner "OK" "MAGISK ZATEN AKTIF ($activeMagisk)" @("Gunluk: $env:NVX_LOG")
    } else {
      Write-NvxLog "skipped, no --litegapps"
      Set-NvxTitle "E-Tab 4 Magisk [TAMAMLANDI]"
      Show-NvxBanner "OK" "MAGISK KURULUMU TAMAMLANDI" @("Gunluk: $env:NVX_LOG")
    }
    return 0
  }
  if ((Invoke-AdbPushWithInfo $true "4/4" "LiteGapps paketi" $LiteGapps "/sdcard/Download/litegapps.zip") -ne 0) { return 1 }
  if (-not (Wait-ShellSu) -or (Invoke-AdbShellProgress $true "4/4" "LiteGapps modulu kuruluyor" "su -c 'magisk --install-module /sdcard/Download/litegapps.zip'") -ne 0) {
    Write-NvxLog "HATA: LiteGapps modulu kurulamadi (Shell root izni yok ya da modul hatasi)."
    Write-NvxLog "litegapps.zip tablete kopyalandi (/sdcard/Download/litegapps.zip). Elle 15 sn'de kurmak icin:"
    Write-NvxLog "  Tablette Magisk -> Moduller -> Depolamadan yukle -> Download -> litegapps.zip -> Yeniden baslat"
    return 1
  }
  Run-CmdStep $true "adb" @("shell", "rm -f /sdcard/Download/litegapps.zip") | Out-Null
  Run-CmdStep $true "adb" @("shell", "reboot") | Out-Null
  Write-NvxLog "Restarting. Then register the device: see README, Google apps."
  Set-NvxTitle "E-Tab 4 Magisk + LiteGapps [TAMAMLANDI]"
  Show-NvxBanner "OK" "MAGISK VE LITEGAPPS KURULUMU TAMAMLANDI" @(
    "Tablet yeniden basliyor.",
    "Sonraki adim: README > Google apps (GSF kimligi kaydi).",
    "Gunluk: $env:NVX_LOG"
  )
  return 0
}

# ---------- menu workflow helpers ----------

function Ensure-StockZip {
  if ($Script:StockZipPath) { return $true }
  Write-Host "Resmî stok zip'i seç: Yandan_sarjli_etab4.zip ya da içindeki fatihVE_mehmet-ota-...zip"
  Write-Host "(yoksa indir: $Script:UrlStock)"
  $f = Select-PathDialog -Title "Resmî stok zip"
  if (-not $f) { return $false }
  if (-not (Test-ArchiveFile $f)) { return $false }
  if (Test-StartsWithIgnoreCase ([IO.Path]::GetFileName($f)) "fatihVE_mehmet-ota-") { $Script:StockZipPath = $f; return $true }
  $dl = Join-Path $Script:Pkg "downloads"
  [IO.Directory]::CreateDirectory($dl) | Out-Null
  Add-Type -AssemblyName System.IO.Compression.FileSystem
  $z = [IO.Compression.ZipFile]::OpenRead($f)
  try {
    $e = $z.Entries | Where-Object { (Test-ContainsIgnoreCase $_.Name "fatihVE") -and (Test-EndsWithIgnoreCase $_.Name "-signed.zip") } | Select-Object -First 1
    if (-not $e) { Write-Host "Bu zip'in içinde fatihVE_mehmet-ota-...zip yok."; return $false }
    $o = Join-Path $dl $e.Name
    [IO.Compression.ZipFileExtensions]::ExtractToFile($e, $o, $true)
    $Script:StockZipPath = $o
    return $true
  } finally { $z.Dispose() }
}

function Step-Firmware {
  $rc = Invoke-ExtractFirmware -Out $Script:FwDir
  if ($rc -ne 3) { return $rc }
  if (-not (Ensure-StockZip)) { return 1 }
  return (Invoke-ExtractFirmware -Zip $Script:StockZipPath -Out $Script:FwDir)
}

function Step-UsbCheck {
  if ((Invoke-UsbFix -Check) -eq 0) { return 0 }
  Write-Host "USB sürücü düzeltmesi henüz yapılmamış; şimdi çalışıyor (yönetici izni sorulursa Evet deyin)."
  return (Invoke-UsbFix -Quiet)
}

function Step-Fastboot {
  Show-Conn
  $wait = 3
  if ((Get-AdbState) -eq "device") {
    if (Confirm-Yes "Tablet Android'de. Fastboot'a geçirilsin mi (adb reboot fastboot)? [e/h]") {
      Run-CmdStep $true "adb" @("reboot", "fastboot") | Out-Null
      $wait = 40
      Write-NvxLog "Tablet fastboot'a geçiyor, en çok 40 saniye bekleniyor..."
    }
  }
  if (Wait-Fastboot $wait) { return 0 }
  Write-Host "Tablet fastboot'ta görünmüyor."
  Write-Host " - Stok Android 4.2.2'de fastboot'a tuşla girilmez: Ayarlar'da USB hata ayıklamayı açın, USB izin"
  Write-Host "   sorusunu onaylayın, Adım 2'yi tekrar seçin (betik adb reboot fastboot yapar)."
  Write-Host " - nvx1 kuruluysa: tablet kapalıyken Ses Kısma basılı + Güç -> BOOT MENU -> Fastboot."
  Write-Host " - Fastboot ekranı açık ama burada görünmüyorsa: Windows bu tableti (USB 18D1:0002, `"Android 1.0`") tanımıyor."
  Write-Host "   Önce Zadig ile `"Android 1.0`" için WinUSB kurun (README: USB sürücü), sonra USB düzeltmesini çalıştırın."
  if (Confirm-Yes "USB sürücü düzeltmesi (Kurulum menüsü 6, yönetici izni ister) şimdi çalıştırılsın mı? [e/h]") {
    Invoke-UsbFix -Quiet | Out-Null
    if (Wait-Fastboot 5) { return 0 }
  }
  return 1
}

function Show-InstallMenu {
  while ($true) {
    Write-Host ""
    Write-Host "KURULUM"
    Write-Host " 1  Adım 1: Firmware (Wi-Fi, Bluetooth, video): hazır ve doğrulanmışsa onu kullanır, yoksa resmî zip'ten çıkarır"
    Write-Host " 2  Adım 2: Tableti fastboot moduna al ve gör"
    Write-Host " 3  Adım 3: Kuru çalıştırma (hiçbir şey yazmaz)"
    Write-Host " 4  Adım 4: Kur (tabletteki her şey silinir, onay sorar)"
    Write-Host " 5  Hepsini sırayla"
    Write-Host " 6  USB sürücü düzeltmesi (Windows; fastboot tableti görmüyorsa, yönetici izni ister)"
    Write-Host " 7  Yalnız sistemi güncelle (nvx1 kuruluysa; uygulamalar ve veriler korunur, onay sorar)"
    Write-Host " 0  Geri"
    $c = Read-Choice "Seçim"
    if ($null -eq $c -or $c -eq "0") { return }
    switch ($c) {
      "1" { Step-Firmware | Out-Null; Pause-Menu }
      "2" { Step-Fastboot | Out-Null; Pause-Menu }
      "3" { Invoke-Install -Firmware $Script:FwDir | Out-Null; Pause-Menu }
      "4" {
        Step-UsbCheck | Out-Null
        $irc = Invoke-Install -Firmware $Script:FwDir -Apply
        if ($irc -ne 0) {
          Set-NvxTitle "E-Tab 4 Kurulum [HATA]"
          Show-NvxBanner "ERR" "KURULUM TAMAMLANAMADI (HATA)" @("Ayrintilar ve gunluk: $env:NVX_LOG")
        }
        Pause-Menu
        Set-NvxTitle "E-Tab 4 Android 10 Go"
      }
      "5" {
        if ((Step-Firmware) -eq 0 -and (Step-Fastboot) -eq 0 -and (Invoke-Install -Firmware $Script:FwDir) -eq 0) {
          Step-UsbCheck | Out-Null
          $irc = Invoke-Install -Firmware $Script:FwDir -Apply
          if ($irc -ne 0) {
            Set-NvxTitle "E-Tab 4 Kurulum [HATA]"
            Show-NvxBanner "ERR" "KURULUM TAMAMLANAMADI (HATA)" @("Ayrintilar ve gunluk: $env:NVX_LOG")
          }
        }
        Pause-Menu
        Set-NvxTitle "E-Tab 4 Android 10 Go"
      }
      "6" { Invoke-UsbFix -Quiet | Out-Null; Pause-Menu }
      "7" {
        if ((Step-Fastboot) -eq 0 -and (Invoke-Update -Firmware $Script:FwDir) -eq 0) {
          Step-UsbCheck | Out-Null
          $urc = Invoke-Update -Firmware $Script:FwDir -Apply
          if ($urc -ne 0) {
            Set-NvxTitle "E-Tab 4 Guncelleme [HATA]"
            Show-NvxBanner "ERR" "GUNCELLEME TAMAMLANAMADI (HATA)" @("Ayrintilar ve gunluk: $env:NVX_LOG")
          }
        }
        Pause-Menu
        Set-NvxTitle "E-Tab 4 Android 10 Go"
      }
    }
  }
}

function Show-VerifyMenu {
  while ($true) {
    Write-Host ""
    Write-Host "DOĞRULAMA"
    Write-Host " 1  Paket dosyaları (imajlar ve betikler, SHA256SUMS ile)"
    Write-Host " 2  İndirdiğim yayın dosyasının sha256'sı (zip ya da tar.xz; yayın sayfasındakiyle karşılaştır)"
    Write-Host " 3  Bir arşivi test et (zip, apk, rar)"
    Write-Host " 4  Çıkarılan firmware (fw klasörü)"
    Write-Host " 0  Geri"
    $c = Read-Choice "Seçim"
    if ($null -eq $c -or $c -eq "0") { return }
    switch ($c) {
      "1" { Invoke-Verify -Package | Out-Null; Pause-Menu }
      "2" { $f = Select-PathDialog -Title "İndirdiğin yayın dosyası (zip ya da tar.xz)"; if ($f) { Invoke-Verify -Hash $f | Out-Null }; Pause-Menu }
      "3" { $f = Select-PathDialog -Title "Test edilecek arşiv"; if ($f) { Invoke-Verify -Archive $f | Out-Null }; Pause-Menu }
      "4" { Invoke-Verify -Fw | Out-Null; Pause-Menu }
    }
  }
}

function Show-TestMenu {
  while ($true) {
    Write-Host ""
    Write-Host "TEST"
    Write-Host " 1  Bağlantı testi (adb ve fastboot tableti görüyor mu)"
    Write-Host " 2  Kuru çalıştırma (kurulum, hiçbir şey yazmaz)"
    Write-Host " 3  RAM testi: BL02 + TWRP RAM'den açılır, eMMC bulunur, hiçbir şey yazılmaz"
    Write-Host " 0  Geri"
    $c = Read-Choice "Seçim"
    if ($null -eq $c -or $c -eq "0") { return }
    switch ($c) {
      "1" { Show-Conn; Pause-Menu }
      "2" { Invoke-Install -Firmware $Script:FwDir | Out-Null; Pause-Menu }
      "3" { Invoke-Install -RamTest | Out-Null; Pause-Menu }
    }
  }
}

function Show-OptMenu {
  while ($true) {
    Write-Host ""
    Write-Host "İSTEĞE BAĞLI (tablet bu projenin Android'inde, USB hata ayıklama açık)"
    Write-Host " 1  Root: Magisk"
    Write-Host " 2  Root + Google uygulamaları: Magisk + LiteGapps"
    Write-Host " 3  Google Play kaydı için GSF kimliğini göster"
    Write-Host " 0  Geri"
    $c = Read-Choice "Seçim"
    if ($null -eq $c -or $c -eq "0") { return }
    switch ($c) {
      "1" {
        $activeMagisk = if ((Get-AdbState) -eq "device") { Test-MagiskActive } else { "" }
        if ($activeMagisk) {
          Invoke-Magisk | Out-Null
        } else {
          if (-not $Script:MagiskPath) { $f = Select-PathDialog -Title "Magisk APK (Magisk-v*.apk)"; if ($f -and (Test-ArchiveFile $f)) { $Script:MagiskPath = $f } }
          if ($Script:MagiskPath) {
            $mrc = Invoke-Magisk -Apk $Script:MagiskPath
            if ($mrc -ne 0) {
              Set-NvxTitle "E-Tab 4 Magisk [HATA]"
              Show-NvxBanner "ERR" "MAGISK ISLEMI TAMAMLANAMADI (HATA)" @("Ayrintilar ve gunluk: $env:NVX_LOG")
            }
          }
        }
        Pause-Menu
        Set-NvxTitle "E-Tab 4 Android 10 Go"
      }
      "2" {
        $activeMagisk = if ((Get-AdbState) -eq "device") { Test-MagiskActive } else { "" }
        if (-not $activeMagisk -and -not $Script:MagiskPath) {
          $f = Select-PathDialog -Title "Magisk APK (Magisk-v*.apk)"
          if ($f -and (Test-ArchiveFile $f)) { $Script:MagiskPath = $f }
        }
        if (-not $Script:LiteGappsPath) { $f = Select-PathDialog -Title "LiteGapps zip"; if ($f -and (Test-ArchiveFile $f)) { $Script:LiteGappsPath = $f } }
        if (($activeMagisk -or $Script:MagiskPath) -and $Script:LiteGappsPath) {
          $mrc = Invoke-Magisk -Apk $Script:MagiskPath -LiteGapps $Script:LiteGappsPath
          if ($mrc -ne 0) {
            Set-NvxTitle "E-Tab 4 Magisk + LiteGapps [HATA]"
            Show-NvxBanner "ERR" "MAGISK / LITEGAPPS TAMAMLANAMADI (HATA)" @("Ayrintilar ve gunluk: $env:NVX_LOG")
          }
        }
        Pause-Menu
        Set-NvxTitle "E-Tab 4 Android 10 Go"
      }
      "3" {
        if (Wait-ShellSu) { Run-CmdStep $true "adb" @("shell", "su -c 'strings /data/data/com.google.android.gsf/databases/gservices.db | grep android_id'") | Out-Null }
        Write-Host "android_id'nin arkasındaki rakamları https://www.google.com/android/uncertified sayfasına yaz."
        Write-Host "Bu numara size özeldir: ekran görüntüsünü ya da numarayı kimseyle paylaşmayın (günlükte gizlenir)."
        Write-Host "Kayıt bitince Magisk -> Süper kullanıcı -> Kabuk (Shell) iznini geri alın."
        Pause-Menu
      }
    }
  }
}

function Show-RestoreMenu {
  while ($true) {
    Write-Host ""
    Write-Host "GERİ DÖNÜŞ (tablet fastboot'ta ya da TWRP'de)"
    Write-Host " 1  Kurulumdan önceki yedeğe dön (backup-... klasörü)"
    Write-Host " 2  Stok Android 4.2.2'ye dön (veri silinir)"
    Write-Host " 3  USB sürücü düzeltmesini geri al (Windows, yönetici izni ister)"
    Write-Host " 0  Geri"
    $c = Read-Choice "Seçim"
    if ($null -eq $c -or $c -eq "0") { return }
    switch ($c) {
      "1" {
        $f = Select-PathDialog -Title "Yedek klasörü (backup-...)" -Dir
        if ($f -and (Invoke-Restore -FromBackup $f) -eq 0) {
          if ((Invoke-Restore -FromBackup $f -Apply) -ne 0) {
            Set-NvxTitle "E-Tab 4 Geri Donus [HATA]"
            Show-NvxBanner "ERR" "GERI DONUS TAMAMLANAMADI (HATA)" @("Ayrintilar ve gunluk: $env:NVX_LOG")
          }
        }
        Pause-Menu
        Set-NvxTitle "E-Tab 4 Android 10 Go"
      }
      "2" {
        if ((Ensure-StockZip) -and (Invoke-Restore -StockZip $Script:StockZipPath) -eq 0) {
          if ((Invoke-Restore -StockZip $Script:StockZipPath -Apply) -ne 0) {
            Set-NvxTitle "E-Tab 4 Geri Donus [HATA]"
            Show-NvxBanner "ERR" "STOK GERI DONUS TAMAMLANAMADI (HATA)" @("Ayrintilar ve gunluk: $env:NVX_LOG")
          }
        }
        Pause-Menu
        Set-NvxTitle "E-Tab 4 Android 10 Go"
      }
      "3" { Invoke-UsbFix -Undo -Quiet | Out-Null; Pause-Menu }
    }
  }
}

function Show-MainMenu {
  while ($true) {
    Write-Host ""
    Write-Host "E-Tab 4 Android 10 Go  (paket: $Script:Pkg)"
    Write-Host "Günlük (kurulum/geri dönüş çıktısı): $env:NVX_LOG"
    Write-Host " 1  Kurulum"
    Write-Host " 2  Doğrulama"
    Write-Host " 3  Test"
    Write-Host " 4  İsteğe bağlı: root ve Google uygulamaları"
    Write-Host " 5  Geri dönüş"
    Write-Host " 0  Çıkış"
    $c = Read-Choice "Seçim"
    if ($null -eq $c -or $c -eq "0") { return 0 }
    switch ($c) {
      "1" { Show-InstallMenu }
      "2" { Show-VerifyMenu }
      "3" { Show-TestMenu }
      "4" { Show-OptMenu }
      "5" { Show-RestoreMenu }
    }
  }
}

# ---------- CLI entry point ----------

if ($args.Count -eq 0) {
  exit (Show-MainMenu)
}

$cmd = $args[0].ToLowerInvariant()
$rest = @($args | Select-Object -Skip 1)

switch ($cmd) {
  "verify" {
    $doPkg = $false; $doFw = $false; $doHash = ""; $doArc = ""; $doSums = ""
    for ($i = 0; $i -lt $rest.Count; $i++) {
      $tok = $rest[$i].ToLowerInvariant()
      if ($tok -eq "-package" -or $tok -eq "--package")     { $doPkg = $true }
      elseif ($tok -eq "-fw" -or $tok -eq "--fw")           { $doFw = $true }
      elseif ($tok -eq "-hash" -or $tok -eq "--hash")       { $doHash = $rest[++$i] }
      elseif ($tok -eq "-archive" -or $tok -eq "--archive") { $doArc  = $rest[++$i] }
      elseif ($tok -eq "-sums" -or $tok -eq "--sums")       { $doSums = $rest[++$i] }
    }
    if (-not ($doPkg -or $doFw -or $doHash -or $doArc -or $doSums)) { $doPkg = $true }
    exit (Invoke-Verify -Package:$doPkg -Fw:$doFw -Hash $doHash -Archive $doArc -Sums $doSums)
  }
  "usb-fix" {
    $undo = $false; $quiet = $false; $check = $false
    for ($i = 0; $i -lt $rest.Count; $i++) {
      $tok = $rest[$i].ToLowerInvariant()
      if ($tok -eq "-undo" -or $tok -eq "--undo")   { $undo  = $true }
      elseif ($tok -eq "-quiet" -or $tok -eq "--quiet") { $quiet = $true }
      elseif ($tok -eq "-check" -or $tok -eq "--check") { $check = $true }
      elseif ($tok -eq "-log" -or $tok -eq "--log") { $i++ }
    }
    exit (Invoke-UsbFix -Undo:$undo -Quiet:$quiet -Check:$check)
  }
  "firmware" {
    $zip = ""; $adb = $false; $out = $Script:FwDir; $mfc = ""
    for ($i = 0; $i -lt $rest.Count; $i++) {
      $tok = $rest[$i].ToLowerInvariant()
      if ($tok -eq "-zip" -or $tok -eq "--zip")     { $zip = $rest[++$i] }
      elseif ($tok -eq "-adb" -or $tok -eq "--adb") { $adb = $true }
      elseif ($tok -eq "-out" -or $tok -eq "--out") { $out = $rest[++$i] }
      elseif ($tok -eq "-mfc" -or $tok -eq "--mfc") { $mfc = $rest[++$i] }
    }
    exit (Invoke-ExtractFirmware -Zip $zip -Adb:$adb -Out $out -Mfc $mfc)
  }
  "fastboot" {
    exit (Step-Fastboot)
  }
  "install" {
    $apply = $false; $ram = $false; $yes = $false; $fwArg = ""; $bkArg = ""
    for ($i = 0; $i -lt $rest.Count; $i++) {
      $tok = $rest[$i].ToLowerInvariant()
      if ($tok -eq "-apply" -or $tok -eq "--apply")               { $apply = $true }
      elseif ($tok -eq "-ramtest" -or $tok -eq "--ram-test" -or $tok -eq "-ram-test") { $ram = $true }
      elseif ($tok -eq "-yes" -or $tok -eq "--yes")               { $yes   = $true }
      elseif ($tok -eq "-firmware" -or $tok -eq "--firmware")     { $fwArg = $rest[++$i] }
      elseif ($tok -eq "-backup" -or $tok -eq "--backup")         { $bkArg = $rest[++$i] }
      else { Write-Host "usage: nvx.cmd install [--apply] [--ram-test] [--firmware DIR] [--backup DIR]"; exit 2 }
    }
    exit (Invoke-Install -Apply:$apply -RamTest:$ram -Yes:$yes -Firmware $fwArg -Backup $bkArg)
  }
  "update" {
    $apply = $false; $yes = $false; $fwArg = ""; $bkArg = ""
    for ($i = 0; $i -lt $rest.Count; $i++) {
      $tok = $rest[$i].ToLowerInvariant()
      if ($tok -eq "-apply" -or $tok -eq "--apply")               { $apply = $true }
      elseif ($tok -eq "-yes" -or $tok -eq "--yes")               { $yes   = $true }
      elseif ($tok -eq "-firmware" -or $tok -eq "--firmware")     { $fwArg = $rest[++$i] }
      elseif ($tok -eq "-backup" -or $tok -eq "--backup")         { $bkArg = $rest[++$i] }
      else { Write-Host "usage: nvx.cmd update [--apply] [--yes] [--firmware DIR] [--backup DIR]"; exit 2 }
    }
    exit (Invoke-Update -Apply:$apply -Yes:$yes -Firmware $fwArg -Backup $bkArg)
  }
  "restore" {
    $apply = $false; $yes = $false; $bkArg = ""; $szArg = ""
    for ($i = 0; $i -lt $rest.Count; $i++) {
      $tok = $rest[$i].ToLowerInvariant()
      if ($tok -eq "-apply" -or $tok -eq "--apply")                           { $apply = $true }
      elseif ($tok -eq "-yes" -or $tok -eq "--yes")                           { $yes   = $true }
      elseif ($tok -eq "-frombackup" -or $tok -eq "--from-backup" -or $tok -eq "-from-backup") { $bkArg = $rest[++$i] }
      elseif ($tok -eq "-stockzip" -or $tok -eq "--stock-zip" -or $tok -eq "-stock-zip")       { $szArg = $rest[++$i] }
      else { Write-Host "usage: nvx.cmd restore (--from-backup DIR | --stock-zip ZIP) [--apply]"; exit 2 }
    }
    exit (Invoke-Restore -FromBackup $bkArg -StockZip $szArg -Apply:$apply -Yes:$yes)
  }
  "magisk" {
    $apk = ""; $lg = ""
    for ($i = 0; $i -lt $rest.Count; $i++) {
      $tok = $rest[$i].ToLowerInvariant()
      if ($tok -eq "-litegapps" -or $tok -eq "--litegapps") { $lg = $rest[++$i] }
      elseif (-not $apk) { $apk = $rest[$i] }
    }
    exit (Invoke-Magisk -Apk $apk -LiteGapps $lg)
  }
  default {
    Write-Host "Kullanım: nvx.cmd [verify | usb-fix | firmware | fastboot | install | update | restore | magisk]"
    exit 2
  }
}
