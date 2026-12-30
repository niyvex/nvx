#!/usr/bin/env python3
# ilk-twrp.py - E-Tab 5 (MT6592) RECOVERY bolumune TWRP'yi ilk kez, bilgisayardan USB ile yazar.
# SPDX-License-Identifier: GPL-3.0-only
# Protokol, Bjoern Kerler'in mtkclient'ina (GPLv3, https://github.com/bkerler/mtkclient) dayanir. Farki: DA v3.3001'in
# yazma basliginda PC zamani ve PC MAC alanlari da gonderilir; onlarsiz bu cipte yazma takilir.
#   ilk-twrp.py --da DOSYA --imaj DOSYA --sha SHA256 --yedek KLASOR [--yaz] [--adb ADB]
# --adb: tablet Android'de acik ve adb'ye bagli; kapatmaya gerek kalmaz, yeniden baslarken yakalanir. Is bitince tablet kendisi yeniden baslar.
# --yaz yoksa tabletten yalniz okur. Bu dosyadaki tek yazma islevi RECOVERY adresine sabittir. Yalniz standart kitaplik kullanir.
import argparse, glob, hashlib, os, struct, subprocess, sys, time
from struct import pack, unpack

DA_SHA = "49a1413765ed0e21fbd2c62f0e295665d0236eeb255846bd77f3329a3a86cc64"
DA_BOLGE = ((0x13C228, 0x13EB4, 0x110000), (0x1500DC, 0x2CC98, 0x80000000))  # dosyadaki yer, boy, tabletteki adres
IMZA = 0x100
CIP, EMMC = 0x6592, 0x747C00000
RECOVERY, BOYUT = 0x27A0000, 0xA00000
BOOT, SON = 0x1DA0000, 0x747800000
KIMLIK = (  # ad, adres, boy, SHA-256: stok 4.4.2 bolum tablosu ve onyukleyici
    ("bölüm tablosu (MBR)", 0, 512, "a538cf081a5681408875e334936e72d29913d65b744be82d2841bbef435b8549"),
    ("bölüm tablosu (EBR1)", 0x80000, 512, "7136b8d3679c9dc65922c647bde46c5dc412de68e43dec9a9cc2a8c2223d65ed"),
    ("önyükleyici (lk)", 0x1D40000, 0x60000, "fd1b8f92754a477391e6d92195ee9922ee6147da7c5da51e31fadd14b1c9c094"))
PARCA = 0x100000
ACK = b"\x5a"

class Koptu(Exception): "kablo cikti ya da tablet kapandi"
class Zaman(Exception): "tablet cevap vermedi"
class Dur(Exception): "bilerek durduruldu"
class SurucuYok(Dur): "Windows bu kip icin surucu kurmamis (cikis kodu 3)"

def yaz(*a): print(*a, flush=True)
def ozet(b): return hashlib.sha256(b).hexdigest()

