// tekan <lib> <minutes> <file.ll>...: translate on many threads for that long; any answer that differs, or a call that takes over 60 s, is reported
#include <dlfcn.h>
#include <pthread.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>
#include <unistd.h>
#define T 9
static int (*tr)(const char *, const char *, uint8_t **, size_t *, char *, size_t); static void (*fr)(uint8_t *, size_t);
static char *src[4096]; static const char *stg[4096], *nam[4096]; static uint64_t want[4096]; static int nsrc; static long done, wrong; static time_t end;
static struct { volatile time_t since; volatile int k; } at[T]; static struct { uint8_t *p; size_t n; uint64_t h; } held[T][64];
static uint64_t sum(const uint8_t *p, size_t n) { uint64_t h = 1469598103934665603ull; for (size_t i = 0; i < n; i++) h = (h ^ p[i]) * 1099511628211ull; return h; }
static void *work(void *a) {
    const int t = (int)(intptr_t)a; unsigned r = t * 7919 + 1; int slot = 0;
    while (time(0) < end) {
        r = r * 1103515245 + 12345; const int k = (r >> 8) % nsrc; uint8_t *o = 0; size_t l = 0; char e[512];
        at[t].k = k; at[t].since = time(0); const int bad = tr(src[k], stg[k], &o, &l, e, sizeof e); at[t].since = 0;
        if ((bad ? 1 : sum(o, l)) != want[k]) { __atomic_fetch_add(&wrong, 1, 5); printf("WRONG %s\n", nam[k]); }
        // results are kept for a while and given back by another thread, as the plugin does
        const int to = (r >> 4) % T; (void)to; if (held[t][slot].p) { if (sum(held[t][slot].p, held[t][slot].n) != held[t][slot].h) { __atomic_fetch_add(&wrong, 1, 5); puts("A KEPT RESULT CHANGED"); } fr(held[t][slot].p, held[t][slot].n); }
        held[t][slot].p = bad ? 0 : o; held[t][slot].n = l; held[t][slot].h = bad ? 0 : sum(o, l); slot = (slot + 1) & 63;
        __atomic_fetch_add(&done, 1, 5); if ((r & 1023) == 7) usleep(30000);
    }
    return 0;
}
int main(int n, char **v) {
    setbuf(stdout, 0); void *h = dlopen(v[1], RTLD_NOW); if (!h) { puts(dlerror()); return 2; } tr = dlsym(h, "nvmtl_translate"); fr = dlsym(h, "nvmtl_translate_free");
    for (int i = 3; i < n && nsrc < 4096; i++) { FILE *f = fopen(v[i], "rb"); if (!f) continue; fseek(f, 0, SEEK_END); long z = ftell(f); rewind(f); char *s = calloc(1, z + 1); fread(s, 1, z, f); fclose(f);
        nam[nsrc] = v[i]; stg[nsrc] = strstr(s, "\n!air.vertex = ") ? "vertex" : strstr(s, "\n!air.fragment = ") ? "fragment" : "kernel"; src[nsrc++] = s; }
    for (int k = 0; k < nsrc; k++) { uint8_t *o = 0; size_t l = 0; char e[512]; want[k] = tr(src[k], stg[k], &o, &l, e, sizeof e) ? 1 : sum(o, l); if (o) fr(o, l); }
    end = time(0) + atoi(v[2]) * 60; pthread_t t[T]; for (int i = 0; i < T; i++) pthread_create(&t[i], 0, work, (void *)(intptr_t)i);
    for (int m = 0; time(0) < end + 90; m++) { sleep(10); for (int i = 0; i < T; i++) { const time_t s = at[i].since; if (s && time(0) - s > 60) { printf("STUCK %lds in %s after %ld translations\n", (long)(time(0) - s), nam[at[i].k], done);
            for (int j = 0; j < T; j++) if (at[j].since) printf("  thread %d: %lds in %s\n", j, (long)(time(0) - at[j].since), nam[at[j].k]);
            char c[600]; snprintf(c, sizeof c, "top -l 2 -s 3 -pid %d -stats pid,cpu,mem,cmprs | tail -1; sample %d 3 1 -mayDie -file /tmp/s.txt >/dev/null 2>&1; sed -n '/Sort by top of stack/,/Binary Images/p' /tmp/s.txt | cut -c1-260 | head -14; grep -B14 -E 'reserve_rehash|mi_|madvise' /tmp/s.txt | cut -c1-240 | head -60", getpid(), getpid()); system(c);
            // still the same call after another two minutes of nobody else pressing on memory?
            system("pkill -f bytearray"); sleep(120); for (int j = 0; j < T; j++) if (at[j].since) printf("  two minutes without the pressure later, thread %d: %lds in %s\n", j, (long)(time(0) - at[j].since), nam[at[j].k]); _exit(3); } }
        if (m % 12 == 0) printf("%ld translations, %ld wrong\n", done, wrong); if (time(0) >= end) { int busy = 0; for (int i = 0; i < T; i++) busy |= at[i].since != 0; if (!busy) break; } }
    printf("END %ld translations, %ld wrong\n", done, wrong); return wrong != 0;
}
