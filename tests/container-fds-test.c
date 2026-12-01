// Linux, unprivileged: real inherited files, pipes, sockets and high FD numbers.
#include "../device/wereader/kindle/container/fd_cleanup.h"
#include <fcntl.h>
#include <stdio.h>
#include <string.h>
#include <sys/socket.h>
#include <sys/wait.h>

int main(void) {
    char name[] = "/tmp/reader-fd-test.XXXXXX";
    int file = mkstemp(name), pipefd[2], sockets[2];
    if (file < 0) return 1;
    unlink(name);
    int character = open("/dev/null", O_RDONLY), directory = open("/tmp", O_DIRECTORY | O_RDONLY);
    if (character < 0 || directory < 0) return 1;
    if (pipe(pipefd) || socketpair(AF_UNIX, SOCK_STREAM, 0, sockets)) return 1;
    int high = fcntl(file, F_DUPFD, 97);
    if (high < 97) return 1;
    pid_t child = fork();
    if (child < 0) return 1;
    if (!child) {
        if (dup2(pipefd[1], STDOUT_FILENO) < 0 || container_close_extra_fds()) _exit(1);
        const int inherited[] = {file, character, directory, pipefd[0], pipefd[1], sockets[0], sockets[1], high};
        for (unsigned i = 0; i < sizeof(inherited) / sizeof(inherited[0]); i++) {
            errno = 0;
            if (fcntl(inherited[i], F_GETFD) != -1 || errno != EBADF) _exit(2);
        }
        for (int fd = 0; fd <= STDERR_FILENO; fd++) if (fcntl(fd, F_GETFD) < 0) _exit(3);
        if (write(STDOUT_FILENO, "FD_CLEANUP_PASS\n", 16) != 16) _exit(4);
        _exit(0);
    }
    close(pipefd[1]);
    char output[32] = {0};
    ssize_t count = read(pipefd[0], output, sizeof(output));
    int status;
    if (waitpid(child, &status, 0) != child || !WIFEXITED(status) || WEXITSTATUS(status) ||
            count != 16 || memcmp(output, "FD_CLEANUP_PASS\n", 16)) return 1;
    close(file); close(character); close(directory); close(pipefd[0]); close(sockets[0]); close(sockets[1]); close(high);
    puts("PASS: inherited files, devices, directories, pipes, sockets and high descriptors close; stdio remains usable");
    return 0;
}