# ---------- baglanti: Linux'ta usbfs, Windows'ta sanal COM portu ----------
class Linux:
    """Cekirdegin seri surucusu ayrilir; ModemManager gibi programlar araya giremez."""
    @staticmethod
    def bul():
        for y in glob.glob("/sys/bus/usb/devices/*/idVendor"):
            d = os.path.dirname(y)
            try:
                if Linux.al(d, "idVendor") == "0e8d" and Linux.al(d, "idProduct") in ("2000", "0003"): return Linux.al(d, "idProduct"), d
            except OSError: pass
        return None
    @staticmethod
    def al(d, ad):
        with open(os.path.join(d, ad)) as f: return f.read().strip()
    def __init__(self, d):
        import ctypes, fcntl
        self.c, self.f, self.fd, self.art, self.yok = ctypes, fcntl.ioctl, -1, b"", False
        class Toplu(ctypes.Structure): _fields_ = [("ep", ctypes.c_uint), ("boy", ctypes.c_uint), ("ms", ctypes.c_uint), ("veri", ctypes.c_void_p)]
        class Ic(ctypes.Structure): _fields_ = [("no", ctypes.c_int), ("kod", ctypes.c_int), ("veri", ctypes.c_void_p)]
        class Den(ctypes.Structure): _fields_ = [("tur", ctypes.c_uint8), ("istek", ctypes.c_uint8), ("deger", ctypes.c_uint16), ("sira", ctypes.c_uint16), ("boy", ctypes.c_uint16), ("ms", ctypes.c_uint32), ("veri", ctypes.c_void_p)]
        self.Toplu = Toplu
        iowr = lambda n, s: (3 << 30) | (ctypes.sizeof(s) << 16) | (0x55 << 8) | n
        self.TOPLU = iowr(2, Toplu)
        bitis = time.time() + 2; self.ic = self.dis = None; arayuz = []
        while time.time() < bitis and not (self.ic and self.dis):  # arayuzler takildiktan az sonra gorunur
            arayuz = []
            for i in glob.glob(d + "/*:*/bInterfaceNumber"):
                k = os.path.dirname(i)
                try:
                    no = int(self.al(k, "bInterfaceNumber"), 16); arayuz.append(no)
                    if self.al(k, "bInterfaceClass") != "0a": continue
                    for e in glob.glob(k + "/ep_*"):
                        a = int(os.path.basename(e)[3:], 16)
                        if a & 0x80: self.ic = a
                        else: self.dis = a
                except (OSError, ValueError): pass
            if not (self.ic and self.dis): time.sleep(0.02)
        if not (self.ic and self.dis): raise Koptu()
        yol = "/dev/bus/usb/%03d/%03d" % (int(self.al(d, "busnum")), int(self.al(d, "devnum")))
        for _ in range(50):  # udev izinleri az sonra verir
            try: self.fd = os.open(yol, os.O_RDWR); break
            except PermissionError: time.sleep(0.02)
            except OSError: raise Koptu()
        if self.fd < 0: raise Dur("USB aygıtına erişim izni yok. Betiği sudo ile çalıştır ya da README'deki udev kuralını ekle.")
        for no in arayuz:
            try: self.f(self.fd, iowr(18, Ic), Ic(no, 0x5516, None))
            except OSError: pass
            try: self.f(self.fd, 0x8004550F, pack("I", no))
            except OSError as e: raise Dur("USB aygıtını başka bir program kullanıyor (%s)" % e.strerror)
        hat = ctypes.create_string_buffer(pack("<IBBB", 921600, 0, 0, 8), 7)
        for x in (Den(0x21, 0x20, 0, 0, 7, 500, ctypes.cast(hat, ctypes.c_void_p)), Den(0x21, 0x22, 3, 0, 0, 500, None)):
            try: self.f(self.fd, iowr(0, Den), x)
            except OSError: pass
    def _io(self, ep, tampon, boy, sn):
        import errno
        try: return self.f(self.fd, self.TOPLU, self.Toplu(ep, boy, max(1, int(sn * 1000)), self.c.cast(tampon, self.c.c_void_p)))
        except OSError as e:
            if e.errno == errno.ETIMEDOUT: raise Zaman()
            raise Koptu(e.strerror)
    def gonder(self, b):
        for i in range(0, len(b), 65536):
            p = b[i:i + 65536]
            if self._io(self.dis, self.c.create_string_buffer(p, len(p)), len(p), 10) != len(p): raise Koptu("eksik USB yazımı")
    def bos(self): self._io(self.dis, self.c.create_string_buffer(1), 0, 2)  # sifir boylu paket: aktarimin sonu
    def ham(self, n, sn):
        n = min(65536, (n + 511) // 512 * 512); t = self.c.create_string_buffer(n)
        g = self._io(self.ic, t, n, sn)  # once oku, sonra kopyala
        return t.raw[:g]
    def kapat(self):
        if self.fd >= 0: os.close(self.fd); self.fd = -1

class Windows:
    """Windows 10/11'in kendi usbser surucusunun actigi COM portu; ek surucu gerekmez."""
    @staticmethod
    def bul():
        import winreg as w
        def degerler(k):
            for i in range(w.QueryInfoKey(k)[1]): yield w.EnumValue(k, i)[1]
        def altlar(k): return [w.EnumKey(k, i) for i in range(w.QueryInfoKey(k)[0])]
        try:
            with w.OpenKey(w.HKEY_LOCAL_MACHINE, r"HARDWARE\DEVICEMAP\SERIALCOMM") as k: acik = set(degerler(k))
            with w.OpenKey(w.HKEY_LOCAL_MACHINE, r"SYSTEM\CurrentControlSet\Enum\USB") as u:
                for ad in altlar(u):
                    b = ad.upper()
                    if not b.startswith(("VID_0E8D&PID_2000", "VID_0E8D&PID_0003")): continue
                    with w.OpenKey(u, ad) as a:
                        for s in altlar(a):
                            try:
                                with w.OpenKey(a, s + r"\Device Parameters") as p: port = w.QueryValueEx(p, "PortName")[0]
                            except OSError: continue
                            if port in acik: return b[13:17].lower(), port
        except OSError: pass
        return None
    @staticmethod
    def surucusuz():
        """Tablet su anda takili ama Windows ona surucu kuramamis mi? (ConfigFlags 0x40: kurulum basarisiz)"""
        import ctypes, winreg as w
        try:
            with w.OpenKey(w.HKEY_LOCAL_MACHINE, r"SYSTEM\CurrentControlSet\Enum\USB\VID_0E8D&PID_2000") as a:
                for i in range(w.QueryInfoKey(a)[0]):
                    s = w.EnumKey(a, i); no = ctypes.c_uint()
                    if ctypes.windll.cfgmgr32.CM_Locate_DevNodeW(ctypes.byref(no), ctypes.c_wchar_p("USB\\VID_0E8D&PID_2000\\" + s), 0): continue
                    with w.OpenKey(a, s) as k:
                        try: w.QueryValueEx(k, "Service"); continue
                        except OSError: pass
                        try:
                            if w.QueryValueEx(k, "ConfigFlags")[0] & 0x40: return True
                        except OSError: pass
        except OSError: pass
        return False
    def __init__(self, port):
        import ctypes; from ctypes import wintypes as t
        self.c, self.t = ctypes, t; k = self.k = ctypes.WinDLL("kernel32", use_last_error=True); self.h = None
        k.CreateFileW.restype = t.HANDLE; k.CreateFileW.argtypes = [t.LPCWSTR, t.DWORD, t.DWORD, t.LPVOID, t.DWORD, t.DWORD, t.HANDLE]
        for ad in ("ReadFile", "WriteFile"): getattr(k, ad).argtypes = [t.HANDLE, t.LPVOID, t.DWORD, ctypes.POINTER(t.DWORD), t.LPVOID]
        class DCB(ctypes.Structure):
            _fields_ = [("boy", t.DWORD), ("hiz", t.DWORD), ("bayrak", t.DWORD), ("w", t.WORD * 3), ("bit", t.BYTE), ("es", t.BYTE), ("dur", t.BYTE), ("c", t.BYTE * 5), ("w2", t.WORD)]
        class Sure(ctypes.Structure): _fields_ = [(x, t.DWORD) for x in ("aralik", "carpan", "sabit", "ycarpan", "ysabit")]
        self.Sure = Sure; self.sn = None
        k.GetCommState.argtypes = k.SetCommState.argtypes = [t.HANDLE, ctypes.POINTER(DCB)]; k.SetCommTimeouts.argtypes = [t.HANDLE, ctypes.POINTER(Sure)]
        k.CloseHandle.argtypes = [t.HANDLE]
        for _ in range(50):
            h = k.CreateFileW("\\\\.\\" + port, 0xC0000000, 0, None, 3, 0, None)
            if h not in (None, ctypes.c_void_p(-1).value): self.h = h; break
            time.sleep(0.02)
        if self.h is None: raise Koptu("port açılamadı")
        d = DCB(); d.boy = ctypes.sizeof(DCB)
        if not k.GetCommState(self.h, ctypes.byref(d)): raise Koptu("port ayarı okunamadı")
        d.hiz, d.bit, d.es, d.dur, d.bayrak = 921600, 8, 0, 0, 1 | (1 << 4) | (1 << 12)  # ikili kip, DTR ve RTS acik, akis denetimi yok
        k.SetCommState(self.h, ctypes.byref(d)); self.sureler(1.0); self.art = b""
    def sureler(self, sn):
        if sn != self.sn:
            if not self.k.SetCommTimeouts(self.h, self.c.byref(self.Sure(0xFFFFFFFF, 0xFFFFFFFF, max(1, int(sn * 1000)), 0, 10000))): raise Koptu("port kapandı")
            self.sn = sn
    def gonder(self, b):
        n = self.t.DWORD()
        for i in range(0, len(b), 65536):
            p = b[i:i + 65536]
            if not self.k.WriteFile(self.h, p, len(p), self.c.byref(n), None) or n.value != len(p): raise Koptu("eksik USB yazımı")
    def bos(self): pass
    def ham(self, n, sn):
        self.sureler(sn); n = min(65536, n); t = self.c.create_string_buffer(n); g = self.t.DWORD()
        if not self.k.ReadFile(self.h, t, n, self.c.byref(g), None): raise Koptu("okuma kesildi")
        if not g.value: raise Zaman()
        return t.raw[:g.value]
    def kapat(self):
        if self.h is not None: self.k.CloseHandle(self.h); self.h = None

# ---------- tabletle konusma ----------
class Tablet:
    def __init__(self, hat): self.h = hat; self.art = b""
    def ver(self, b): self.h.gonder(bytes(b))
    def al(self, n, sn=5):
        bitis = time.time() + sn; p = [self.art]; var = len(self.art)
        while var < n:
            kalan = bitis - time.time()
            if kalan <= 0: self.art = b"".join(p); raise Zaman("%d bayt beklenirken %d geldi" % (n, var))
            try: x = self.h.ham(n - var, min(kalan, 1.0))
            except Zaman: continue
            p.append(x); var += len(x)
        b = b"".join(p); self.art = b[n:]; return b[:n]
    def say(self, f, sn=5): return unpack(f, self.al(struct.calcsize(f), sn))[0]
    def bekle(self, ist, ad, sn=20):
        c = self.al(len(ist), sn)
        if c != ist: raise Dur("tablet '%s' adımında beklenmeyen cevap verdi: %s" % (ad, c.hex()))
    def yanki(self, b, ad): self.ver(b); self.bekle(b, ad, 5)
    def durum(self, ad):
        s = self.say(">H")
        if s > 0xFF: raise Dur("tablet '%s' adımını reddetti (0x%04x)" % (ad, s))

    def el_sikis(self):
        """a0 0a 50 05 -> 5f f5 af fa. Preloader ilk a0'dan sonra yaklasik 0,3 sn dinler, arada READY yazar; bu yuzden
        a0 cevap gelene kadar sik yinelenir, kalan uc bayt hemen ardindan gider."""
        i = 0; bitis = time.time() + 6; dizi = b"\xa0\x0a\x50\x05"
        while i < 4:
            if time.time() > bitis: raise Zaman("el sıkışma")
            self.ver(dizi[i:i + 1]); son = time.time() + (0.2 if i else 0.03); tamam = False
            while not tamam and time.time() < son:
                try: tamam = self.al(1, max(0.002, son - time.time()))[0] == dizi[i] ^ 0xFF
                except Zaman: break
            i = i + 1 if tamam else 0
        time.sleep(0.02)
        try:
            while True: self.al(1, 0.03)
        except Zaman: self.art = b""
    def yazmac(self, adres, deger):
        for b in (b"\xd4", pack(">I", adres), pack(">I", 1)): self.yanki(b, "bekçi")
        self.durum("bekçi"); self.yanki(pack(">I", deger), "bekçi"); self.durum("bekçi")

    def baslat(self, da):
        """Preloader'dan sonra tabletin belleginde calisan yukleyiciyi (DA) baslatir; diske yazmaz."""
        self.el_sikis(); self.yanki(b"\xfd", "çip"); cip, _ = unpack(">HH", self.al(4))
        if cip != CIP: raise Dur("bu E-Tab 5 değil: çip 0x%04x, beklenen 0x%04x" % (cip, CIP))
        self.yazmac(0x10007000, 0x22000064); self.yazmac(0x10000500, 0x22000000)
        self.yanki(b"\xd8", "güvenlik"); koruma = self.say(">I"); self.durum("güvenlik")
        if koruma & 7: raise Dur("tabletin önyükleyicisi kilitli görünüyor (0x%x); bu araç kilitli tableti yazmaz" % koruma)
        self.ver(b"\xfe"); bl = self.al(1)
        if bl == b"\xfe": raise Dur("tablet BROM kipinde. Kabloyu çek, hiçbir tuşa basmadan yeniden tak.")
        self.ver(b"\xff"); brom = self.al(1)
        d1, d2 = (da[y:y + b] for y, b, _ in DA_BOLGE)
        for b in (b"\xd7", pack(">I", DA_BOLGE[0][2]), pack(">I", len(d1)), pack(">I", IMZA)): self.yanki(b, "yükleyici")
        self.durum("yükleyici")
        for i in range(0, len(d1), 0x2000): self.ver(d1[i:i + 0x2000])
        self.h.bos(); top = 0
        for x in struct.unpack("<%dH" % (len(d1) // 2), d1): top ^= x
        gelen = self.say(">H"); self.durum("yükleyici")
        if gelen not in (0, top): raise Dur("yükleyici tablete bozuk ulaştı; kabloyu ya da portu değiştir")
        self.yanki(b"\xd5", "başlatma"); self.ver(pack(">I", DA_BOLGE[0][2])); self.bekle(pack(">I", DA_BOLGE[0][2]), "başlatma"); self.durum("başlatma")
        self.bekle(b"\xc0", "yükleyici açılışı")
        self.al(4); self.al(2 * self.say(">H")); self.al(4 + 16); self.ver(ACK); self.al(3)
        for b in (brom, bl, pack(">H", 8), b"\0", pack(">I", 0x7007FFFF), b"\x01", pack(">I", 0x1500000), b"\x01", b"\x01", b"\x02", b"\0", pack(">I", 0)): self.ver(b)
        hata = self.say(">I", 20)
        if hata: raise Dur("tabletin belleği hazır değil (0x%x). Kabloyu çek, tuşa basmadan yeniden tak." % hata)
        self.al(20)
        for x in (DA_BOLGE[1][2], len(d2), 0x1000): self.ver(pack(">I", x))
        self.bekle(ACK, "ikinci yükleyici")
        for i in range(0, len(d2), 0x1000): self.ver(d2[i:i + 0x1000]); self.bekle(ACK, "ikinci yükleyici")
        time.sleep(0.5); self.ver(ACK); self.bekle(ACK, "ikinci yükleyici açılışı")
        self.al(0x1C, 20); nand = self.al(0x11); n = unpack(">H", nand[15:17])[0]
        self.al(2 * n if n else max(0, 2 * unpack(">H", nand[11:13])[0] - 4)); self.al(9)
        emmc = self.al(0x5C); self.al(0x1C + 0x26); son = self.al(10)
        if son[:1] != ACK:
            if son[4:5] != ACK: raise Dur("yükleyici hazır demedi")
            self.al(1)
        boy = unpack(">Q", emmc[60:68])[0]
        if unpack(">I", emmc[:4])[0] or boy != EMMC: raise Dur("disk boyu E-Tab 5'inki değil: 0x%x" % boy)
        self.ver(b"\x72"); self.bekle(ACK, "USB"); self.al(1)

    def sifirla(self):
        """Bekci uzerinden yeniden baslatir (WDT_SWRST); diske yazmaz."""
        try: self.ver(b"\x7b" + pack(">II", 0x10007014, 0x1209)); self.al(1, 2); yaz("Tablet yeniden başlatıldı.")
        except (Koptu, Zaman): pass
    def kullanici_alani(self): self.ver(b"\x60"); self.bekle(ACK, "disk seçimi"); self.ver(b"\x08"); self.bekle(ACK, "disk seçimi")
    def oku(self, adres, boy):
        self.hazir = False; self.kullanici_alani()  # okuma yarida kalirsa yukleyici komut almaz
        for b in (b"\xd6", b"\x0c", b"\x02", pack(">Q", adres), pack(">Q", boy), pack(">I", PARCA)): self.ver(b)
        self.bekle(ACK, "okuma"); p = []
        for i in range(0, boy, PARCA):
            x = self.al(min(PARCA, boy - i), 30)
            if self.say(">H") != sum(x) & 0xFFFF: raise Dur("okunan veri yolda bozuldu; kabloyu ya da portu değiştir")
            self.ver(ACK); p.append(x)
        self.hazir = True; return b"".join(p)
    def recovery_yaz(self, veri):
        """Tek yazma islevi. Adres ve boy sabittir."""
        if len(veri) != BOYUT or veri[:8] != b"ANDROID!": raise Dur("RECOVERY verisi uygun değil")
        self.kullanici_alani(); z = time.localtime()
        for b in (b"\x62", pack(">Q", int.from_bytes(bytes((z.tm_year % 100, z.tm_mon, z.tm_mday, z.tm_hour, z.tm_min, z.tm_sec)), "big")), pack(">Q", 0),
                  b"\x01", b"\x08", pack(">Q", RECOVERY), pack(">Q", BOYUT), pack(">I", PARCA)): self.ver(b)
        self.bekle(ACK, "yazma başlığı")
        for i in range(0, BOYUT, PARCA):
            x = veri[i:i + PARCA]; self.ver(ACK); self.ver(x); self.ver(pack(">H", sum(x) & 0xFFFF)); self.bekle(b"\x69", "yazma", 60)
            yaz("  yazılıyor: %d/%d MB" % (i // PARCA + 1, BOYUT // PARCA))

def is_yap(t, da, veri, yedek, yazilsin):
    t.baslat(da); t.hazir = True; yaz("Tablet tanındı: MT6592, disk boyu doğru.")
    for ad, adres, boy, sha in KIMLIK:
        if ozet(t.oku(adres, boy)) != sha:
            raise Dur("%s tanınmıyor. Bu araç yalnız stok Android 4.4.2 yazılımlı E-Tab 5'e yazar; başka sürüm ya da özel ROM varsa önce resmî 4.4.2'ye dön." % ad)
    yaz("Bölüm düzeni ve önyükleyici doğru.")
    eski = t.oku(RECOVERY, BOYUT)
    if eski == veri: yaz("RECOVERY'de bu TWRP zaten var, yazmaya gerek yok."); return
    if yedek:
        os.makedirs(yedek, exist_ok=True); s = []
        for ad, b in (("recovery.img", eski), ("boot.img", t.oku(BOOT, BOYUT)), ("son4MB.bin", t.oku(SON, 0x400000))):  # son 4 MB: yukleyici oraya gunluk yazar
            with open(os.path.join(yedek, ad), "xb") as f: f.write(b)
            s.append("%s  %s\n" % (ozet(b), ad))
        with open(os.path.join(yedek, "SHA256SUMS"), "x", newline="\n") as f: f.writelines(s)
        yaz("Yedek alındı: RECOVERY, BOOT ve diskin son 4 MB'ı.")
    if not yazilsin: yaz("YALNIZ OKUNDU: tablete hiçbir şey yazılmadı. Tablet bu araca uygun."); return
    yaz("RECOVERY yazılıyor. KABLOYU ÇEKME."); t.yazildi = True; t.hazir = False; t.recovery_yaz(veri); t.hazir = True
    if t.oku(RECOVERY, BOYUT) != veri: raise Dur("yazılan RECOVERY geri okunduğunda aynı değil")
    yaz("TAMAM: TWRP yazıldı, geri okundu ve birebir doğrulandı.")

ELLE = ("ŞİMDİ TABLETİ YENİDEN BAŞLAT YA DA KAPAT, kablo takılı kalsın:\n  Güç tuşuna basılı tut. Menü çıkarsa Yeniden başlat'ı ya da Kapat'ı seç. Çıkmazsa ekran kararana kadar basılı tut (yaklaşık 15 saniye), kararınca hemen bırak.\n"
        "  Ses tuşlarına basma. Ekran siyah kalırsa normaldir, gerisini betik yapar.\n  Tablet kapandı ve betik yarım dakika içinde ilerlemediyse: hiçbir tuşa basmadan kabloyu çekip yeniden tak.")
def adb(yol, *k):
    try: return subprocess.run([yol, *k], stdin=subprocess.DEVNULL, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, timeout=15).stdout.decode("ascii", "ignore").strip()
    except (OSError, subprocess.TimeoutExpired): return ""

def main():
    a = argparse.ArgumentParser(add_help=False)
    for x in ("--da", "--imaj", "--sha"): a.add_argument(x, required=True)
    a.add_argument("--yedek"); a.add_argument("--adb"); a.add_argument("--yaz", action="store_true"); a.add_argument("--sure", type=int, default=600); a = a.parse_args()
    with open(a.da, "rb") as f: da = f.read()
    with open(a.imaj, "rb") as f: im = f.read()
    if ozet(da) != DA_SHA: raise Dur("yükleyici dosyasının SHA-256'sı tutmadı")
    if ozet(im) != a.sha.lower(): raise Dur("TWRP dosyasının SHA-256'sı tutmadı")
    if im[:8] != b"ANDROID!" or im[0x800:0x804] != b"\x88\x16\x88\x58" or len(im) > BOYUT: raise Dur("bu dosya E-Tab 5 RECOVERY imajı değil")
    veri = im + bytes(BOYUT - len(im)); Hat = HAT or (Windows if os.name == "nt" else Linux)
    yedek = a.yedek and os.path.abspath(a.yedek)
    if yedek and os.path.exists(yedek) and os.listdir(yedek): raise Dur("yedek klasörü boş değil: " + yedek)
    bitis = time.time() + a.sure
    son = time.time() + 15
    while Hat.bul() and time.time() < son: time.sleep(0.1)
    if Hat.bul(): yaz("Kabloyu tabletten çek (eski bağlantı duruyor).")
    while Hat.bul():
        if time.time() > bitis: raise Dur("kablo çekilmedi, hiçbir şey yapılmadı")
        time.sleep(0.1)
    baslatma = [0, 0.0]  # sayi, an
    def yeniden():
        baslatma[0] += 1; baslatma[1] = time.time(); yaz("Tablet yeniden başlatılıyor. Ekran siyah kalır; kabloya ve tuşlara dokunma.")
        adb(a.adb, "reboot")
    if a.adb: yeniden()
    else: yaz(ELLE)
    sorgu = acik = 0; haber = time.time()
    while time.time() < bitis:
        b = Hat.bul()
        if not b and Hat is Windows and Hat.surucusuz(): raise SurucuYok("Windows tableti gördü ama bu kip için sürücüsü yok. Tablete hiçbir şey yazılmadı.")
        if not b:  # tablet acilirken baglanti dusup geri gelir: ancak 5 sorgu ust uste acik gorunurse yeniden baslatilir
            if a.adb and time.time() - baslatma[1] > 20 and time.time() - sorgu > 2:
                sorgu = time.time(); acik = acik + 1 if adb(a.adb, "get-state") == "device" else 0
                if acik >= 5:
                    if baslatma[0] >= 3: raise Dur("tablet üç denemede yakalanamadı, tablete hiçbir şey yazılmadı. Başka bir USB portu ya da kablo dene; tableti menüsünden kapatıp kabloyu tuşa basmadan takarak da deneyebilirsin.")
                    acik = 0; yeniden()
            if not a.adb and time.time() - haber > 60: haber = time.time(); yaz("Hâlâ bekleniyor (en çok %d dakika daha). Tableti yeniden başlat; kapalıysa tuşa basmadan kabloyu çekip yeniden tak." % max(1, round((bitis - haber) / 60)))
            time.sleep(0.02); continue
        if b[0] == "0003": raise Dur("tablet BROM kipinde açıldı. Kabloyu çek, ses tuşlarına basmadan yeniden dene.")
        t = hat = None
        try:
            hat = Hat(b[1]); t = Tablet(hat); t.yazildi = t.hazir = False; is_yap(t, da, veri, yedek, a.yaz); return 0
        except (Koptu, Zaman, Dur) as e:
            if t and t.yazildi:
                raise Dur("%s\nRECOVERY YARIM KALMIŞ OLABİLİR. Android'e dokunulmadı. Tablet yeniden başlayana kadar Güç'e basılı tut (yaklaşık 15 saniye), Android açılınca aynı adımı yeniden çalıştır." % (e or type(e).__doc__))
            if isinstance(e, Dur):
                if t and not t.hazir: raise Dur("%s\nTablet siyah ekranda kaldıysa Güç'e yaklaşık 15 saniye basılı tut, yeniden başlar." % e)
                raise
            if yedek and os.path.isdir(yedek):
                raise Dur("bağlantı yedek sırasında kesildi, tablete hiçbir şey yazılmadı. Yeniden dene.")
            yaz("Bağlantı kurulamadı (%s). %s" % (e or type(e).__doc__, "Tablet açılınca yeniden denenecek, kabloya dokunma." if a.adb else "Android açılınca tableti aynı şekilde bir kez daha yeniden başlat."))
        finally:
            if t and t.hazir: t.sifirla()
            if hat: hat.kapat()
        while Hat.bul() and time.time() < bitis: time.sleep(0.1)
    raise Dur("tablet görünmedi, tablete hiçbir şey yazılmadı")

HAT = None
if __name__ == "__main__":
    try: sys.stdout.reconfigure(encoding="utf-8")
    except Exception: pass
    try: k = main()
    except SurucuYok as e: yaz(str(e)); k = 3
    except Dur as e: yaz("HATA: %s" % e); k = 1
    except KeyboardInterrupt: yaz("Durduruldu."); k = 130
    except Exception as e: yaz("HATA: beklenmeyen durum (%s: %s)" % (type(e).__name__, e)); k = 1
    sys.exit(k)
