// ABI query is handled only after preload; a running init service is not enough.
#include <arpa/inet.h>
#include <errno.h>
#include <stdio.h>
#include <string.h>
#include <sys/socket.h>
#include <sys/un.h>
#include <sys/time.h>
#include <unistd.h>

static int read_all(int fd, void* data, size_t size) {
    char* out = data;
    while (size) {
        ssize_t n = read(fd, out, size);
        if (n < 0 && errno == EINTR) continue;
        if (n <= 0) return -1;
        out += n;
        size -= n;
    }
    return 0;
}
int main(void) {
    int fd = socket(AF_UNIX, SOCK_STREAM | SOCK_CLOEXEC, 0);
    if (fd < 0) return 1;
    struct timeval timeout = {2, 0};
    if (setsockopt(fd, SOL_SOCKET, SO_RCVTIMEO, &timeout, sizeof(timeout)) ||
        setsockopt(fd, SOL_SOCKET, SO_SNDTIMEO, &timeout, sizeof(timeout))) return 2;
    struct sockaddr_un address = {.sun_family = AF_UNIX};
    strcpy(address.sun_path, "/dev/socket/zygote");
    if (connect(fd, (struct sockaddr*)&address, sizeof(address))) return 3;
    const char request[] = "1\n--query-abi-list\n";
    if (send(fd, request, sizeof(request) - 1, MSG_NOSIGNAL) != sizeof(request) - 1) return 4;
    uint32_t length;
    if (read_all(fd, &length, sizeof(length))) return 5;
    length = ntohl(length);
    char abi[256];
    if (!length || length >= sizeof(abi) || read_all(fd, abi, length)) return 6;
    abi[length] = 0;
    close(fd);
    if (strcmp(abi, "armeabi-v7a,armeabi")) {
        fprintf(stderr, "unexpected zygote ABI list\n");
        return 7;
    }
    puts("ZYGOTE_PRELOAD_AND_ABI_QUERY_PASS");
    return 0;
}
