# nvx-surucu.ps1 - E-Tab 5'in acilis kipine (USB 0E8D:2000) Windows'un kendi seri surucusunu (usbser.inf) atar.
# nvx.ps1 yonetici izniyle acar; elle calistirmak gerekmez. Bir sey indirmez, tablete yazmaz. usbser.inf bu aygiti
# kendiliginden tanimaz (arayuz sinifi 0A, beklenen 02), bu yuzden Aygit Yoneticisi'ndeki "listeden sec" adimi burada yapilir.
# Cikis: 0 atandi, 1 olmadi, 2 aygit gorunmedi.
param([string]$Dil = "tr")
$ErrorActionPreference = "Stop"; try { [Console]::OutputEncoding = [Text.Encoding]::UTF8 } catch {}
$Host.UI.RawUI.WindowTitle = $(if ($Dil -eq "en") { "E-Tab 5 driver" } else { "E-Tab 5 sürücü" })
if ($Dil -eq "en") { Write-Host "Preparing Windows' serial driver for the E-Tab 5. This window closes by itself." }
else { Write-Host "E-Tab 5 için Windows'un seri sürücüsü hazırlanıyor. Bu pencere kendiliğinden kapanır." }
Add-Type -TypeDefinition @"
using System; using System.Runtime.InteropServices;
public static class NvxSurucu {
  [StructLayout(LayoutKind.Sequential)] struct Dev { public uint cb; public Guid g; public uint inst; public IntPtr r; }
  [StructLayout(LayoutKind.Sequential, CharSet=CharSet.Unicode)] struct Drv { public uint cb; public uint tur; public IntPtr r;
    [MarshalAs(UnmanagedType.ByValTStr, SizeConst=256)] public string ad; [MarshalAs(UnmanagedType.ByValTStr, SizeConst=256)] public string uretici; [MarshalAs(UnmanagedType.ByValTStr, SizeConst=256)] public string saglayan; public long tarih; public ulong surum; }
  [StructLayout(LayoutKind.Sequential, CharSet=CharSet.Unicode)] struct Par { public uint cb; public uint f; public uint fx; public IntPtr h, m, mc, q, c; public uint r; [MarshalAs(UnmanagedType.ByValTStr, SizeConst=260)] public string yol; }
  const string S = "setupapi.dll";
  [DllImport(S, SetLastError=true)] static extern IntPtr SetupDiCreateDeviceInfoList(IntPtr g, IntPtr h);
  [DllImport(S, SetLastError=true, CharSet=CharSet.Unicode)] static extern bool SetupDiOpenDeviceInfoW(IntPtr s, string id, IntPtr h, uint f, ref Dev d);
  [DllImport(S, SetLastError=true, CharSet=CharSet.Unicode)] static extern bool SetupDiGetDeviceInstallParamsW(IntPtr s, ref Dev d, ref Par p);
  [DllImport(S, SetLastError=true, CharSet=CharSet.Unicode)] static extern bool SetupDiSetDeviceInstallParamsW(IntPtr s, ref Dev d, ref Par p);
  [DllImport(S, SetLastError=true)] static extern bool SetupDiBuildDriverInfoList(IntPtr s, ref Dev d, uint t);
  [DllImport(S, SetLastError=true, CharSet=CharSet.Unicode)] static extern bool SetupDiEnumDriverInfoW(IntPtr s, ref Dev d, uint t, uint i, ref Drv v);
  [DllImport(S, SetLastError=true, CharSet=CharSet.Unicode)] static extern bool SetupDiSetSelectedDriverW(IntPtr s, ref Dev d, ref Drv v);
  [DllImport(S)] static extern bool SetupDiDestroyDeviceInfoList(IntPtr s);
  [DllImport("newdev.dll", SetLastError=true)] static extern bool DiInstallDevice(IntPtr h, IntPtr s, ref Dev d, ref Drv v, uint f, out bool yb);
  [DllImport("cfgmgr32.dll", CharSet=CharSet.Unicode)] static extern int CM_Locate_DevNodeW(out uint i, string id, uint f);
  public static bool Takili(string id) { uint i; return CM_Locate_DevNodeW(out i, id, 0) == 0; }
  static string H(string a) { return a + " " + Marshal.GetLastWin32Error(); }
  public static string Kur(string id, string inf, bool kur) {
    IntPtr s = SetupDiCreateDeviceInfoList(IntPtr.Zero, IntPtr.Zero);
    try {
      Dev d = new Dev(); d.cb = (uint)Marshal.SizeOf(typeof(Dev)); if (!SetupDiOpenDeviceInfoW(s, id, IntPtr.Zero, 0, ref d)) return H("aygit");
      Par p = new Par(); p.cb = (uint)Marshal.SizeOf(typeof(Par)); if (!SetupDiGetDeviceInstallParamsW(s, ref d, ref p)) return H("ayar");
      p.f |= 0x10000; p.fx |= 0x800; p.yol = inf; if (!SetupDiSetDeviceInstallParamsW(s, ref d, ref p)) return H("ayar2");
      if (!SetupDiBuildDriverInfoList(s, ref d, 1)) return H("liste");
      Drv v = new Drv(); v.cb = (uint)Marshal.SizeOf(typeof(Drv)); if (!SetupDiEnumDriverInfoW(s, ref d, 1, 0, ref v)) return H("surucu");
      if (!kur) return "OK " + v.ad + " / " + v.saglayan;
      if (!SetupDiSetSelectedDriverW(s, ref d, ref v)) return H("secim");
      bool yb; if (!DiInstallDevice(IntPtr.Zero, s, ref d, ref v, 0, out yb)) return H("kurulum");
      return "OK " + v.ad;
    } finally { SetupDiDestroyDeviceInfoList(s); }
  }
}
"@
$kok = "HKLM:\SYSTEM\CurrentControlSet\Enum\USB\VID_0E8D&PID_2000"; $inf = Join-Path $env:windir "INF\usbser.inf"; $son = 2
$sw = [Diagnostics.Stopwatch]::StartNew()
while ($sw.Elapsed.TotalSeconds -lt 240) {
  foreach ($a in @(Get-ChildItem -LiteralPath $kok -ErrorAction SilentlyContinue)) {
    $id = "USB\VID_0E8D&PID_2000\" + $a.PSChildName
    if (-not [NvxSurucu]::Takili($id)) { continue }
    $c = [NvxSurucu]::Kur($id, $inf, $true); Write-Host $c
    if ($c.StartsWith("OK")) { exit 0 }; $son = 1
  }
  Start-Sleep -Milliseconds 100
}
exit $son
