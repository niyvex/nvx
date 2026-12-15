/*
 * Willow sensors HAL (legacy module, API 1.3) for android.hardware.sensors@1.0-impl.
 * Reads Linux IIO sysfs: accelerometer (bmc150-accel: BMA250 family, i2c-4 0x18)
 * and ambient light (isl29018 driver: ISL29023, i2c-7 0x44). Polled, no IIO buffers.
 * Axis mapping: AXIS_MAP below, device X/Y/Z -> Android X/Y/Z (Android frame:
 * X right, Y up, Z out of the screen, in the device's natural landscape orientation).
 */
#define _GNU_SOURCE
#define LOG_TAG "sensors.willow"
#include <dirent.h>
#include <errno.h>
#include <fcntl.h>
#include <poll.h>
#include <pthread.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>
#include <unistd.h>
#include <log/log.h>
#include <hardware/sensors.h>

#define H_ACCEL 1
#define H_LIGHT 2
#define NSENS 2

/* Android axes = M * chip axes. M comes from the kernel's in_mount_matrix
 * (device tree "mount-matrix" on the accelerometer node), identity if absent,
 * so the orientation is fixed in the DTB without touching this library. */
static float M[9] = { 1, 0, 0, 0, 1, 0, 0, 0, 1 };

struct chan {
    int present, enabled;
    int64_t period_ns, next_ns;
    char path[128];       /* iio:deviceN directory */
    float scale;          /* accel: m/s^2 per LSB */
    float last_lux;
    int light_reported;
};

static struct chan ch[NSENS + 1];
static pthread_mutex_t lock = PTHREAD_MUTEX_INITIALIZER;
static int wake_pipe[2] = { -1, -1 };
static int flush_pending[NSENS + 1];

static struct sensor_t list[NSENS];
static int nlist;

static int64_t now_ns(void) {
    struct timespec t;
    clock_gettime(CLOCK_BOOTTIME, &t);
    return (int64_t)t.tv_sec * 1000000000LL + t.tv_nsec;
}

static int read_str(const char *dir, const char *f, char *buf, size_t n) {
    char p[192];
    snprintf(p, sizeof(p), "%s/%s", dir, f);
    int fd = open(p, O_RDONLY | O_CLOEXEC);
    if (fd < 0) return -errno;
    ssize_t r = read(fd, buf, n - 1);
    close(fd);
    if (r < 0) return -errno;
    buf[r] = 0;
    while (r > 0 && (buf[r - 1] == '\n' || buf[r - 1] == ' ')) buf[--r] = 0;
    return 0;
}

static int read_float(const char *dir, const char *f, float *v) {
    char b[32];
    int e = read_str(dir, f, b, sizeof(b));
    if (e) return e;
    *v = strtof(b, NULL);
    return 0;
}

