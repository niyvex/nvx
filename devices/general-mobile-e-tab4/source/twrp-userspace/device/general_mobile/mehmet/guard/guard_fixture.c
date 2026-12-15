/* Host-only fixture: compiles the proposed guard logic with a mocked syscall layer. No ARM code, no block device. */
#include <setjmp.h>
#include <stdio.h>
#include <string.h>
#include <stdlib.h>
void guard_main(unsigned long *stack);
static jmp_buf out;
enum { END_EXEC = 1, END_HOLD = 2 };
static struct dev { int present; unsigned long sectors; int ro; int setro_fail, getro_lies, delay, open_error; } d[256];
static int pid, mknod_fail, unlink_fail, marker_exists, rename_fail, exec_fail, kmsg_fail;
static unsigned cur; static int renamed, executed, held; static char klog[4096], mark[128]; static int rozero;
static const unsigned long geo[][2] = {{0,30777344},{1,2048},{2,2048},{3,40960},{4,2},{5,20416},{6,20416},{7,10176},{8,911296},{9,1433536},{10,28229568},{16,8192},{32,8192}};
/* Sysfs values and dirents are owned by the fixture. No call dispatches to the host OS. */
#define SYSROOT "/.nvj-sys"
#define SYSBLOCK SYSROOT "/block"
#define ATTR(disk, file) SYSBLOCK "/" disk "/" file

static const struct attr {
    const char *path;
    const char *value;
} attrs[] = {
    {ATTR("mmcblk0", "write_lock"), "1\n"},
    {ATTR("mmcblk0", "ro"), "1\n"},
    {ATTR("mmcblk0", "dev"), "179:0\n"},
    {ATTR("mmcblk0", "size"), "30777344\n"},
    {ATTR("mmcblk0boot0", "write_lock"), "1\n"},
    {ATTR("mmcblk0boot0", "ro"), "1\n"},
    {ATTR("mmcblk0boot0", "dev"), "179:16\n"},
    {ATTR("mmcblk0boot0", "size"), "8192\n"},
    {ATTR("mmcblk0boot1", "write_lock"), "1\n"},
    {ATTR("mmcblk0boot1", "ro"), "1\n"},
    {ATTR("mmcblk0boot1", "dev"), "179:32\n"},
    {ATTR("mmcblk0boot1", "size"), "8192\n"},
    {ATTR("mmcblk0", "device/type"), "MMC\n"},
    {ATTR("mmcblk1", "device/type"), "SD\n"},
};
enum { ATTR_COUNT = sizeof attrs / sizeof attrs[0], ATTR_FD = 200, BLOCK_DIR_FD = 220 };
static const char *values[ATTR_COUNT];
static const char *entries[9];
static int sysdir, mounted, dir_open, dir_index;
static int mount_fail, mkdir_fail, dir_open_fail, dir_read_fail, dir_close_fail;
static int umount_fail, rmdir_fail, malformed_dirent;
static int open_fail, read_fail, close_fail, attr_open, attr_delay, short_read;
static size_t attr_offset;

static void require(int valid)
{
    if (!valid) {
        fprintf(stderr, "guard called mock with unexpected arguments\n");
        exit(2);
    }
}

static long mock_sysfs_open(const char *path, long flags)
{
    require(mounted);
    if (!strcmp(path, SYSBLOCK)) {
        require(flags == 040000 && !dir_open);
        if (dir_open_fail) return -13;
        dir_open = 1;
        return BLOCK_DIR_FD;
    }
    require(flags == 0 && attr_open == -1);
    for (int i = 0; i < ATTR_COUNT; ++i) {
        if (strcmp(path, attrs[i].path)) continue;
        if (i == open_fail || !values[i]) return -2;
        if (i == attr_delay) {
            attr_delay = -1;
            return -2;
        }
        attr_open = i;
        attr_offset = 0;
        return ATTR_FD + i;
    }
    return -2;
}

