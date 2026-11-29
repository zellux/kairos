// Device smoke test for the libcutils ashmem API on a kernel without ashmem.
#include <cutils/ashmem.h>
#include <errno.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/mman.h>
#include <sys/wait.h>
#include <unistd.h>

static void check(int ok, const char *what) {
    if (!ok) {
        fprintf(stderr, "FAIL: %s (errno=%d: %s)\n", what, errno, strerror(errno));
        exit(1);
    }
}

int main(void) {
    const size_t size = 4096;
    check(access("/dev/ashmem", F_OK) != 0, "test must exercise the memfd backend");
    int fd = ashmem_create_region("kindle-memfd-test", size);
    check(fd >= 0, "create region");
    check(ashmem_get_size_region(fd) == (int) size, "region size");
    check(ashmem_set_prot_region(fd, PROT_READ | PROT_WRITE) == 0, "initial protection");
    int *shared = mmap(NULL, size, PROT_READ | PROT_WRITE, MAP_SHARED, fd, 0);
    check(shared != MAP_FAILED, "writable shared mapping");
    *shared = 41;

    pid_t child = fork();
    check(child >= 0, "fork");
    if (child == 0) {
        int *view = mmap(NULL, size, PROT_READ | PROT_WRITE, MAP_SHARED, fd, 0);
        if (view == MAP_FAILED || *view != 41) _exit(1);
        *view = 42;
        munmap(view, size);
        _exit(0);
    }
    int status;
    check(waitpid(child, &status, 0) == child && WIFEXITED(status) && WEXITSTATUS(status) == 0,
          "child maps and writes shared memory");
    check(*shared == 42, "parent sees child's write");
    check(ashmem_unpin_region(fd, 0, size) == 0, "unpin");
    check(ashmem_pin_region(fd, 0, size) == ASHMEM_NOT_PURGED, "pin without purging");
    check(ftruncate(fd, size * 2) == -1, "size cannot grow");
    check(ftruncate(fd, 0) == -1, "size cannot shrink");

    check(ashmem_set_prot_region(fd, PROT_READ) == 0, "seal future writes");
    check(ashmem_set_prot_region(fd, PROT_READ) == 0, "repeat read-only protection");
    check(ashmem_set_prot_region(fd, PROT_READ | PROT_WRITE) == -1,
          "write protection cannot be restored");
    void *blocked = mmap(NULL, size, PROT_READ | PROT_WRITE, MAP_SHARED, fd, 0);
    check(blocked == MAP_FAILED, "new writable mapping is denied");
    *shared = 43;
    const int *readonly = mmap(NULL, size, PROT_READ, MAP_SHARED, fd, 0);
    check(readonly != MAP_FAILED && *readonly == 43,
          "existing writes and new read-only mappings still work");
    check(ashmem_get_size_region(-1) == -1, "invalid fd is rejected");
    munmap((void *) readonly, size);
    munmap(shared, size);
    close(fd);
    puts("PASS: memfd sharing, size seals, pin/unpin, and future-write protection");
    return 0;
}
