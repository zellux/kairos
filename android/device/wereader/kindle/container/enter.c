// PID-namespace init bootstrap. Static so no host runtime is needed after pivot.
#include <errno.h>
#include <stdio.h>
#include <sys/mount.h>
#include <sys/stat.h>
#include <sys/syscall.h>
#include <unistd.h>
#include "fd_cleanup.h"

int main(int argc, char** argv) {
    if (getpid() != 1 || getuid() != 0 || argc != 2 || argv[1][0] != '/') {
        fputs("container-enter requires root namespace PID 1 and an absolute root\n", stderr);
        return 1;
    }
    if (container_close_extra_fds()) { perror("close inherited descriptors"); return 1; }
    if (chdir(argv[1]) || access(".android_container", F_OK)) { perror("container root"); return 1; }
    // Only an empty directory created by this bootstrap is accepted.
    if (mkdir(".old_root", 0700)) {
        if (errno != EEXIST || rmdir(".old_root") || mkdir(".old_root", 0700)) {
            perror("prepare old root"); return 1;
        }
    }
    if (syscall(SYS_pivot_root, ".", ".old_root")) {
        perror("pivot_root"); rmdir(".old_root"); return 1;
    }
    if (chdir("/") || umount2("/.old_root", MNT_DETACH) || rmdir("/.old_root")) {
        perror("detach host root"); return 1;
    }
    // A private peer group inside the detached container lets vold mounts
    // propagate into ART's slave mount namespaces, never back to the host.
    if (mount(NULL, "/", NULL, MS_SHARED | MS_REC, NULL)) {
        perror("share container mount tree"); return 1;
    }
    char* const init[] = {"/init", NULL};
    execv(init[0], init);
    perror("exec init");
    return 1;
}
