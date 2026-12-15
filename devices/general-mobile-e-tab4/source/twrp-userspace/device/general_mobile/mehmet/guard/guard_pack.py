#!/usr/bin/env python3
"""nvx recovery guard packaging step, PROPOSAL (R02-06). Deterministic, offline, operates on an uncompressed newc ramdisk cpio.
init -> init.android (header kept, name only), guard installed as init (0100750 root:root mtime 0, fresh inode); ramdisk-files lists
describe the PACKAGED ramdisk on purpose: after the guard renames init.android -> init at boot, TWRP's repacker 'sha256sum -c' fails,
so it cannot silently build a guard-less image. Never writes an image; never touches devices. Usage:
  guard_pack.py IN.cpio GUARD.elf GUARD_SHA256 OUT.cpio"""
import os, struct, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from cpiolib import Entry, parse, serialize, sha
class PackError(Exception): pass
def static_arm_exec(b):
    if b[:6] != b"\x7fELF\x01\x01": return False
    et, mach = struct.unpack_from("<HH", b, 16); flags = struct.unpack_from("<I", b, 36)[0]
    phoff = struct.unpack_from("<I", b, 28)[0]; phsz, n = struct.unpack_from("<HH", b, 42)
    kinds = [struct.unpack_from("<I", b, phoff + i * phsz)[0] for i in range(n)]
    return et == 2 and mach == 40 and flags >> 24 == 5 and 2 not in kinds and 3 not in kinds
def sums(entries):
    byname = {e.name: e for e in entries}; bad = []
    for ln in byname["ramdisk-files.sha256sum"].data.decode().split("\n"):
        if not ln.strip(): continue
        h, p = ln.split(None, 1); p = p.strip()[2:] if p.strip().startswith("./") else p.strip()
        e = byname.get(p)
        if e is None or e.kind != "file" or sha(e.data) != h: bad.append(p)
    return bad
def pack(cpio, guard, guard_sha):
    if sha(guard) != guard_sha: raise PackError("guard binary does not match the pinned sha256")
    if not static_arm_exec(guard): raise PackError("guard must be a static ARM EABI5 executable (no interpreter/dynamic)")
    ents, tr, _ = parse(cpio); names = {e.name: e for e in ents}
    if "init.android" in names or "kernivra-protected" in names: raise PackError("ramdisk already guarded or marker present")
    init = names.get("init")
    if init is None or init.kind != "file" or init.data[:4] != b"\x7fELF": raise PackError("init missing or not an ELF file")
    for req in ("ramdisk-files.txt", "ramdisk-files.sha256sum"):
        if req not in names: raise PackError(req + " missing")
    for link in ("sbin/ueventd", "sbin/watchdogd"):
        if link in names and names[link].data != b"../init": raise PackError(link + " does not point to ../init")
    pre = sums(ents)
    if pre: raise PackError("input lists already inconsistent: %s" % pre[:3])
    txt = names["ramdisk-files.txt"].data.decode().split("\n"); sm = names["ramdisk-files.sha256sum"].data.decode().split("\n")
    if txt.count("init") != 1 or sum(l.endswith("  ./init") for l in sm) != 1: raise PackError("init not listed exactly once")
    txt.insert(txt.index("init") + 1, "init.android")
    i = next(k for k, l in enumerate(sm) if l.endswith("  ./init"))
    orig_sha = sm[i].split()[0]; sm[i] = sha(guard) + "  ./init"; sm.insert(i + 1, orig_sha + "  ./init.android")
    out = []
    for e in ents:
        if e.name == "init":
            f = dict(e.f); f.update(mode=0o100750, uid=0, gid=0, mtime=0)
            g = Entry(f, "init", guard); g.hexcase = e.hexcase; out.append(g)
            f2 = dict(e.f); f2["ino"] = max(x.f["ino"] for x in ents) + 1
            o = Entry(f2, "init.android", e.data); o.hexcase = e.hexcase; out.append(o); continue
        n = Entry(e.f, e.name, e.data); n.hexcase = e.hexcase
        if e.name == "ramdisk-files.txt": n.data = "\n".join(txt).encode()
        if e.name == "ramdisk-files.sha256sum": n.data = "\n".join(sm).encode()
        out.append(n)
    byname = {x.name: x for x in out}
    # the list of file hashes contains the .txt list itself
    s = byname["ramdisk-files.sha256sum"].data.decode().split("\n")
    s = [sha(byname["ramdisk-files.txt"].data) + "  ./ramdisk-files.txt" if l.endswith("  ./ramdisk-files.txt") else l for l in s]
    byname["ramdisk-files.sha256sum"].data = "\n".join(s).encode()
    result = serialize(out, tr)
    check, _, _ = parse(result); bad = sums(check)
    if bad: raise PackError("packaged lists inconsistent: %s" % bad[:3])
    return result
if __name__ == "__main__":
    try:
        r = pack(open(sys.argv[1], "rb").read(), open(sys.argv[2], "rb").read(), sys.argv[3])
        with open(sys.argv[4], "xb") as f: f.write(r)
        print("OK", len(r), sha(r))
    except PackError as e:
        print("guard_pack: refused:", e, file=sys.stderr); sys.exit(2)
