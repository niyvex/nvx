#!/usr/bin/env python3
"""Kurulum ZIP'indeki vendor.img'den (erofs) kapali MediaTek Wi-Fi/Bluetooth dosyalarini cikarir; paylasilacak ZIP'i ve tarifini uretir.
kullanim: firmware_ayir.py GIRIS.zip FIRMWARE_KLASORU CIKIS.zip TARIF.txt DUMP_EROFS

Dosyalarin adi, boyu ve izni vendor'da kalir, icleri sifirdir. Sikistirilmis olanlar imajin sonunda duz bloklara tasinir, eski bloklar silinir.
Boylece yardimci, kullanicinin kendi tabletinden ya da EBA paketinden aldigi dosyalari dogrudan yerine yazar ve vendor'un tamamini denetler.
Tarif satiri: ad boy sha256 vendordaki_yer[,yer] eba_system.img'deki_yer      son satir: vendor boy doldurulmus_sha256 - -"""
import hashlib, os, re, struct, subprocess, sys, tempfile, zipfile
G, F, C, T, DE = sys.argv[1:]
BS, SB = 4096, 1024
EBA = {'WIFI_RAM_CODE_MT6582': 393924704, 'mt6572_82_patch_e1_0_hdr.bin': 394252420, 'mt6572_82_patch_e1_1_hdr.bin': 394293392, 'WMT_SOC.cfg': 394248312}
sha = lambda b: hashlib.sha256(b).hexdigest()
for y in (C, T):
    if os.path.exists(y): sys.exit(f'HATA: {y} zaten var')
z = zipfile.ZipFile(G); d = bytearray(z.read('vendor.img'))
u = lambda f, o: struct.unpack_from('<' + f, d, o)[0]
def crc():
    c = 0xffffffff; s = bytearray(d[SB:BS]); s[4:8] = bytes(4)
    for x in s:
        c ^= x
        for _ in range(8): c = (c >> 1) ^ (0x82F63B78 if c & 1 else 0)
    return c
assert u('I', SB) == 0xE0F5E1E2 and d[SB + 12] == 12 and u('I', SB + 4) == crc() and u('I', SB + 36) == len(d) // BS, 'beklenmeyen erofs'
def ino(n):
    o = u('I', SB + 40) * BS + n * 32; f = u('H', o); xc = u('H', o + 2)
    return o, (f >> 1) & 7, u('Q', o + 8) if f & 1 else u('I', o + 8), u('I', o + 16), (64 if f & 1 else 32) + ((xc - 1) * 4 + 12 if xc else 0)
with tempfile.TemporaryDirectory() as t:
    v = os.path.join(t, 'v'); open(v, 'wb').write(d); satir = []
    for ad, eba in EBA.items():
        b = open(os.path.join(F, ad), 'rb').read(); yer = []
        for y in ('/firmware/mediatek/mt6592/', '/firmware/'):
            o = subprocess.run([DE, '-e', '--path=' + y + ad, v], capture_output=True, text=True).stdout
            m = re.search(r'NID: (\d+)', o)
            if not m: continue
            o_, L, s, r, h = ino(int(m[1])); assert s == len(b), ad
            if L == 2 and s < BS:   # kucuk dosya inode'un ardinda
                assert d[o_ + h:o_ + h + s] == b; d[o_ + h:o_ + h + s] = bytes(s); yer.append(o_ + h); continue
            assert L == 3, (ad, L)
            x = [(int(i), int(j)) for i, j in re.findall(r':\s+(\d+)\.\.\s*(\d+) \|\s+\d+\n', o)]
            assert x and all(i % BS == 0 and j - i == BS for i, j in x) and len(x) == r, ad
            for i, j in x: d[i:j] = bytes(BS)
            yer.append(len(d)); struct.pack_into('<H', d, o_, u('H', o_) & ~0xE); struct.pack_into('<I', d, o_ + 16, len(d) // BS); d += bytes(-(-s // BS) * BS)
        assert yer, ad + ' vendorda yok'; satir.append((ad, b, yer, eba))
struct.pack_into('<I', d, SB + 36, len(d) // BS); struct.pack_into('<I', d, SB + 4, crc()); bos = bytes(d)
for a, b, _, _ in satir:
    for k in range(0, max(1, len(b) - 24), 1024):
        q = b[k:k + 24]; assert len(set(q)) < 6 or q not in bos, f'{a}: parca hala imajda'
for _, b, Y, _ in satir:
    for y in Y: d[y:y + len(b)] = b
im = [l.split() for l in z.read('imajlar.txt').decode().splitlines()]
im = ''.join(f'{p} {n} {len(bos)} {sha(bos)}\n' if n == 'vendor.img' else f'{p} {n} {s} {h}\n' for p, n, s, h in im)
with zipfile.ZipFile(C, 'w', zipfile.ZIP_DEFLATED, compresslevel=6) as o:
    for i in z.infolist():
        k = zipfile.ZipInfo(i.filename, i.date_time); k.external_attr = i.external_attr; k.compress_type = i.compress_type
        o.writestr(k, bos if i.filename == 'vendor.img' else im if i.filename == 'imajlar.txt' else z.read(i.filename))
with open(T, 'w') as o:
    for a, b, Y, e in satir: o.write(f"{a} {len(b)} {sha(b)} {','.join(map(str, Y))} {e}\n")
    o.write(f'vendor {len(d)} {sha(d)} - -\n')
print(open(T).read() + sha(open(C, 'rb').read()), C)
