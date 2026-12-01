// Bounded evdev ownership probe. Never reads or injects touch events.
#include <errno.h>
#include <fcntl.h>
#include <linux/input.h>
#include <poll.h>
#include <signal.h>
#include <stdio.h>
#include <string.h>
#include <sys/ioctl.h>
#include <sys/stat.h>
#include <sys/wait.h>
#include <unistd.h>

#define BITS_PER_LONG (sizeof(unsigned long) * 8)
#define NLONGS(max_bit) (((max_bit) / BITS_PER_LONG) + 1)

static int has_bit(const unsigned long *bits, size_t count, unsigned int bit) {
    size_t idx = bit / BITS_PER_LONG;
    return idx < count && (bits[idx] & (1UL << (bit % BITS_PER_LONG))) != 0;
}

static int open_touch(char *name_out, size_t name_len,
                      struct input_absinfo *x_out, struct input_absinfo *y_out) {
    int fd = open("/dev/input/event1", O_RDONLY | O_NONBLOCK | O_CLOEXEC);
    if (fd < 0) return -1;
    char name[128] = {0};
    unsigned long ev_bits[NLONGS(EV_MAX)] = {0};
    unsigned long abs_bits[NLONGS(ABS_MAX)] = {0};
    struct stat st;
    struct input_absinfo x, y;
    if (fstat(fd, &st) || !S_ISCHR(st.st_mode) ||
        ioctl(fd, EVIOCGNAME(sizeof(name) - 1), name) < 0 || !name[0] ||
        ioctl(fd, EVIOCGBIT(0, sizeof(ev_bits)), ev_bits) < 0 ||
        !has_bit(ev_bits, NLONGS(EV_MAX), EV_ABS) ||
        ioctl(fd, EVIOCGBIT(EV_ABS, sizeof(abs_bits)), abs_bits) < 0 ||
        !has_bit(abs_bits, NLONGS(ABS_MAX), ABS_MT_POSITION_X) ||
        !has_bit(abs_bits, NLONGS(ABS_MAX), ABS_MT_POSITION_Y) ||
        ioctl(fd, EVIOCGABS(ABS_MT_POSITION_X), &x) ||
        ioctl(fd, EVIOCGABS(ABS_MT_POSITION_Y), &y) ||
        x.maximum <= x.minimum || y.maximum <= y.minimum) {
        close(fd);
        errno = ENODEV;
        return -1;
    }
    if (name_out && name_len) snprintf(name_out, name_len, "%s", name);
    if (x_out) *x_out = x;
    if (y_out) *y_out = y;
    return fd;
}

static int receive(int fd, char expected) {
    struct pollfd p = {fd, POLLIN, 0};
    char value = 0;
    return poll(&p, 1, 2000) == 1 && read(fd, &value, 1) == 1 && value == expected ? 0 : -1;
}

static int child_probe(int inherited, int notify_fd, int release_fd) {
    close(inherited);
    int fd = open_touch(NULL, 0, NULL, NULL);
    if (fd < 0) return 10;
    errno = 0;
    if (ioctl(fd, EVIOCGRAB, 1) != -1 || errno != EBUSY) { close(fd); return 11; }
    if (write(notify_fd, "B", 1) != 1 || receive(release_fd, 'R')) { close(fd); return 12; }
    if (ioctl(fd, EVIOCGRAB, 1)) { close(fd); return 13; }
    // Closing this independent evdev client releases its new exclusive grab.
    close(fd);
    return 0;
}

static int exclusive_test(int fd) {
    int ready[2] = {-1, -1}, release[2] = {-1, -1};
    if (pipe(ready) || pipe(release)) { close(fd); return 1; }
    if (ioctl(fd, EVIOCGRAB, 1)) {
        perror("exclusive touch grab");
        close(fd);
        close(ready[0]); close(ready[1]); close(release[0]); close(release[1]);
        return 1;
    }
    pid_t child = fork();
    if (child < 0) {
        close(fd);
        close(ready[0]); close(ready[1]); close(release[0]); close(release[1]);
        return 1;
    }
    if (!child) {
        close(ready[0]); close(release[1]);
        int result = child_probe(fd, ready[1], release[0]);
        close(ready[1]); close(release[0]);
        _exit(result);
    }
    close(ready[1]); close(release[0]);
    int result = 1, status = 0;
    if (!receive(ready[0], 'B')) {
        puts("TOUCH_EXCLUSIVE_BUSY_PASS");
        fflush(stdout);
        usleep(1000000);
        close(fd);
        fd = -1;
        if (write(release[1], "R", 1) == 1) result = 0;
    }
    if (fd >= 0) close(fd);
    close(ready[0]); close(release[1]);
    if (result) kill(child, SIGTERM);
    if (waitpid(child, &status, 0) != child || !WIFEXITED(status) || WEXITSTATUS(status)) result = 1;
    if (!result) puts("TOUCH_CLOSE_AND_REACQUIRE_PASS");
    return result;
}

// Another client (Android's EventHub) must already hold the grab. If the grab
// unexpectedly succeeds, release it at once; this probe must never own touch.
static int expect_held(int fd) {
    errno = 0;
    if (ioctl(fd, EVIOCGRAB, 1) == 0) {
        ioctl(fd, EVIOCGRAB, 0);
        close(fd);
        fputs("touch is not exclusively held\n", stderr);
        return 1;
    }
    int busy = errno == EBUSY;
    close(fd);
    if (!busy) { perror("unexpected grab error"); return 1; }
    puts("TOUCH_HELD_BY_OTHER_CLIENT_PASS");
    return 0;
}

int main(int argc, char **argv) {
    if (argc != 2 || (strcmp(argv[1], "--inspect") && strcmp(argv[1], "--exclusive-test") &&
                      strcmp(argv[1], "--expect-held"))) {
        fputs("usage: kindle_input_test --inspect|--exclusive-test|--expect-held\n", stderr);
        return 1;
    }
    if (geteuid()) { fputs("run as root\n", stderr); return 1; }
    char name[128] = {0};
    struct input_absinfo x, y;
    int fd = open_touch(name, sizeof(name), &x, &y);
    if (fd < 0) { perror("expected multitouch device on /dev/input/event1"); return 1; }
    printf("TOUCH_DEVICE_PASS name=%s x=%d:%d y=%d:%d\n", name, x.minimum, x.maximum, y.minimum, y.maximum);
    if (!strcmp(argv[1], "--exclusive-test")) return exclusive_test(fd);
    if (!strcmp(argv[1], "--expect-held")) return expect_held(fd);
    close(fd);
    return 0;
}