static void probe(void) {
    DIR *d = opendir("/sys/bus/iio/devices");
    struct dirent *e;
    if (!d) { ALOGE("no /sys/bus/iio/devices"); return; }
    while ((e = readdir(d))) {
        if (strncmp(e->d_name, "iio:device", 10)) continue;
        char dir[128], name[32];
        snprintf(dir, sizeof(dir), "/sys/bus/iio/devices/%s", e->d_name);
        if (read_str(dir, "name", name, sizeof(name))) continue;
        if (!strncmp(name, "bma", 3) || !strncmp(name, "bmc150", 6)) {
            struct chan *c = &ch[H_ACCEL];
            snprintf(c->path, sizeof(c->path), "%s", dir);
            if (read_float(dir, "in_accel_scale", &c->scale) || c->scale <= 0) c->scale = 0.009582f;
            c->present = 1;
            char mm[96];
            if (!read_str(dir, "in_mount_matrix", mm, sizeof(mm))) {
                float v[9];
                if (sscanf(mm, "%f, %f, %f; %f, %f, %f; %f, %f, %f", &v[0], &v[1], &v[2],
                           &v[3], &v[4], &v[5], &v[6], &v[7], &v[8]) == 9)
                    memcpy(M, v, sizeof(M));
            }
            ALOGI("accel %s at %s, scale %f, matrix %g %g %g; %g %g %g; %g %g %g", name, dir,
                  c->scale, M[0], M[1], M[2], M[3], M[4], M[5], M[6], M[7], M[8]);
        } else if (!strncmp(name, "isl290", 6)) {
            struct chan *c = &ch[H_LIGHT];
            snprintf(c->path, sizeof(c->path), "%s", dir);
            c->present = 1;
            ALOGI("light %s at %s", name, dir);
        }
    }
    closedir(d);

    nlist = 0;
    if (ch[H_ACCEL].present) {
        struct sensor_t *s = &list[nlist++];
        memset(s, 0, sizeof(*s));
        s->name = "Accelerometer";
        s->vendor = "Bosch";
        s->version = 1;
        s->handle = H_ACCEL;
        s->type = SENSOR_TYPE_ACCELEROMETER;
        s->maxRange = 2.f * GRAVITY_EARTH;
        s->resolution = ch[H_ACCEL].scale;
        s->power = 0.15f;
        s->minDelay = 20000;      /* 50 Hz */
        s->maxDelay = 1000000;
        s->stringType = SENSOR_STRING_TYPE_ACCELEROMETER;
        s->flags = SENSOR_FLAG_CONTINUOUS_MODE;
    }
    if (ch[H_LIGHT].present) {
        struct sensor_t *s = &list[nlist++];
        memset(s, 0, sizeof(*s));
        s->name = "Light sensor";
        s->vendor = "Intersil";
        s->version = 1;
        s->handle = H_LIGHT;
        s->type = SENSOR_TYPE_LIGHT;
        s->maxRange = 16000.f;
        s->resolution = 1.f;
        s->power = 0.1f;
        s->minDelay = 200000;     /* 5 Hz poll, reported on change */
        s->maxDelay = 1000000;
        s->stringType = SENSOR_STRING_TYPE_LIGHT;
        s->flags = SENSOR_FLAG_ON_CHANGE_MODE;
    }
}

static int get_list(struct sensors_module_t *m, struct sensor_t const **l) {
    (void)m;
    *l = list;
    return nlist;
}

static void kick(void) {
    char c = 1;
    if (wake_pipe[1] >= 0 && write(wake_pipe[1], &c, 1) < 0) { /* pipe full is fine */ }
}

static int activate(struct sensors_poll_device_t *d, int h, int en) {
    (void)d;
    if (h < 1 || h > NSENS || !ch[h].present) return -EINVAL;
    pthread_mutex_lock(&lock);
    ch[h].enabled = en;
    if (!ch[h].period_ns) ch[h].period_ns = h == H_ACCEL ? 66000000LL : 200000000LL;
    ch[h].next_ns = now_ns();
    ch[h].light_reported = 0;
    pthread_mutex_unlock(&lock);
    kick();
    return 0;
}

static int batch(struct sensors_poll_device_1 *d, int h, int flags, int64_t period, int64_t lat) {
    (void)d; (void)flags; (void)lat;
    if (h < 1 || h > NSENS || !ch[h].present) return -EINVAL;
    int64_t min = h == H_ACCEL ? 20000000LL : 200000000LL;
    if (period < min) period = min;
    if (period > 1000000000LL) period = 1000000000LL;
    pthread_mutex_lock(&lock);
    ch[h].period_ns = period;
    pthread_mutex_unlock(&lock);
    kick();
    return 0;
}

static int set_delay(struct sensors_poll_device_t *d, int h, int64_t ns) {
    return batch((struct sensors_poll_device_1 *)d, h, 0, ns, 0);
}

static int flush(struct sensors_poll_device_1 *d, int h) {
    (void)d;
    if (h < 1 || h > NSENS || !ch[h].present) return -EINVAL;
    pthread_mutex_lock(&lock);
    flush_pending[h]++;
    pthread_mutex_unlock(&lock);
    kick();
    return 0;
}

static int read_accel(sensors_event_t *ev, int64_t ts) {
    struct chan *c = &ch[H_ACCEL];
    static const char *f[3] = { "in_accel_x_raw", "in_accel_y_raw", "in_accel_z_raw" };
    float raw[3];
    for (int i = 0; i < 3; i++)
        if (read_float(c->path, f[i], &raw[i])) return 0;
    memset(ev, 0, sizeof(*ev));
    ev->version = sizeof(*ev);
    ev->sensor = H_ACCEL;
    ev->type = SENSOR_TYPE_ACCELEROMETER;
    ev->timestamp = ts;
    for (int i = 0; i < 3; i++)
        ev->data[i] = (M[3 * i] * raw[0] + M[3 * i + 1] * raw[1] + M[3 * i + 2] * raw[2]) * c->scale;
    ev->acceleration.status = SENSOR_STATUS_ACCURACY_HIGH;
    return 1;
}

