/* nvx MEHMET eMMC write-protect guard v3 (R07). Based on the R02-06 proposal v2, itself derived from the historical
 * KERNIVRA guard-init.c (sha256 2705c698d0290ead5f10bee97a87cf21993a5f510b9029aafe94945dafd93e1a). NOT run on a device.
 *
 * SCOPE (read carefully). The guard (a) sets the block-layer read-only flag (BLKROSET 1) on every eMMC node and (b) refuses to
 * start Android init unless the running kernel reports its permanent eMMC write lock (K07-02, e0a6a291) through sysfs:
 * write_lock == 1 and ro == 1 on mmcblk0, mmcblk0boot0 and mmcblk0boot1, with the expected dev numbers, sizes and card type,
 * and no other eMMC disk. BLKROSET alone does NOT stop discard, secure erase or raw MMC commands on the 3.0.101 source; only
 * the kernel lock does, and that lock is verified on HOST/STATIC level only. This guard is NOT a security boundary.
 *
 * The guard never probes the lock (no BLKROSET 0, no discard, no raw command): on a kernel without the lock such a probe would
 * take effect. There is no write-enable path anywhere in this file; sysfs is mounted read-only and only read. Any missing,
 * unreadable or different value, and any failed step, ends in HOLD: Android init is not started and there is no reboot. */
typedef unsigned long uptr;
enum {
    SYS_READ = 3, SYS_MOUNT = 21, SYS_MKDIR = 39, SYS_RMDIR = 40, SYS_UMOUNT2 = 52, SYS_GETDENTS64 = 217,
    O_RDONLY_ = 0, O_DIRECTORY_ARM = 040000, MS_RDONLY_ = 1, MS_NOSUID_ = 2, MS_NODEV_ = 4, MS_NOEXEC_ = 8,
    SYSFS_ATTEMPTS = 100, ENXIO_ = 6, ENODEV_ = 19,
    SYS_WRITE = 4, SYS_OPEN = 5, SYS_CLOSE = 6, SYS_UNLINK = 10, SYS_EXECVE = 11, SYS_MKNOD = 14, SYS_GETPID = 20,
    SYS_RENAME = 38, SYS_IOCTL = 54, SYS_NANOSLEEP = 162,
    BLKROSET = 0x125d, BLKROGET = 0x125e, BLKGETSIZE = 0x1260, O_NONBLOCK_ = 0x800, O_WRONLY_ = 1, O_CREAT_EXCL_WRONLY = 0xc1,
    S_IFBLK_ = 0060000, S_IFCHR_ = 0020000, EMMC_MAJOR = 179, MINORS = 48 /* mmcblk0: 0-15 (CONFIG_MMC_BLOCK_MINORS=16), boot0 16-31, boot1 32-47 */
};
#ifdef NVJ_HOST_TEST
long guard_syscall(long number, long a0, long a1, long a2, long a3, long a4);
#define call5 guard_syscall
#define GUARD_NORETURN
#else
static inline long call5(long number, long arg0, long arg1, long arg2, long arg3, long arg4)
{
    register long r0 __asm__("r0") = arg0;
    register long r1 __asm__("r1") = arg1;
    register long r2 __asm__("r2") = arg2;
    register long r3 __asm__("r3") = arg3;
    register long r4 __asm__("r4") = arg4;
    register long r7 __asm__("r7") = number;
    __asm__ volatile("svc #0" : "+r"(r0) : "r"(r1), "r"(r2), "r"(r3), "r"(r4), "r"(r7) : "memory", "cc");
    return r0;
}
#define GUARD_NORETURN __attribute__((noreturn))
#endif
#define call(n, a, b, c) call5((n), (a), (b), (c), 0, 0)
#define S(x) ((long)(uptr)(x))

struct emmc_area { unsigned minor; unsigned long sectors; };
/* Exact table of the historical guard (13/13 observed on the stock 3.0.40 kernel, K00e). NOT confirmed on a rebuilt kernel. */
static const struct emmc_area areas[] = {
    {0, 30777344}, {1, 2048}, {2, 2048}, {3, 40960}, {4, 2}, {5, 20416}, {6, 20416},
    {7, 10176}, {8, 911296}, {9, 1433536}, {10, 28229568}, {16, 8192}, {32, 8192},
};
#define NAREAS (sizeof(areas) / sizeof(areas[0]))
static const char node[] = "/.nvj-emmc";
static const char kmsg_node[] = "/.nvj-kmsg";
static const char marker[] = "/kernivra-protected";
static const char init_path[] = "/init";
static const char original_init[] = "/init.android";

