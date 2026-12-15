"""newc cpio parse/serialize that preserves every header field; payload handled in memory only (no path is ever extracted/followed)."""
import hashlib
FIELDS = ["ino", "mode", "uid", "gid", "nlink", "mtime", "filesize", "devmajor", "devminor", "rdevmajor", "rdevminor", "namesize", "check"]
class Entry:
    def __init__(s, f, name, data): s.f, s.name, s.data = f, name, data
    @property
    def kind(s):
        m = s.f["mode"] & 0o170000
        return {0o100000: "file", 0o120000: "symlink", 0o040000: "dir", 0o020000: "chr", 0o060000: "blk"}.get(m, oct(m))
def parse(cp):
    ents, pos = [], 0
    while True:
        assert cp[pos:pos + 6] == b"070701", "bad magic at %d" % pos
        f = {k: int(cp[pos + 6 + 8 * i:pos + 14 + 8 * i], 16) for i, k in enumerate(FIELDS)}
        name = cp[pos + 110:pos + 110 + f["namesize"] - 1].decode("latin1"); ds = (pos + 110 + f["namesize"] + 3) & ~3
        assert not cp[pos + 110 + f["namesize"]:ds].strip(b"\0")
        data = cp[ds:ds + f["filesize"]]; end = (ds + f["filesize"] + 3) & ~3; assert not cp[ds + f["filesize"]:end].strip(b"\0")
        raw_hdr = cp[pos:pos + 110]
        e = Entry(f, name, data); e.hexcase = raw_hdr[6:].decode()
        if name == "TRAILER!!!":
            tail = cp[end:]; assert not tail.strip(b"\0"); return ents, e, len(cp)
        assert not name.startswith("/") and ".." not in name.split("/"), "unsafe path " + name
        ents.append(e); pos = end
def header(e):
    up = any(c in "ABCDEF" for c in e.hexcase)
    f = dict(e.f); f["filesize"] = len(e.data); f["namesize"] = len(e.name.encode("latin1")) + 1
    h = "".join("%08x" % f[k] for k in FIELDS); return b"070701" + (h.upper() if up else h).encode()
def serialize(ents, trailer, pad_to=256):
    out = bytearray()
    for e in list(ents) + [trailer]:
        out += header(e) + e.name.encode("latin1") + b"\0"; out += b"\0" * (-len(out) % 4)
        out += e.data; out += b"\0" * (-len(out) % 4)
    out += b"\0" * (-len(out) % pad_to)
    return bytes(out)
sha = lambda b: hashlib.sha256(b).hexdigest()