static int read_light(sensors_event_t *ev, int64_t ts) {
    struct chan *c = &ch[H_LIGHT];
    float lux;
    if (read_float(c->path, "in_illuminance0_input", &lux) &&
        read_float(c->path, "in_illuminance_input", &lux)) return 0;
    if (c->light_reported && (lux == c->last_lux)) return 0;
    c->last_lux = lux;
    c->light_reported = 1;
    memset(ev, 0, sizeof(*ev));
    ev->version = sizeof(*ev);
    ev->sensor = H_LIGHT;
    ev->type = SENSOR_TYPE_LIGHT;
    ev->timestamp = ts;
    ev->light = lux;
    return 1;
}

static int poll_events(struct sensors_poll_device_t *d, sensors_event_t *data, int count) {
    (void)d;
    for (;;) {
        int n = 0;
        int64_t t = now_ns(), wait = 1000000000LL;
        pthread_mutex_lock(&lock);
        for (int h = 1; h <= NSENS && n < count; h++) {
            while (flush_pending[h] > 0 && n < count) {
                sensors_event_t *ev = &data[n++];
                memset(ev, 0, sizeof(*ev));
                ev->version = META_DATA_VERSION;
                ev->type = SENSOR_TYPE_META_DATA;
                ev->meta_data.what = META_DATA_FLUSH_COMPLETE;
                ev->meta_data.sensor = h;
                flush_pending[h]--;
            }
        }
        for (int h = 1; h <= NSENS && n < count; h++) {
            struct chan *c = &ch[h];
            if (!c->present || !c->enabled) continue;
            if (t >= c->next_ns) {
                n += h == H_ACCEL ? read_accel(&data[n], t) : read_light(&data[n], t);
                c->next_ns = t + c->period_ns;
            }
            if (c->next_ns - t < wait) wait = c->next_ns - t;
        }
        pthread_mutex_unlock(&lock);
        if (n) return n;
        struct pollfd p = { .fd = wake_pipe[0], .events = POLLIN };
        int ms = (int)(wait / 1000000LL);
        if (ms < 1) ms = 1;
        if (poll(&p, 1, ms) > 0) {
            char buf[16];
            while (read(wake_pipe[0], buf, sizeof(buf)) > 0) {}
        }
    }
}

static int close_dev(struct hw_device_t *d) {
    free(d);
    return 0;
}

static int open_sensors(const struct hw_module_t *m, const char *id, struct hw_device_t **out) {
    if (strcmp(id, SENSORS_HARDWARE_POLL)) return -EINVAL;
    if (wake_pipe[0] < 0 && pipe2(wake_pipe, O_CLOEXEC | O_NONBLOCK)) return -errno;
    struct sensors_poll_device_1 *dev = calloc(1, sizeof(*dev));
    if (!dev) return -ENOMEM;
    dev->common.tag = HARDWARE_DEVICE_TAG;
    dev->common.version = SENSORS_DEVICE_API_VERSION_1_3;
    dev->common.module = (struct hw_module_t *)m;
    dev->common.close = close_dev;
    dev->activate = activate;
    dev->setDelay = set_delay;
    dev->poll = poll_events;
    dev->batch = batch;
    dev->flush = flush;
    *out = &dev->common;
    return 0;
}

static struct hw_module_methods_t methods = { .open = open_sensors };

static int module_init_done;
static int get_list_once(struct sensors_module_t *m, struct sensor_t const **l) {
    pthread_mutex_lock(&lock);
    if (!module_init_done) { probe(); module_init_done = 1; }
    pthread_mutex_unlock(&lock);
    return get_list(m, l);
}

struct sensors_module_t HAL_MODULE_INFO_SYM = {
    .common = {
        .tag = HARDWARE_MODULE_TAG,
        .module_api_version = SENSORS_MODULE_API_VERSION_0_1,
        .hal_api_version = HARDWARE_HAL_API_VERSION,
        .id = SENSORS_HARDWARE_MODULE_ID,
        .name = "Willow sensors",
        .author = "builder",
        .methods = &methods,
    },
    .get_sensors_list = get_list_once,
};
