import subprocess,os,sys,re,lzma,collections
R=sys.argv[1]; need={}; path={}
def xz(p): return len(lzma.compress(open(p,'rb').read(),preset=6))
for d,_,fs in os.walk(R):
    for f in fs:
        p=os.path.join(d,f)
        if os.path.islink(p) or open(p,'rb').read(4)!=b'\x7fELF': continue
        o=subprocess.run(['readelf','-dW',p],capture_output=True,text=True).stdout
        k=os.path.relpath(p,R); need[k]=re.findall(r'NEEDED.*\[(.*)\]',o); path.setdefault(f,k)
def clo(k,s):
    for n in need.get(k,[]):
        q=path.get(n)
        if q and q not in s: s.add(q); clo(q,s)
    return s
bins=[k for k in need if '/lib' not in k]
use=collections.defaultdict(list)
for b in bins:
    for l in clo(b,set()): use[l].append(os.path.basename(b))
print('# hicbir programin istemedigi:'); 
for k in sorted((k for k in need if '/lib' in k and k not in use),key=lambda k:-xz(R+'/'+k)): print(xz(R+'/'+k)//1024,'KB',k)
print('# kitaplik: xz KB, dogrudan isteyen')
rev=collections.defaultdict(list)
for k,v in need.items():
    for n in v: rev[n].append(os.path.basename(k))
for k in sorted((k for k in need),key=lambda k:-xz(R+'/'+k))[:62]:
    print(xz(R+'/'+k)//1024,k.replace('system/',''),'<-',len(rev[os.path.basename(k)]),' '.join(rev[os.path.basename(k)][:9]))
miss={n for v in need.values() for n in v if n not in path}; print('eksik',miss)
