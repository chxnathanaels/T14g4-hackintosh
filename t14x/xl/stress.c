// stress <lib> <rounds> <file.ll>...: four threads, all files, many rounds; the process's memory after each quarter
#include <dlfcn.h>
#include <mach/mach.h>
#include <pthread.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
static int (*tr)(const char *, const char *, uint8_t **, size_t *, char *, size_t); static void (*fr)(uint8_t *, size_t);
static char *src[4096]; static const char *stg[4096]; static uint64_t want[4096]; static int nsrc, rounds; static int wrong;
static uint64_t sum(const uint8_t *p, size_t n) { uint64_t h = 1469598103934665603ull; for (size_t i = 0; i < n; i++) h = (h ^ p[i]) * 1099511628211ull; return h; }
static double mb(void) { task_vm_info_data_t i; mach_msg_type_number_t c = TASK_VM_INFO_COUNT; task_info(mach_task_self(), TASK_VM_INFO, (task_info_t)&i, &c); return i.phys_footprint / 1048576.0; }
static uint64_t one(int k) { uint8_t *o = 0; size_t l = 0; char e[512]; if (tr(src[k], stg[k], &o, &l, e, sizeof e)) return 1; uint64_t h = sum(o, l); fr(o, l); return h; }
static void *work(void *a) { int t = (int)(intptr_t)a; for (int r = 0; r < rounds; r++) for (int k = 0; k < nsrc; k++) { int j = (k * 7 + t * 13 + r) % nsrc; if (one(j) != want[j]) __atomic_fetch_add(&wrong, 1, __ATOMIC_RELAXED); } return 0; }
int main(int n, char **v) {
    void *h = dlopen(v[1], RTLD_NOW); if (!h) { puts(dlerror()); return 2; } tr = dlsym(h, "nvmtl_translate"); fr = dlsym(h, "nvmtl_translate_free"); rounds = atoi(v[2]);
    for (int i = 3; i < n && nsrc < 4096; i++) { FILE *f = fopen(v[i], "rb"); if (!f) continue; fseek(f, 0, SEEK_END); long z = ftell(f); rewind(f); char *s = calloc(1, z + 1); fread(s, 1, z, f); fclose(f);
        stg[nsrc] = strstr(s, "\n!air.vertex = ") ? "vertex" : strstr(s, "\n!air.fragment = ") ? "fragment" : "kernel"; src[nsrc++] = s; }
    for (int k = 0; k < nsrc; k++) want[k] = one(k);
    printf("start %.0f MB,", mb());
    for (int q = 0; q < 4; q++) { pthread_t t[4]; for (int i = 0; i < 4; i++) pthread_create(&t[i], 0, work, (void *)(intptr_t)(i + q * 5)); for (int i = 0; i < 4; i++) pthread_join(t[i], 0); printf(" %.0f", mb()); }
    printf(" MB after %d translations, wrong %d\n", nsrc * rounds * 16, wrong); return wrong != 0;
}
