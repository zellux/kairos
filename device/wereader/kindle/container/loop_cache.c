// Owned Android image/APK cache operations, never host VM knobs.
#include <errno.h>
#include <fcntl.h>
#include <linux/loop.h>
#include <limits.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/ioctl.h>
#include <sys/mman.h>
#include <sys/stat.h>
#include <unistd.h>

#ifndef LOOP_SET_DIRECT_IO
#define LOOP_SET_DIRECT_IO 0x4C08
#endif
#define KINDLE_DIRECT_IO 16u

static long long cached_bytes(int fd, size_t size) {
    long page = sysconf(_SC_PAGESIZE);
    if (page <= 0) return -1;
    size_t count = (size + page - 1) / page;
    unsigned char *resident = calloc(count, 1);
    void *mapping = mmap(NULL, size, PROT_READ, MAP_SHARED, fd, 0);
    if (!resident || mapping == MAP_FAILED) {
        if (mapping != MAP_FAILED) munmap(mapping, size);
        free(resident);
        return -1;
    }
    long long total = 0;
    if (mincore(mapping, size, resident)) total = -1;
    else for (size_t i = 0; i < count; ++i) if (resident[i] & 1) total += page;
    munmap(mapping, size);
    free(resident);
    return total;
}

static int apk_path(const char *path) {
    const char *prefix = "/data/app/com.tencent.weread.eink-";
    if (!strcmp(path, "/data/local/tmp/package-under-test.apk")) return 1;
    if (strncmp(path, prefix, strlen(prefix))) return 0;
    const char *suffix = path + strlen(prefix);
    const char *start = suffix;
    while (*suffix >= '0' && *suffix <= '9') ++suffix;
    return suffix != start && !strcmp(suffix, "/base.apk");
}

static int apk_cache(const char *mode, const char *path) {
    char canonical[PATH_MAX];
    if (geteuid() || access("/.android_container", F_OK) || !apk_path(path) ||
        !realpath(path, canonical) || strcmp(path, canonical)) {
        fputs("APK cache operation requires an owned APK in the Android root namespace\n", stderr);
        return 1;
    }
    int fd = open(path, O_RDONLY | O_CLOEXEC | O_NOFOLLOW);
    struct stat st;
    unsigned char magic[4];
    if (fd < 0 || fstat(fd, &st) || !S_ISREG(st.st_mode) ||
        st.st_size < 4 || st.st_size > 268435456 ||
        pread(fd, magic, sizeof(magic), 0) != sizeof(magic) || memcmp(magic, "PK\003\004", 4)) {
        fputs("invalid APK cache input\n", stderr);
        if (fd >= 0) close(fd);
        return 1;
    }
    long long before = cached_bytes(fd, (size_t)st.st_size);
    int result = !strcmp(mode, "--apk-release") ? posix_fadvise(fd, 0, 0, POSIX_FADV_DONTNEED) : 0;
    long long after = cached_bytes(fd, (size_t)st.st_size);
    printf("APK_CACHE path=%s mode=%s bytes=%lld cached_before=%lld cached_after=%lld advisory_rc=%d\n",
           path, mode, (long long)st.st_size, before, after, result);
    close(fd);
    return before < 0 || after < 0 || result ? 1 : 0;
}

