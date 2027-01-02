// the four functions against the system's own ones (macOS 14.4 and later), same questions, same answers
#include <dlfcn.h>
#include <errno.h>
#include <pthread.h>
#include <stdio.h>
#include <stdint.h>
#include <time.h>
#include <unistd.h>
typedef int (*W)(void *, uint64_t, size_t, uint32_t); typedef int (*T)(void *, uint64_t, size_t, uint32_t, uint32_t, uint64_t); typedef int (*K)(void *, size_t, uint32_t);
static W w; static T t; static K any, all; static _Atomic uint32_t v; static _Atomic int up;
static void *waiter(void *x) { while (v == 1) w((void *)&v, 1, 4, 0); up++; return x; }
static double now(void) { struct timespec a; clock_gettime(CLOCK_MONOTONIC, &a); return a.tv_sec + a.tv_nsec / 1e9; }
#define Q(c) do { if (!(c)) { printf("%s: line %d, errno %d\n", n, __LINE__, errno); return 1; } } while (0)
static int run(const char *n, void *h) {
    w = (W)dlsym(h, "os_sync_wait_on_address"); t = (T)dlsym(h, "os_sync_wait_on_address_with_timeout"); any = (K)dlsym(h, "os_sync_wake_by_address_any"); all = (K)dlsym(h, "os_sync_wake_by_address_all"); Q(w && t && any && all);
    v = 5; errno = 0; Q(any((void *)&v, 4, 0) < 0 && errno == ENOENT); errno = 0; Q(all((void *)&v, 4, 0) < 0 && errno == ENOENT);
    Q(w((void *)&v, 4, 4, 0) >= 0); Q(t((void *)&v, 4, 4, 0, 32, 1000000000) >= 0);                     // another value: back at once
    double a = now(); errno = 0; Q(t((void *)&v, 5, 4, 0, 32, 50000000) < 0 && errno == ETIMEDOUT); a = now() - a; Q(a > 0.045 && a < 0.5);
    for (int r = 0; r < 300; r++) { pthread_t p[6]; v = 1; up = 0; for (int i = 0; i < 6; i++) pthread_create(p + i, 0, waiter, 0); if (r % 3) usleep(200); v = 0;
        if (r & 1) all((void *)&v, 4, 0); else for (int i = 0; i < 6; i++) any((void *)&v, 4, 0);
        for (int i = 0; i < 6; i++) pthread_join(p[i], 0); Q(up == 6); }
    printf("%s: ok, timeout of 50 ms took %.1f ms\n", n, a * 1000); return 0;
}
int main(int c, char **a) { void *h = dlopen(a[1], RTLD_NOW); if (!h) { puts(dlerror()); return 2; } return run("system", dlopen("/usr/lib/libSystem.B.dylib", RTLD_NOW)) | run("ours", h); }