/* Reason codes 0-11 are unchanged from v2; 12-21 are the sysfs write-lock checks. */
enum { F_NONE, F_NOT_PID1, F_MKNOD, F_MISSING, F_UNEXPECTED, F_SIZE, F_SETRO, F_GETRO, F_CLOSE, F_MARKER, F_RENAME, F_EXEC,
       F_SYSMKDIR, F_SYSMOUNT, F_SYSLIST, F_SYSDISK, F_ATTR_MISSING, F_ATTR_READ, F_ATTR_VALUE, F_ATTR_CLOSE, F_SYSUMOUNT, F_SYSRMDIR,
       F_BLKOPEN };

static void pause_ns(long nanoseconds)
{
    const long delay[2] = {0, nanoseconds};
    call(SYS_NANOSLEEP, S(delay), 0, 0);
}

static void say(const char *text, unsigned value)
{
    char line[96];
    unsigned n = 0;
    const char *p = "<2>nvx-guard: ";
    while (*p) line[n++] = *p++;
    while (*text && n < 80) line[n++] = *text++;
    line[n++] = ' ';
    unsigned hundreds = 0, tens = 0;            /* no division: freestanding build links no libgcc */
    while (value >= 100) { value -= 100; ++hundreds; }
    while (value >= 10) { value -= 10; ++tens; }
    if (hundreds) line[n++] = '0' + (hundreds > 9 ? 9 : hundreds);
    if (hundreds || tens) line[n++] = '0' + tens;
    line[n++] = '0' + value;
    line[n++] = '\n';
    long fd = call(SYS_OPEN, S(kmsg_node), O_WRONLY_, 0);
    if (fd >= 0) {
        call(SYS_WRITE, fd, S(line), n);
        call(SYS_CLOSE, fd, 0, 0);
    }
}

static GUARD_NORETURN void hold(unsigned reason, unsigned minor)
{
    /* Running Android init after any error would defeat the guard. No reboot: the failure stays observable. */
    say("HOLD reason", reason);
    say("HOLD minor", minor);
    for (;;)
        pause_ns(500000000);
}

/* Returns a read-only-flag result for one minor: 0 = node absent, 1 = present and protected+verified, negative = -reason. */
static int protect_minor(unsigned minor, unsigned attempts, unsigned long *sectors)
{
    long fd = -1;
    *sectors = 0;
    if (call(SYS_MKNOD, S(node), S_IFBLK_ | 0600, (EMMC_MAJOR << 8) | minor) < 0)
        return -F_MKNOD;
    for (unsigned attempt = 0; attempt < attempts; ++attempt) {
        fd = call(SYS_OPEN, S(node), O_NONBLOCK_, 0);
        if (fd >= 0 || (fd != -ENXIO_ && fd != -ENODEV_))
            break;
        if (attempt + 1 < attempts)
            pause_ns(100000000);   /* MMC discovery can finish after the kernel starts the initramfs */
    }
    if (call(SYS_UNLINK, S(node), 0, 0) < 0)
        return -F_MKNOD;
    if (fd < 0)
        return (fd == -ENXIO_ || fd == -ENODEV_) ? 0 : -F_BLKOPEN;
    int one = 1, readback = 0, result = 1;
    if (call(SYS_IOCTL, fd, BLKROSET, S(&one)) != 0)          /* protect before judging */
        result = -F_SETRO;
    if (call(SYS_IOCTL, fd, BLKROGET, S(&readback)) != 0 || readback != 1)
        result = result < 0 ? result : -F_GETRO;
    if (call(SYS_IOCTL, fd, BLKGETSIZE, S(sectors)) != 0)
        result = result < 0 ? result : -F_SIZE;
    if (call(SYS_CLOSE, fd, 0, 0) != 0)
        result = result < 0 ? result : -F_CLOSE;
    return result;
}

static const struct emmc_area *expected(unsigned minor)
{
    for (unsigned n = 0; n < NAREAS; ++n)
        if (areas[n].minor == minor)
            return &areas[n];
    return 0;
}

/* Private mount point: not /sys, so nothing mounted or created by others is trusted. */
#define SYSDIR "/.nvj-sys"
static const char sys_dir[] = SYSDIR;
static const char sys_block[] = SYSDIR "/block";
static const char sys_type[] = "sysfs";

struct attr { const char *path; const char *want; };
#define DISK(name, devno, sectors) \
    {SYSDIR "/block/" name "/write_lock", "1\n"}, {SYSDIR "/block/" name "/ro", "1\n"}, \
    {SYSDIR "/block/" name "/dev", devno "\n"}, {SYSDIR "/block/" name "/size", sectors "\n"}
enum { ATTRS_PER_DISK = 4, NDISKS = 3 };
/* write_lock first on every disk: its absence is the signature of a kernel without the lock. */
static const struct attr attrs[] = {
    DISK("mmcblk0", "179:0", "30777344"),
    DISK("mmcblk0boot0", "179:16", "8192"),
    DISK("mmcblk0boot1", "179:32", "8192"),
    {SYSDIR "/block/mmcblk0/device/type", "MMC\n"},
};
#define NATTRS (sizeof(attrs) / sizeof(attrs[0]))
static const char *const emmc_disks[NDISKS] = {"mmcblk0", "mmcblk0boot0", "mmcblk0boot1"};

