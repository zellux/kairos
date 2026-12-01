// Linux integration test for the optional ART VMA advice, without an Android boot.
#include <assert.h>
#include <fcntl.h>
#include <stdio.h>
#include <stdlib.h>
#include <sys/mman.h>
#include <unistd.h>

#include <fstream>
#include <sstream>
#include <string>

#include "kindle_oat_readahead.h"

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

int main() {
  const char* target = "/data/app/com.tencent.weread.eink-1/oat/arm/base.odex";
  assert(art::KindleWeReadOatPath(target));
  assert(art::KindleWeReadOatPath("/data/app/com.tencent.weread.eink-12/oat/arm/base.odex"));
  const char* const invalid_paths[] = {nullptr, "", "/system/framework/arm/boot.oat",
       "/data/app/com.tencent.weread.eink-/oat/arm/base.odex",
       "/data/app/com.tencent.weread.eink-1/../oat/arm/base.odex",
       "/data/app/com.tencent.weread.eink-1/oat/arm64/base.odex",
       "/data/app/com.tencent.weread.eink-1/oat/arm/base.odex.extra",
       "/data/app/com.tencent.weread-1/oat/arm/base.odex"};
  for (const char* path : invalid_paths) {
    assert(!art::KindleWeReadOatPath(path));
  }
  const size_t page = sysconf(_SC_PAGESIZE);
  char path[] = "/tmp/kindle-oat-advice.XXXXXX";
  const int fd = mkstemp(path);
  assert(fd >= 0);
  assert(unlink(path) == 0);
  assert(ftruncate(fd, page * 2) == 0);
  const char expected[] = "unchanged fixture";
  assert(pwrite(fd, expected, sizeof(expected), 0) == sizeof(expected));
  void* first = mmap(nullptr, page * 2, PROT_READ, MAP_PRIVATE, fd, 0);
  void* second = mmap(nullptr, page * 2, PROT_READ, MAP_PRIVATE, fd, 0);
  assert(first != MAP_FAILED && second != MAP_FAILED);
  assert(!random_advice(first) && !random_advice(second));
  const char* const disabled_values[] = {nullptr, "0", "true", "01", ""};
  for (const char* value : disabled_values) {
    assert(art::KindleAdviseOatRandomRead(target, value, first, page) == 0);
    assert(!random_advice(first));
  }
  assert(art::KindleAdviseOatRandomRead("/system/framework/arm/boot.oat", "1", first, page) == 0);
  assert(!random_advice(first));
  assert(art::KindleAdviseOatRandomRead(target, "1", nullptr, page) == -1);
  assert(art::KindleAdviseOatRandomRead(target, "1", first, SIZE_MAX) == -1);
  assert(art::KindleAdviseOatRandomRead(target, "1", first, 0) == 0);
  assert(art::KindleAdviseOatRandomRead(target, "1", static_cast<char*>(first) + 1, page - 2) == 1);
  assert(random_advice(first));
  assert(!random_advice(static_cast<char*>(first) + page));
  assert(!random_advice(second));
  assert(memcmp(first, expected, sizeof(expected)) == 0);
  char actual[sizeof(expected)];
  assert(pread(fd, actual, sizeof(actual), 0) == sizeof(actual));
  assert(memcmp(actual, expected, sizeof(actual)) == 0);
  assert(munmap(first, page * 2) == 0);
  assert(munmap(second, page * 2) == 0);
  assert(close(fd) == 0);
  puts("PASS: opt-in/package scope, VMA isolation, bounds, and unchanged contents");
}
