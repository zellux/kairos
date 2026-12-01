// Linux VMA tests for the default-off WeRead boot/font advice experiment.
#include <assert.h>
#include <fcntl.h>
#include <stdio.h>
#include <stdlib.h>
#include <sys/mman.h>
#include <sys/wait.h>
#include <unistd.h>
#include <fstream>
#include <sstream>
#include <string>
#include "kindle_reading_readahead.h"

static bool random_advice(void* address) {
  std::ifstream maps("/proc/self/smaps");
  assert(maps.good());
  std::string line;
  bool selected = false;
  while (std::getline(maps, line)) {
    unsigned long first, last;
    if (sscanf(line.c_str(), "%lx-%lx", &first, &last) == 2) {
      const uintptr_t value = reinterpret_cast<uintptr_t>(address);
      selected = first <= value && value < last;
    } else if (selected && line.compare(0, 8, "VmFlags:") == 0) {
      std::istringstream flags(line.substr(8));
      std::string flag;
      while (flags >> flag) {
        if (flag == "rr") return true;
      }
      return false;
    }
  }
  assert(false && "mapping missing from smaps");
  return false;
}

static void map_line(FILE* stream, void* address, size_t bytes, const char* path,
                     const char* permissions = "r--p", unsigned inode = 1) {
  const unsigned long long start = reinterpret_cast<uintptr_t>(address);
  fprintf(stream, "%llx-%llx %s 00000000 08:01 %u %s\n",
          start, start + bytes, permissions, inode, path);
}

int main() {
  const char target[] = "/data/app/com.tencent.weread.eink-1/oat/arm/base.odex";
  const char name[] = "com.tencent.weread.eink";
  assert(art::KindleWeReadCommandLine(name, sizeof(name)));
  assert(!art::KindleWeReadCommandLine(name, sizeof(name) - 1));
  assert(!art::KindleWeReadCommandLine("com.tencent.weread.eink:tools", 29));
  assert(!art::KindleWeReadCommandLine("zygote", 7));
  assert(!art::KindleWeReadCommandLine(nullptr, 50));
  const char boot[] = "/system/framework/arm/boot.oat";
  const char font[] = "/system/fonts/NotoSansCJK-Regular.ttc";
  assert(art::KindleReadingFileKind(boot) == 1);
  assert(art::KindleReadingFileKind("/system/framework/arm/boot-framework.oat") == 1);
  assert(art::KindleReadingFileKind("/system/framework/arm/boot-org.apache.http.legacy.boot.oat") == 1);
  assert(art::KindleReadingFileKind(font) == 2);
  assert(art::KindleReadingFileKind("/system/fonts/Roboto-Regular.ttf") == 2);
  assert(art::KindleReadingFileKind("/system/fonts/Font.otf") == 2);
  for (const char* bad : {"/system/framework/arm64/boot.oat", "/system/framework/arm/boot.oat.extra",
       "/system/fonts/../Font.ttf", "/system/fonts/.Font.ttf", "/system/fonts/dir/Font.ttf",
       "/system/fonts/Font.ttf (deleted)", "/data/fonts/Font.ttf", "/system/fonts/Font.ttf.extra",
       "/system/framework/arm/boot-/../boot-framework.oat",
       "/system/framework/arm/boot-.oat", "/system/framework/arm/boot-framework.art",
       "/system/framework/arm/boot-framework.oat (deleted)", "/system/fonts/Font.so", "/system/fonts/.ttf", "", "[anon:font]"}) {
    assert(art::KindleReadingFileKind(bad) == 0);
  }
  assert(!art::KindleAdviseReadingProcess(target, "0", "0").scoped_process);
  assert(!art::KindleAdviseReadingProcess(target, "1", "1").scoped_process);
  assert(!art::KindleAdviseReadingProcess(boot, "1", "1").scoped_process);
  const size_t page = sysconf(_SC_PAGESIZE);
  char path[] = "/tmp/kindle-reading-advice.XXXXXX";
  const int fd = mkstemp(path);
  assert(fd >= 0 && unlink(path) == 0 && ftruncate(fd, page) == 0);
  const char expected[] = "preserved backing file";
  assert(pwrite(fd, expected, sizeof(expected), 0) == sizeof(expected));
  void* first = mmap(nullptr, page, PROT_READ, MAP_PRIVATE, fd, 0);
  void* second = mmap(nullptr, page, PROT_READ, MAP_SHARED, fd, 0);
  void* other = mmap(nullptr, page, PROT_READ, MAP_PRIVATE, fd, 0);
  assert(first != MAP_FAILED && second != MAP_FAILED && other != MAP_FAILED);
  FILE* maps = tmpfile();
  assert(maps != nullptr);
  map_line(maps, first, page, "/system/framework/arm/boot-framework.oat");
  map_line(maps, second, page, font, "r--s");
  // Every malformed or out-of-scope record addresses a still-normal VMA.
  map_line(maps, other, page, "/system/fonts/../Roboto.ttf");
  map_line(maps, other, page, font, "rw-s");
  map_line(maps, other, page, font, "r-xs");
  map_line(maps, other, page, font, "---p");
  map_line(maps, other, page, font, "r--p", 0);
  map_line(maps, static_cast<char*>(other) + 1, page, boot);
  fputs("malformed maps record\n", maps);
  for (int i = 0; i < 1500; ++i) fputc('x', maps);
  fputc('\n', maps);
  rewind(maps);
  art::KindleReadingAdvice result;
  art::KindleAdviseReadingMaps(maps, false, false, &result);
  assert(result.boot_segments == 0 && result.font_segments == 0);
  assert(!random_advice(first) && !random_advice(second));
  art::KindleAdviseReadingMaps(maps, true, false, &result);
  assert(result.boot_segments == 1 && result.boot_bytes == page && result.failures == 0);
  assert(result.font_segments == 0 && random_advice(first) && !random_advice(second));
  assert(madvise(first, page, MADV_NORMAL) == 0);
  rewind(maps);
  result = art::KindleReadingAdvice();
  art::KindleAdviseReadingMaps(maps, false, true, &result);
  assert(result.font_segments == 1 && result.font_bytes == page && result.failures == 0);
  assert(!random_advice(first) && random_advice(second) && !random_advice(other));
  assert(madvise(second, page, MADV_NORMAL) == 0);
  const pid_t child = fork();
  assert(child >= 0);
  if (child == 0) {
    rewind(maps);
    art::KindleReadingAdvice child_result;
    art::KindleAdviseReadingMaps(maps, true, true, &child_result);
    assert(child_result.boot_segments == 1 && child_result.font_segments == 1);
    assert(random_advice(first) && random_advice(second) && !random_advice(other));
    assert(memcmp(first, expected, sizeof(expected)) == 0);
    _exit(0);
  }
  int status;
  assert(waitpid(child, &status, 0) == child && WIFEXITED(status) && WEXITSTATUS(status) == 0);
  assert(!random_advice(first) && !random_advice(second) && !random_advice(other));
  assert(memcmp(first, expected, sizeof(expected)) == 0);
  char actual[sizeof(expected)];
  assert(pread(fd, actual, sizeof(actual), 0) == sizeof(actual));
  assert(memcmp(actual, expected, sizeof(expected)) == 0);
  fclose(maps);
  assert(munmap(first, page) == 0 && munmap(second, page) == 0 && munmap(other, page) == 0);
  close(fd);
  puts("PASS: exact process/file scope, independent flags, maps validation, child-only VMA advice and unchanged bytes");
}