static int self_test(const char *directory) {
    if (!apk_path("/data/local/tmp/package-under-test.apk") ||
        !apk_path("/data/app/com.tencent.weread.eink-12/base.apk") ||
        apk_path("/etc/passwd") || apk_path("/data/app/com.tencent.weread.eink-/base.apk") ||
        apk_path("/data/app/com.tencent.weread.eink-1/../base.apk") ||
        apk_path("/data/app/com.tencent.weread.eink-1/base.apk.extra") ||
        apk_path("/data/app/other-1/base.apk")) return 1;
    char path[PATH_MAX];
    int count = snprintf(path, sizeof(path), "%s/kindle-cache-test.XXXXXX", directory);
    if (count < 0 || count >= (int)sizeof(path)) return 1;
    int fd = mkstemp(path);
    if (fd < 0) return 1;
    unlink(path); // Only our new fixture, never a caller's existing file.
    unsigned char block[4096];
    memset(block, 0xa5, sizeof(block));
    for (int i = 0; i < 2048; ++i) {
        if (write(fd, block, sizeof(block)) != sizeof(block)) { close(fd); return 1; }
    }
    if (fsync(fd)) { close(fd); return 1; }
    long long before = cached_bytes(fd, 8388608);
    int result = posix_fadvise(fd, 0, 0, POSIX_FADV_DONTNEED);
    long long after = cached_bytes(fd, 8388608);
    if (before < 0 || after < 0 || result || lseek(fd, 0, SEEK_SET) != 0) { close(fd); return 1; }
    for (int i = 0; i < 2048; ++i) {
        if (read(fd, block, sizeof(block)) != sizeof(block)) { close(fd); return 1; }
        for (size_t j = 0; j < sizeof(block); ++j) if (block[j] != 0xa5) { close(fd); return 1; }
    }
    close(fd);
    printf("APK_CACHE_SELF_TEST_PASS cached_before=%lld cached_after=%lld content_unchanged=true\n", before, after);
    return 0;
}

int main(int argc, char **argv) {
    if (argc == 3 && !strcmp(argv[1], "--self-test")) return self_test(argv[2]);
    if (argc == 3 && (!strcmp(argv[1], "--apk-inspect") || !strcmp(argv[1], "--apk-release")))
        return apk_cache(argv[1], argv[2]);
    if (argc != 4 || (strcmp(argv[1], "--inspect") && strcmp(argv[1], "--direct")) || geteuid()) {
        fputs("usage (root): kindle_loop_cache --inspect|--direct LOOP IMAGE\n", stderr);
        return 1;
    }
    int image = open(argv[3], O_RDONLY | O_CLOEXEC | O_NOFOLLOW);
    int loop = open(argv[2], O_RDONLY | O_CLOEXEC);
    struct stat file_stat, loop_stat;
    struct loop_info64 info;
    if (image < 0 || loop < 0 || fstat(image, &file_stat) || fstat(loop, &loop_stat) ||
        !S_ISREG(file_stat.st_mode) || !S_ISBLK(loop_stat.st_mode) ||
        file_stat.st_size <= 0 || file_stat.st_size > 2147483647LL ||
        ioctl(loop, LOOP_GET_STATUS64, &info) || info.lo_offset || info.lo_sizelimit ||
        info.lo_inode != (uint64_t)file_stat.st_ino || info.lo_device != (uint64_t)file_stat.st_dev) {
        fputs("loop/backing inode verification failed\n", stderr);
        if (image >= 0) close(image);
        if (loop >= 0) close(loop);
        return 1;
    }
    long long before = cached_bytes(image, (size_t)file_stat.st_size);
    printf("LOOP_CACHE matched=true direct=%u readonly=%u cached_bytes=%lld\n",
           !!(info.lo_flags & KINDLE_DIRECT_IO), !!(info.lo_flags & LO_FLAGS_READ_ONLY), before);
    if (!strcmp(argv[1], "--direct")) {
        if (ioctl(loop, LOOP_SET_DIRECT_IO, 1UL) || ioctl(loop, LOOP_GET_STATUS64, &info) ||
            !(info.lo_flags & KINDLE_DIRECT_IO)) {
            perror("loop direct I/O"); close(loop); close(image); return 1;
        }
        // Only the verified image's duplicate backing cache; not guest file pages.
        int result = posix_fadvise(image, 0, 0, POSIX_FADV_DONTNEED);
        printf("LOOP_DIRECT_PASS advisory_rc=%d cached_after=%lld\n", result,
               cached_bytes(image, (size_t)file_stat.st_size));
    }
    close(loop);
    close(image);
    return 0;
}
