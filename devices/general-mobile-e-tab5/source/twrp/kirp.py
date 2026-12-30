#!/usr/bin/env python3
"""TWRP 3.7.1 ramdisk'ini kurtarma bolumune sigacak sekilde kirpar. kirp.py <giris.cpio> <cikis.cpio> <agac> [ek cikarilacak ...]"""
import sys,re,struct,lzma,subprocess,tempfile,os
giris,cikis,agac=sys.argv[1:4]
CIKAR=set('''file_contexts.bin ramdisk-files.txt ramdisk-files.sha256sum init.recovery.hlthchrg.rc charger
system/bin/charger system/bin/keystore_cli_v2 system/bin/hwservicemanager system/bin/vndservicemanager system/bin/servicemanager
system/bin/android.hardware.health@2.0-service system/bin/android.hardware.health@2.1-service
system/etc/init/android.hardware.health@2.0-service.rc system/etc/init/android.hardware.health@2.1-service.rc
system/bin/ozip_decrypt system/bin/vold_prepare_subdirs system/bin/zip system/bin/bc
sbin/me.twrp.twrpapp.apk sbin/privapp-permissions-twrpapp.xml
relink_binaries-timestamp relink_libraries-timestamp relink_vendor_hw_binaries-timestamp twrp_ramdisk-timestamp'''.split())|set(sys.argv[4:])
DIL={'en.xml','tr.xml'}
# dlopen ile yuklenenler (NEEDED'da gorunmez)
TUT={'libnetd_client.so','libclang_rt.ubsan_standalone-arm-android.so'}-{'libclang_rt.ubsan_standalone-arm-android.so'}
d=open(giris,'rb').read(); q=0; E=[]
while True:
    assert d[q:q+6]==b'070701'; h=[int(d[q+6+8*i:q+14+8*i],16) for i in range(13)]
    n=d[q+110:q+110+h[11]-1].decode(); p=(q+110+h[11]+3)&~3; b=d[p:p+h[6]]; q=(p+h[6]+3)&~3
    if n=='TRAILER!!!': break
    E.append([h,n,b])
gec={}
def at(n):
    if n in CIKAR: return True
    if n.startswith('twres/languages/') and n.rsplit('/',1)[1] not in DIL: return True
    return False
E=[e for e in E if not at(e[1])]
elf={}
# .gnu_debugdata: yalniz cokme dokumlerinde islev adi gosteren, zaten sikistirilmis hata ayiklama verisi
SIL=agac+'/prebuilts/clang/host/linux-x86/clang-r416183b1/bin/llvm-objcopy'; dbg=0
with tempfile.TemporaryDirectory() as t:
    for e in E:
        if e[2][:4]==b'\x7fELF' and b'.gnu_debugdata' in e[2]:
            f=t+'/x'; open(f,'wb').write(e[2]); subprocess.run([SIL,'--remove-section=.gnu_debugdata',f],check=True); y=open(f,'rb').read(); dbg+=len(e[2])-len(y); e[2]=y
print('hata ayiklama verisi cikarildi:',dbg)
with tempfile.TemporaryDirectory() as t:
    for h,n,b in E:
        if b[:4]==b'\x7fELF':
            f=t+'/x'; open(f,'wb').write(b); o=subprocess.run(['readelf','-dW',f],capture_output=True,text=True).stdout
            elf[n]=re.findall(r'NEEDED.*\[(.*)\]',o)
lib={n.rsplit('/',1)[1]:n for n in elf if '/lib/' in n}
gerek=set(); yig=[n for n in elf if '/lib/' not in n]+[lib[x] for x in TUT if x in lib]
while yig:
    n=yig.pop()
    if n in gerek: continue
    gerek.add(n); yig+=[lib[x] for x in elf[n] if x in lib]
eksik={x for n in gerek for x in elf[n] if x not in lib}
at2=[n for n in elf if n not in gerek]; E=[e for e in E if e[1] not in at2]
adlar={e[1] for e in E}
def ekle(n,b,m=0o100644): E.append([[0,m,0,0,1,0,len(b),0,0,0,0,len(n)+1,0],n,b]); adlar.add(n)
fc=b''.join(e[2]+b'\n' for e in E if e[1] in('plat_file_contexts','vendor_file_contexts'))
if 'file_contexts' not in adlar: ekle('file_contexts',fc)
if 'system/etc/mke2fs.conf' not in adlar: ekle('system/etc/mke2fs.conf',open(agac+'/system/extras/ext4_utils/mke2fs.conf','rb').read() if os.path.exists(agac+'/system/extras/ext4_utils/mke2fs.conf') else open(agac+'/external/e2fsprogs/misc/mke2fs.conf','rb').read())
E.sort(key=lambda e:e[1]); o=bytearray()
def yaz(h,n,b,i):
    nb=n.encode()+b'\0'; g=[i]+h[1:6]+[len(b)]+h[7:11]+[len(nb),0]
    o.extend(b'070701'+b''.join(b'%08x'%x for x in g)+nb); o.extend(b'\0'*(-len(o)%4)); o.extend(b); o.extend(b'\0'*(-len(o)%4))
for i,(h,n,b) in enumerate(E): h[5]=0; yaz(h,n,b,300000+i)
yaz([0]*4+[1]+[0]*8,'TRAILER!!!',b'',0); open(cikis,'wb').write(o)
print('cikarilan kitaplik:',' '.join(sorted(x.rsplit('/',1)[1] for x in at2))); print('EKSIK:',eksik or 'yok')
print('ham',len(d),'->',len(o),'xz',len(lzma.compress(bytes(o),preset=9|lzma.PRESET_EXTREME)))
