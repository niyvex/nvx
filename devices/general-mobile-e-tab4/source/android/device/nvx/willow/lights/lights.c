/*
 * nvx Willow legacy lights HAL (backlight only).
 * Android sends 0-255; the pwm-backlight device has max_brightness 7.
 * 0 -> 0 (screen off); non-zero -> 1..max-1 by Settings slider position (v2).
 */
#define LOG_TAG "lights.mehmet"
#include <errno.h>
#include <fcntl.h>
#include <pthread.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>
#include <math.h>
#include <log/log.h>
#include <hardware/lights.h>

#define BL_DIR "/sys/class/backlight/backlight/"

static pthread_mutex_t g_lock = PTHREAD_MUTEX_INITIALIZER;
static int g_max = -1;

static int read_int(const char *path) {
    char buf[16] = {0};
    int fd = open(path, O_RDONLY | O_CLOEXEC);
    if (fd < 0) return -errno;
    int n = read(fd, buf, sizeof(buf) - 1);
    close(fd);
    return n > 0 ? atoi(buf) : -EINVAL;
}

static int write_int(const char *path, int v) {
    char buf[16];
    int fd = open(path, O_WRONLY | O_CLOEXEC);
    if (fd < 0) { ALOGE("open %s: %s", path, strerror(errno)); return -errno; }
    int n = snprintf(buf, sizeof(buf), "%d\n", v);
    int r = write(fd, buf, n) == n ? 0 : -errno;
    close(fd);
    return r;
}

/*
 * v2 (2026-12-08): the top DT level (255 = 100 % PWM duty) blanks the panel,
 * so only levels 1..max-1 are used. The Settings slider is HLG-gamma (SettingsLib
 * BrightnessUtils): the lower half of the slider is only brightness 10..30, so a
 * linear map left it stuck on level 1. Map by slider position instead.
 */
#define BR_MIN 10  /* config_screenBrightnessSettingMinimum */
#define BR_MAX 255
static double slider_pos(int b) {
    if (b <= BR_MIN) return 0.0;
    if (b >= BR_MAX) return 1.0;
    double n = (double)(b - BR_MIN) / (BR_MAX - BR_MIN) * 12.0;
    double g = n <= 1.0 ? sqrt(n) * 0.5 : 0.17883277 * log(n - 0.28466892) + 0.55991073;
    return g < 0 ? 0 : (g > 1 ? 1 : g);
}

/* exported for the host unit test */
int willow_scale(int b, int max) {
    if (b <= 0 || max <= 0) return 0;
    int top = max > 1 ? max - 1 : max;   /* skip the blanking 100 % level */
    int l = 1 + (int)(slider_pos(b) * (top - 1) + 0.5);
    return l < 1 ? 1 : (l > top ? top : l);
}

static int rgb_to_brightness(const struct light_state_t *s) {
    int c = s->color & 0x00ffffff;
    return ((77 * ((c >> 16) & 0xff)) + (150 * ((c >> 8) & 0xff)) + (29 * (c & 0xff))) >> 8;
}

static int set_light_backlight(struct light_device_t *dev, const struct light_state_t *s) {
    (void)dev;
    if (!s) return -EINVAL;
    pthread_mutex_lock(&g_lock);
    if (g_max <= 0) g_max = read_int(BL_DIR "max_brightness");
    int lvl = willow_scale(rgb_to_brightness(s), g_max);
    int r = write_int(BL_DIR "brightness", lvl);
    pthread_mutex_unlock(&g_lock);
    return r;
}

static int close_lights(struct light_device_t *dev) {
    free(dev);
    return 0;
}

static int open_lights(const struct hw_module_t *module, const char *name, struct hw_device_t **device) {
    if (strcmp(LIGHT_ID_BACKLIGHT, name) != 0) return -EINVAL;
    struct light_device_t *dev = calloc(1, sizeof(*dev));
    if (!dev) return -ENOMEM;
    dev->common.tag = HARDWARE_DEVICE_TAG;
    dev->common.version = 0;
    dev->common.module = (struct hw_module_t *)module;
    dev->common.close = (int (*)(struct hw_device_t *))close_lights;
    dev->set_light = set_light_backlight;
    *device = (struct hw_device_t *)dev;
    return 0;
}

static struct hw_module_methods_t lights_module_methods = { .open = open_lights };

struct hw_module_t HAL_MODULE_INFO_SYM = {
    .tag = HARDWARE_MODULE_TAG,
    .version_major = 1,
    .version_minor = 0,
    .id = LIGHTS_HARDWARE_MODULE_ID,
    .name = "Willow backlight",
    .author = "The Android Open Source Project",
    .methods = &lights_module_methods,
};
