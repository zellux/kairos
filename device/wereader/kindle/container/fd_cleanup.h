#ifndef KINDLE_CONTAINER_FD_CLEANUP_H
#define KINDLE_CONTAINER_FD_CLEANUP_H

#include <dirent.h>
#include <errno.h>
#include <limits.h>
#include <stdlib.h>
#include <unistd.h>

// Native launchers may pass log/device/socket handles without CLOEXEC. Keep
// only explicitly redirected stdio before Android init can inherit anything.
static int container_close_extra_fds(void) {
    DIR* directory = opendir("/proc/self/fd");
    if (!directory) return -1;
    const int own_fd = dirfd(directory);
    int error = 0;
    for (;;) {
        errno = 0;
        struct dirent* entry = readdir(directory);
        if (!entry) { error = errno; break; }
        char* end;
        long fd = strtol(entry->d_name, &end, 10);
        if (*end || fd <= STDERR_FILENO || fd > INT_MAX || fd == own_fd) continue;
        // Linux releases the descriptor even if close reports EINTR. Never
        // retry a potentially reused descriptor number.
        if (close((int)fd) && errno != EBADF && errno != EINTR) {
            error = errno;
            break;
        }
    }
    if (closedir(directory) && !error) error = errno;
    errno = error;
    return error ? -1 : 0;
}
#endif
