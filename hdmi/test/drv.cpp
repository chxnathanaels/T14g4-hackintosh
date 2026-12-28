// the driver's side of a start: waits as xifbHdmiStart() does, on a file of variables. drv <file> <begin of this start, s since 1970>
#include "xifb_go.h"
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <ctime>
#include <string>
#include <fstream>
#include <unistd.h>
static std::string get(const char *f, const std::string &k) { std::ifstream i(f); std::string l, r; while (std::getline(i, l)) if (l.rfind(k + "=", 0) == 0) r = l.substr(k.size() + 1); return r; }
int main(int, char **a) {
    std::string v = get(a[1], XIFB_AUTO_VAR); if (!xifbAuto((const uint8_t *)v.data(), v.size())) { puts("off"); return 0; }
    XifbGo g; timespec t0, t1; clock_gettime(CLOCK_MONOTONIC, &t0);
    for (;;) { v = get(a[1], XIFB_GO_VAR); const uint64_t now = time(nullptr); g = xifbGo((const uint8_t *)v.data(), v.size(), now, now - strtoull(a[2], nullptr, 10));
        clock_gettime(CLOCK_MONOTONIC, &t1); const long ms = (t1.tv_sec - t0.tv_sec) * 1000 + (t1.tv_nsec - t0.tv_nsec) / 1000000;
        if (g != XIFB_GO_WAIT || ms >= XIFB_GO_WAIT_MS) break; usleep(20000); }
    puts(g == XIFB_GO_YES ? "yes" : g == XIFB_GO_NO ? "no" : "no answer"); }
