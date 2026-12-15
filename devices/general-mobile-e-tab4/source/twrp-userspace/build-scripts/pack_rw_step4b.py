#!/usr/bin/env python3
"""Step 4B p8-guarded TWRP ramdisk packer.
Removes /cache (mmcblk1p8) and protected partitions (p1/p5/p6/p7) from recovery.fstab;
exposes mmcblk1p8 only as emmc /boot (display="Boot (p8 v2)";backup=1;flashimg=1).
Usage: pack_rw_step4b.py STRIPPED.cpio OUT.cpio"""
import sys
from pathlib import Path

R = Path('$TOP')
sys.path.insert(0, str(R / 'recovery/_scratch/r07/staging/device/general_mobile/mehmet/guard'))
sys.dont_write_bytecode = True
from cpiolib import parse, serialize, sha

SUMS = 'ramdisk-files.sha256sum'
USB_RC = R / 'build/R21-TWRP/src/init.recovery.usb.rc'

FSTAB = b"""# Linux 7.1.1 names the eMMC mmcblk1 (DT alias). Step 4B p8-guarded recovery:
# - mmcblk1p8 is NOT mounted or wiped as cache (protects v2 boot.img).
# - mmcblk1p8 is exposed only as emmc Boot (p8 v2) image target.
# - p1/p3/p5/p6/p7/boot0/boot1 intentionally omitted so TWRP cannot flash or wipe them.
/misc       emmc  /dev/block/mmcblk1p2
/boot       emmc  /dev/block/mmcblk1p8  flags=display="Boot (p8 v2)";backup=1;flashimg=1
/system     ext4  /dev/block/mmcblk1p9
/data       ext4  /dev/block/mmcblk1p10
"""


def main(source, out):
    entries, trailer, _ = parse(Path(source).read_bytes())
    by = {e.name: e for e in entries}
    assert 'init.android' not in by and len(by) == len(entries)
    sums = by[SUMS].data.decode().split('\n')
    for name, data in (('init.recovery.usb.rc', USB_RC.read_bytes()), ('etc/recovery.fstab', FSTAB)):
        by[name].data = data
        hit = [i for i, l in enumerate(sums) if l.endswith('  ./' + name)]
        assert len(hit) == 1, name
        sums[hit[0]] = sha(data) + '  ./' + name
    by[SUMS].data = '\n'.join(sums).encode()
    result = serialize(entries, trailer)
    assert b'nvx' not in result.lower() and b'emmc-ro' not in result
    assert b'/cache' not in FSTAB
    assert b'mmcblk1p5' not in FSTAB and b'mmcblk1p6' not in FSTAB
    Path(out).write_bytes(result)
    print(out, len(result), sha(result), len(entries), sep='\t')


if __name__ == '__main__':
    main(*sys.argv[1:])