static unsigned length(const char *s)
{
    unsigned n = 0;
    while (s[n]) ++n;
    return n;
}

static int equal(const char *a, const char *b)
{
    while (*a && *a == *b) { ++a; ++b; }
    return *a == *b;
}

/* Reads a whole small attribute. Returns the byte count, or negative -reason. Never opens for writing. */
static long read_attr(const char *path, char *buf, unsigned size, unsigned attempts)
{
    long fd = -1;
    for (unsigned attempt = 0; attempt < attempts; ++attempt) {
        fd = call(SYS_OPEN, S(path), O_RDONLY_, 0);
        if (fd >= 0)
            break;
        if (attempt + 1 < attempts)
            pause_ns(100000000);   /* the sysfs entry of a just-discovered disk may trail its block node */
    }
    if (fd < 0)
        return -F_ATTR_MISSING;
    long total = 0, result = 0;
    for (unsigned reads = 0; ; ++reads) {
        long n = call(SYS_READ, fd, S(buf + total), size - total);
        if (n < 0 || n > (long)(size - total) || reads > size) { result = -F_ATTR_READ; break; }
        if (n == 0) break;
        total += n;
        if (total >= (long)size) { result = -F_ATTR_VALUE; break; }   /* longer than anything expected */
    }
    if (call(SYS_CLOSE, fd, 0, 0) != 0 && result == 0)
        result = -F_ATTR_CLOSE;
    return result < 0 ? result : total;
}

static unsigned check_attr(const struct attr *a)
{
    char buf[32];
    long n = read_attr(a->path, buf, sizeof(buf), SYSFS_ATTEMPTS);
    if (n < 0)
        return (unsigned)-n;
    if (n != (long)length(a->want))
        return F_ATTR_VALUE;
    for (long i = 0; i < n; ++i)
        if (buf[i] != a->want[i])
            return F_ATTR_VALUE;
    return F_NONE;
}

/* A /sys/block name starting with "mmcblk" that is not one of the three expected eMMC disks is accepted only if it is a
 * whole disk mmcblkN (N >= 1) whose card reports an SD type. Everything else is an unexpected eMMC area or second eMMC. */
static unsigned check_other_disk(const char *name)
{
    unsigned i = 6;
    if (name[i] < '1' || name[i] > '9')
        return F_SYSDISK;
    while (name[i] >= '0' && name[i] <= '9') ++i;
    if (name[i] || i > 9)
        return F_SYSDISK;
    char path[64];
    unsigned n = 0;
    for (const char *p = SYSDIR "/block/"; *p; ++p) path[n++] = *p;
    for (const char *p = name; *p; ++p) path[n++] = *p;
    for (const char *p = "/device/type"; *p; ++p) path[n++] = *p;
    path[n] = 0;
    char buf[16];
    long r = read_attr(path, buf, sizeof(buf) - 1, 1);
    if (r < 0)
        return (unsigned)-r;
    buf[r] = 0;
    return ((r == 3 && equal(buf, "SD\n")) || (r == 8 && equal(buf, "SDcombo\n"))) ? F_NONE : F_SYSDISK;
}

/* Every mmcblk entry of /sys/block must be accounted for, and all three eMMC disks must be listed exactly once. */
static unsigned check_disk_set(unsigned *bad)
{
    unsigned long long storage[128];
    unsigned char *buf = (unsigned char *)storage;
    long fd = call(SYS_OPEN, S(sys_block), O_DIRECTORY_ARM, 0);
    if (fd < 0)
        return F_SYSLIST;
    unsigned seen[NDISKS] = {0, 0, 0}, failure = F_NONE;
    for (unsigned batches = 0; failure == F_NONE; ++batches) {
        long n = call(SYS_GETDENTS64, fd, S(buf), sizeof(storage));
        if (n == 0) break;
        if (n < 0 || n > (long)sizeof(storage) || batches > 512) { failure = F_SYSLIST; break; }
        long pos = 0;
        while (pos < n && failure == F_NONE) {
            /* struct linux_dirent64: u64 ino, s64 off, u16 reclen (little endian), u8 type, char name[] */
            if (n - pos < 20) { failure = F_SYSLIST; break; }
            long reclen = buf[pos + 16] | (buf[pos + 17] << 8);
            if (reclen < 24 || reclen % 8 || reclen > n - pos) { failure = F_SYSLIST; break; }
            const char *name = (const char *)(buf + pos + 19);
            long end = 0;
            while (end < reclen - 19 && name[end]) ++end;
            if (end == reclen - 19) { failure = F_SYSLIST; break; }
            if (end >= 6 && name[0] == 'm' && name[1] == 'm' && name[2] == 'c' && name[3] == 'b' && name[4] == 'l' && name[5] == 'k') {
                unsigned k = 0;
                while (k < NDISKS && !equal(name, emmc_disks[k])) ++k;
                if (k < NDISKS) ++seen[k];
                else failure = check_other_disk(name);
            }
            pos += reclen;
        }
    }
    if (call(SYS_CLOSE, fd, 0, 0) != 0 && failure == F_NONE)
        failure = F_SYSLIST;
    for (unsigned k = 0; k < NDISKS && failure == F_NONE; ++k)
        if (seen[k] != 1) { failure = F_SYSDISK; *bad = k; }
    return failure;
}