static long mock_sysfs_read(long fd, char *buf, size_t size)
{
    require(attr_open >= 0 && fd == ATTR_FD + attr_open && size > 0 && mounted);
    if (attr_open == read_fail) return -5;
    const char *value = values[attr_open] + attr_offset;
    size_t n = strlen(value);
    if (short_read && n > 1) n = 1;
    if (n > size) n = size;
    memcpy(buf, value, n);
    attr_offset += n;
    return n;
}

static long mock_getdents(long fd, unsigned char *buf, size_t size)
{
    require(fd == BLOCK_DIR_FD && dir_open && mounted);
    if (dir_read_fail) return -5;
    if (!entries[dir_index]) return 0;
    const char *name = entries[dir_index++];
    size_t n = strlen(name);
    size_t reclen = (19 + n + 1 + 7) & ~(size_t)7;
    require(size >= reclen);
    memset(buf, 0, reclen);
    buf[16] = malformed_dirent ? 1 : reclen;
    memcpy(buf + 19, name, n);
    return reclen;
}

long guard_syscall(long n, long a, long b, long c, long arg3, long arg4)
{
    const char *p = (const char *)a;
    switch (n) {
    case 20: return pid;
    case 39:
        require(!sysdir && !strcmp(p, SYSROOT) && b == 0700);
        if (mkdir_fail) return -17;
        sysdir = 1;
        return 0;
    case 21:
        require(sysdir && !mounted && !strcmp(p, "sysfs") &&
                !strcmp((const char *)b, SYSROOT) && !strcmp((const char *)c, "sysfs") &&
                arg3 == 15 && arg4 == 0);
        if (mount_fail) return -1;
        mounted = 1;
        return 0;
    case 3: return mock_sysfs_read(a, (char *)b, c);
    case 217: return mock_getdents(a, (unsigned char *)b, c);
    case 52:
        require(!strcmp(p, SYSROOT) && b == 0 && mounted && !dir_open && attr_open == -1);
        if (umount_fail) return -16;
        mounted = 0;
        return 0;
    case 40:
        require(sysdir && !mounted && !strcmp(p, SYSROOT));
        if (rmdir_fail) return -5;
        sysdir = 0;
        return 0;
    case 14: if (!strcmp(p, "/.nvj-kmsg")) return kmsg_fail ? -1 : 0; if (mknod_fail) return -1; cur = c & 255; return 0;
    case 10: return unlink_fail ? -1 : 0;
    case 5:
        if (!strcmp(p, "/.nvj-kmsg")) return kmsg_fail ? -2 : 100;
        if (!strcmp(p, "/kernivra-protected")) return marker_exists ? -17 : 101;
        if (!strncmp(p, SYSBLOCK, sizeof SYSBLOCK - 1)) return mock_sysfs_open(p, b);
        if (d[cur].open_error) return -d[cur].open_error;
        if (!d[cur].present) return -6;
        if (d[cur].delay > 0) { d[cur].delay--; return -6; }
        return 10 + cur;
    case 6:
        if (a == BLOCK_DIR_FD) {
            require(dir_open);
            dir_open = 0;
            return dir_close_fail ? -5 : 0;
        }
        if (a >= ATTR_FD && a < ATTR_FD + ATTR_COUNT) {
            require(a == ATTR_FD + attr_open);
            attr_open = -1;
            return a == ATTR_FD + close_fail ? -5 : 0;
        }
        return 0;
    case 4: if (a == 100) strncat(klog, (const char *)b, c); else if (a == 101) memcpy(mark, (const char *)b, c < 127 ? c : 127); return c;
    case 54: { struct dev *x = &d[a - 10];
        if (b == 0x125d) { int v = *(int *)c; if (v != 1) rozero++; if (x->setro_fail) return -5; x->ro = v; return 0; }
        if (b == 0x125e) { *(int *)c = x->getro_lies ? 0 : x->ro; return 0; }
        if (b == 0x1260) { *(unsigned long *)c = x->sectors; return 0; }
        return -25; }
    case 38: require(!strcmp(p, "/init.android") && !strcmp((const char *)b, "/init")); if (rename_fail) return -1; renamed = 1; return 0;
    case 11: require(!strcmp(p, "/init")); if (exec_fail) return -8; executed = 1; longjmp(out, END_EXEC);
    case 162: if (((long *)a)[1] == 500000000) { held = 1; longjmp(out, END_HOLD); } return 0;
    }
    fprintf(stderr, "unexpected syscall %ld\n", n); exit(2);
}
static void reset(void)
{
    memset(d, 0, sizeof d); for (unsigned i = 0; i < 13; ++i) { d[geo[i][0]].present = 1; d[geo[i][0]].sectors = geo[i][1]; }
    for (int i = 0; i < ATTR_COUNT; ++i) values[i] = attrs[i].value;
    memset(entries, 0, sizeof entries);
    entries[0] = ".";
    entries[1] = "..";
    entries[2] = "loop0";
    entries[3] = "mmcblk0";
    entries[4] = "mmcblk0boot0";
    entries[5] = "mmcblk0boot1";
    sysdir = mounted = dir_open = dir_index = 0;
    mount_fail = mkdir_fail = dir_open_fail = dir_read_fail = dir_close_fail = 0;
    umount_fail = rmdir_fail = malformed_dirent = short_read = 0;
    open_fail = read_fail = close_fail = attr_open = attr_delay = -1;
    attr_offset = 0;
    pid = 1; mknod_fail = unlink_fail = marker_exists = rename_fail = exec_fail = kmsg_fail = 0; renamed = executed = held = rozero = 0; klog[0] = mark[0] = 0;
}
static int fails, total;
static void run(const char *name, int expect_exec, int all_present_ro_expected, const char *logneedle)
{
    static unsigned long stack[8] = {1, 0, 0, 0};
    int r = setjmp(out); if (!r) guard_main(stack);
    int ok = 1; total++;
    if (expect_exec) ok = executed && renamed && !held && !mounted && !sysdir && strstr(mark, "areas=13/13") && strstr(mark, "write_lock=3/3") && strstr(mark, "host-static-only");
    else ok = held && !executed && (!renamed || exec_fail);
    if (all_present_ro_expected) for (int m = 0; m < 48; ++m) if (d[m].present && !d[m].setro_fail && !d[m].ro) { ok = 0; printf("  minor %d not protected\n", m); }
    if (rozero) ok = 0;                                  /* must never write a zero read-only flag */
    if (logneedle && !kmsg_fail && !strstr(klog, logneedle)) ok = 0;
    printf("%s %s (exec=%d renamed=%d held=%d) %s", ok ? "PASS" : "FAIL", name, executed, renamed, held, klog[0] ? "log: " : "\n");
    if (klog[0]) { for (char *q = klog; *q; ++q) putchar(*q == '\n' ? ' ' : *q); putchar('\n'); }
    fails += !ok;
}
int main(void)
{
    reset(); run("success", 1, 1, "OK areas 13");
    reset(); d[0].delay = 5; d[9].delay = 99; run("late_discovery_within_budget", 1, 1, 0);
    reset(); pid = 2; run("not_pid1", 0, 0, "reason 1");
    reset(); d[9].present = 0; run("missing_partition", 0, 1, "reason 3");
    reset(); d[9].sectors++; run("wrong_geometry", 0, 1, "reason 5");
    reset(); d[0].sectors = 61071360; run("other_emmc_size", 0, 1, "reason 5");
    reset(); d[11].present = 1; d[11].sectors = 100; run("unexpected_extra_partition_is_protected_and_holds", 0, 1, "reason 4");
    reset(); d[33].present = 1; d[33].sectors = 8; run("unexpected_boot_minor", 0, 1, "reason 4");
    reset(); d[6].setro_fail = 1; run("setro_failure", 0, 1, "reason 6");
    reset(); d[5].getro_lies = 1; run("readonly_not_confirmed", 0, 1, "reason 7");
    reset(); mknod_fail = 1; run("mknod_failure", 0, 0, "reason 2");
    reset(); unlink_fail = 1; run("unlink_failure", 0, 0, "reason 2");
    reset(); marker_exists = 1; run("marker_already_exists", 0, 1, "reason 9");
    reset(); rename_fail = 1; run("rename_failure", 0, 1, "reason 10");
    reset(); exec_fail = 1; run("exec_failure", 0, 1, "reason 11");
    reset(); kmsg_fail = 1; run("no_kmsg_success", 1, 1, 0);
    reset(); kmsg_fail = 1; d[9].present = 0; run("no_kmsg_still_holds", 0, 1, 0);
    reset(); d[11].open_error = 13; run("unreadable_extra_minor", 0, 1, "reason 22");
    reset(); d[11].open_error = 19; run("absent_minor_enodev", 1, 1, 0);
    reset(); short_read = 1; attr_delay = 4; run("split_reads_and_delayed_attribute", 1, 1, 0);
    reset(); entries[6] = "mmcblk1"; run("external_sd_allowed", 1, 1, 0);
    reset(); entries[6] = "mmcblk1"; values[13] = "SDcombo\n"; run("external_sdcombo_allowed", 1, 1, 0);
    reset(); entries[6] = "mmcblk1"; values[13] = "MMC\n"; run("second_emmc_rejected", 0, 1, "reason 15");
    reset(); entries[6] = "mmcblk1"; values[13] = "SD\nextra"; run("external_type_suffix_rejected", 0, 1, "reason 15");
    reset(); entries[6] = "mmcblk1"; values[13] = NULL; run("unknown_external_card_rejected", 0, 1, "reason 16");
    reset(); entries[6] = "mmcblk0gp0"; run("unexpected_emmc_disk_rejected", 0, 1, "reason 15");
    reset(); entries[6] = "mmcblk0boot0"; run("duplicate_emmc_disk_rejected", 0, 1, "reason 15");
    reset(); entries[5] = NULL; run("unlisted_expected_disk_rejected", 0, 1, "reason 15");
    reset(); mkdir_fail = 1; run("private_directory_already_exists", 0, 1, "reason 12");
    reset(); mount_fail = 1; run("sysfs_mount_failure", 0, 1, "reason 13");
    reset(); dir_open_fail = 1; run("sysfs_dir_open_failure", 0, 1, "reason 14");
    reset(); dir_read_fail = 1; run("sysfs_dir_read_failure", 0, 1, "reason 14");
    reset(); dir_close_fail = 1; run("sysfs_dir_close_failure", 0, 1, "reason 14");
    reset(); malformed_dirent = 1; run("malformed_dirent_rejected", 0, 1, "reason 14");
    reset(); umount_fail = 1; run("sysfs_unmount_failure", 0, 1, "reason 20");
    reset(); rmdir_fail = 1; run("sysfs_rmdir_failure", 0, 1, "reason 21");
    reset(); values[0] = "1\nextra"; run("lock_value_must_match_exactly", 0, 1, "reason 18");
    reset(); values[4] = ""; run("empty_lock_rejected", 0, 1, "reason 18");
    reset(); values[8] = "111111111111111111111111111111111111111"; run("oversize_lock_rejected", 0, 1, "reason 18");
    for (int i = 0; i < ATTR_COUNT - 1; ++i) {
        char name[90];
        reset(); open_fail = i; snprintf(name, sizeof name, "missing_%s", attrs[i].path); run(name, 0, 1, "reason 16");
        reset(); read_fail = i; snprintf(name, sizeof name, "unreadable_%s", attrs[i].path); run(name, 0, 1, "reason 17");
        reset(); close_fail = i; snprintf(name, sizeof name, "close_failed_%s", attrs[i].path); run(name, 0, 1, "reason 19");
        reset(); values[i] = "0\n"; snprintf(name, sizeof name, "mismatch_%s", attrs[i].path); run(name, 0, 1, "reason 18");
    }
    printf("scenarios=%d failures=%d\n", total, fails); return fails ? 1 : 0;
}
