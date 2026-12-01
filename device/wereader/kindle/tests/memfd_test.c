// Device smoke test for the libcutils ashmem API on a kernel without ashmem.
#include <cutils/ashmem.h>
#include <errno.h>
#include <fcntl.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/mman.h>
#include <sys/wait.h>
#include <unistd.h>

#ifndef F_GET_SEALS
#define F_GET_SEALS 1034
#endif
#ifndef F_SEAL_WRITE
#define F_SEAL_WRITE 0x0008
#endif
#ifndef F_SEAL_FUTURE_WRITE
#define F_SEAL_FUTURE_WRITE 0x0010
#endif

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
    int seals = fcntl(fd, F_GET_SEALS);
    check(seals >= 0, "query seals");
    if (seals & F_SEAL_FUTURE_WRITE) {
        check(ashmem_set_prot_region(fd, PROT_READ | PROT_WRITE) == -1,
              "write protection cannot be restored");
        void *blocked = mmap(NULL, size, PROT_READ | PROT_WRITE, MAP_SHARED, fd, 0);
        check(blocked == MAP_FAILED, "new writable mapping is denied");
    }
    *shared = 43;
    const int *readonly = mmap(NULL, size, PROT_READ, MAP_SHARED, fd, 0);
    check(readonly != MAP_FAILED && *readonly == 43,
          "existing writes and new read-only mappings still work");
    check(ashmem_get_size_region(-1) == -1, "invalid fd is rejected");
    munmap((void *) readonly, size);
    munmap(shared, size);
    close(fd);

    if (!(seals & F_SEAL_FUTURE_WRITE)) {
        // Pre-5.1 kernels fall back to F_SEAL_WRITE when no writable mapping is open.
        int unmapped = ashmem_create_region("kindle-memfd-unmapped-seal", size);
        check(unmapped >= 0, "create unmapped seal region");
        check(ashmem_set_prot_region(unmapped, PROT_READ) == 0, "seal unmapped region");
        int unmapped_seals = fcntl(unmapped, F_GET_SEALS);
        check(unmapped_seals >= 0 && (unmapped_seals & F_SEAL_WRITE), "F_SEAL_WRITE applied");
        check(ashmem_set_prot_region(unmapped, PROT_READ | PROT_WRITE) == -1,
              "write protection cannot be restored after F_SEAL_WRITE");
        void *blocked = mmap(NULL, size, PROT_READ | PROT_WRITE, MAP_SHARED, unmapped, 0);
        check(blocked == MAP_FAILED, "new writable mapping is denied after F_SEAL_WRITE");
        close(unmapped);
        puts("PASS: memfd sharing, size seals, pin/unpin, and F_SEAL_WRITE fallback");
        return 0;
    }
    puts("PASS: memfd sharing, size seals, pin/unpin, and future-write protection");
    return 0;
}