/* Returns only if the kernel reports the eMMC write lock on exactly the expected disks; every other outcome holds. */
static void require_write_lock(void)
{
    if (call(SYS_MKDIR, S(sys_dir), 0700, 0) != 0)
        hold(F_SYSMKDIR, 0);
    if (call5(SYS_MOUNT, S(sys_type), S(sys_dir), S(sys_type), MS_RDONLY_ | MS_NOSUID_ | MS_NODEV_ | MS_NOEXEC_, 0) != 0)
        hold(F_SYSMOUNT, 0);
    for (unsigned n = 0; n < NATTRS; ++n) {
        unsigned why = check_attr(&attrs[n]);
        if (why != F_NONE)
            hold(why, n);              /* "HOLD minor" carries the attribute index here: 4*disk + {write_lock,ro,dev,size}; 12 = type */
    }
    unsigned bad = 0;
    unsigned why = check_disk_set(&bad);
    if (why != F_NONE)
        hold(why, bad);
    if (call(SYS_UMOUNT2, S(sys_dir), 0, 0) != 0)
        hold(F_SYSUMOUNT, 0);
    if (call(SYS_RMDIR, S(sys_dir), 0, 0) != 0)
        hold(F_SYSRMDIR, 0);
}

GUARD_NORETURN void guard_main(unsigned long *stack)
{
    call(SYS_MKNOD, S(kmsg_node), S_IFCHR_ | 0600, (1 << 8) | 11);   /* diagnostics only; failure to create it is not fatal */
    if (call(SYS_GETPID, 0, 0, 0) != 1)
        hold(F_NOT_PID1, 0);

    unsigned failure = F_NONE, bad = 0, found = 0;
    /* Pass 1: walk every candidate minor, disk (minor 0) first. Keep protecting after the first failure. */
    for (unsigned minor = 0; minor < MINORS; ++minor) {
        const struct emmc_area *area = expected(minor);
        unsigned long sectors;
        int r = protect_minor(minor, area ? 100 : 1, &sectors);
        unsigned why = r < 0 ? (unsigned)-r : (r == 0 ? (area ? F_MISSING : F_NONE) : (!area ? F_UNEXPECTED : (sectors != area->sectors ? F_SIZE : F_NONE)));
        if (r != 0 && area && why == F_NONE)
            ++found;
        if (why != F_NONE && failure == F_NONE) { failure = why; bad = minor; }
    }
    if (failure != F_NONE || found != NAREAS)
        hold(failure != F_NONE ? failure : F_MISSING, bad);
    /* Pass 2: re-verify that every expected area is still read-only. */
    for (unsigned n = 0; n < NAREAS; ++n) {
        unsigned long sectors;
        if (protect_minor(areas[n].minor, 1, &sectors) != 1 || sectors != areas[n].sectors)
            hold(F_GETRO, areas[n].minor);
    }

    require_write_lock();

    static const char verified[] = "nvx-emmc-ro-v3 areas=13/13 write_lock=3/3 lock-verified=host-static-only\n";
    long fd = call(SYS_OPEN, S(marker), O_CREAT_EXCL_WRONLY, 0444);
    if (fd < 0 || call(SYS_WRITE, fd, S(verified), sizeof(verified) - 1) != (long)(sizeof(verified) - 1) || call(SYS_CLOSE, fd, 0, 0) < 0)
        hold(F_MARKER, 0);
    say("OK areas", NAREAS);

    /* Keep /init as the real Android init path: second stage re-executes /init and ueventd/watchdogd link to it. */
    if (call(SYS_RENAME, S(original_init), S(init_path), 0) < 0)
        hold(F_RENAME, 0);
    unsigned long argc = stack[0];
    call(SYS_EXECVE, S(init_path), S(stack + 1), S(stack + argc + 2));
    hold(F_EXEC, 0);
}

#ifndef NVJ_HOST_TEST
__asm__(".text\n"
        ".global _start\n"
        ".type _start,%function\n"
        "_start:\n"
        "mov r0, sp\n"
        "b guard_main\n");
#endif
