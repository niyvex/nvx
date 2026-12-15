#!/usr/bin/env python3
"""R21: drop unused files from the TWRP build cpio before pack_r20.py. Deterministic, offline.
  strip_r21.py BUILD.cpio OUT.cpio
Removed: off-device charger mode (rc not imported by init.rc), TWRP app stub, UI languages other than en/tr."""
from pathlib import Path
import sys

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parents[2] / 'recovery/_scratch/r07/staging/device/general_mobile/mehmet/guard'))
sys.dont_write_bytecode = True
from cpiolib import parse, serialize, sha

LIST, SUMS = 'ramdisk-files.txt', 'ramdisk-files.sha256sum'
KEEP_LANG = {'en.xml', 'tr.xml'}
DROP = {'charger', 'sbin/charger', 'init.recovery.hlthchrg.rc', 'sbin/me.twrp.twrpapp.apk', 'sbin/privapp-permissions-twrpapp.xml'}


def drop(name):
    if name in DROP:
        return True
    return name.startswith('twres/languages/') and name.rsplit('/', 1)[1] not in KEEP_LANG


def main(source, out):
    entries, trailer, _ = parse(Path(source).read_bytes())
    gone = [e.name for e in entries if drop(e.name)]
    assert set(DROP) <= set(gone), set(DROP) - set(gone)
    assert sum(n.startswith('twres/languages/') for n in gone) == 17
    entries = [e for e in entries if not drop(e.name)]
    by = {e.name: e for e in entries}
    lst = [l for l in by[LIST].data.decode().split('\n') if not drop(l)]
    sums = [l for l in by[SUMS].data.decode().split('\n') if not (l[66:68] == './' and drop(l[68:]))]
    by[LIST].data = '\n'.join(lst).encode()
    hit = [i for i, l in enumerate(sums) if l.endswith('  ./' + LIST)]
    assert len(hit) == 1
    sums[hit[0]] = sha(by[LIST].data) + '  ./' + LIST
    by[SUMS].data = '\n'.join(sums).encode()
    result = serialize(entries, trailer)
    Path(out).write_bytes(result)
    print(out, len(result), sha(result), len(entries), 'removed=%d' % len(gone), sep='\t')


if __name__ == '__main__':
    main(*sys.argv[1:])
