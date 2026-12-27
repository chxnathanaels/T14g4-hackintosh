// same <old.dylib> <new.dylib|-> <file.ll>...: every question the Metal plugin asks a translator about a shader, asked of both. Prints
// what differs and the time each took. With "-" only the first one runs (training a profile).
#include <dlfcn.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>
typedef struct { uint8_t *p; size_t n; int r; char e[4096]; } res;
typedef struct {
    int (*tr)(const char *, const char *, uint8_t **, size_t *, char *, size_t);
    int (*rf)(const char *, const char *, uint8_t **, size_t *, char *, size_t);
    int (*sp)(const char *, const char *, uint8_t **, size_t *, uint8_t **, size_t *, char *, size_t);
    int (*lo)(const uint8_t *, size_t, uint32_t, uint8_t **, size_t *, uint32_t *, char *, size_t);
    int (*vr)(const char *, uint8_t **, size_t *, char *, size_t);
    void (*fr)(uint8_t *, size_t); void (*caps)(uint32_t); double t;
} lib;
static lib load(const char *p) {
    lib l = {0}; void *h = dlopen(p, RTLD_NOW | RTLD_LOCAL); if (!h) { puts(dlerror()); exit(2); }
    l.tr = dlsym(h, "nvmtl_translate"); l.rf = dlsym(h, "nvmtl_reflect"); l.sp = dlsym(h, "nvmtl_translate_spec"); l.lo = dlsym(h, "nvmtl_lower_buffer_addresses_ex");
    l.vr = dlsym(h, "nvmtl_visible_refs"); l.fr = dlsym(h, "nvmtl_translate_free"); l.caps = dlsym(h, "nvmtl_translate_set_caps");
    if (!l.tr || !l.rf || !l.sp || !l.lo || !l.vr || !l.fr || !l.caps) { printf("%s: a function is missing\n", p); exit(2); }
    return l;
}
static double now(void) { struct timespec a; clock_gettime(CLOCK_MONOTONIC, &a); return a.tv_sec + a.tv_nsec / 1e9; }
enum { Q = 7 };
static void ask(lib *l, const char *ll, const char *st, res *o) {
    double t = now(); uint32_t info[4] = {0};
    l->caps(7); o[0].r = l->tr(ll, st, &o[0].p, &o[0].n, o[0].e, sizeof o[0].e);
    l->t += now() - t;
    l->caps(15); o[1].r = l->tr(ll, st, &o[1].p, &o[1].n, o[1].e, sizeof o[1].e); l->caps(7);
    o[2].r = l->rf(ll, st, &o[2].p, &o[2].n, o[2].e, sizeof o[2].e);
    o[3].r = l->sp(ll, st, &o[3].p, &o[3].n, &o[4].p, &o[4].n, o[3].e, sizeof o[3].e);
    if (!o[0].r) o[5].r = l->lo(o[0].p, o[0].n, 3, &o[5].p, &o[5].n, info, o[5].e, sizeof o[5].e);
    o[6].r = l->vr(ll, &o[6].p, &o[6].n, o[6].e, sizeof o[6].e);
}
int main(int n, char **v) {
    static const char *what[Q] = {"translate", "translate, typed dummies", "reflect", "translate_spec", "spec table", "lower", "visible refs"};
    lib a = load(v[1]), b = {0}; int two = strcmp(v[2], "-") != 0; if (two) b = load(v[2]);
    int files = 0, ok = 0, bad = 0, fixed = 0;
    for (int i = 3; i < n; i++) {
        FILE *f = fopen(v[i], "rb"); if (!f) continue;
        fseek(f, 0, SEEK_END); long z = ftell(f); rewind(f); char *s = calloc(1, z + 1); if (fread(s, 1, z, f) != (size_t)z) return 2; fclose(f);
        const char *st = strstr(s, "\n!air.vertex = ") ? "vertex" : strstr(s, "\n!air.fragment = ") ? "fragment" : strstr(s, "\n!air.kernel = ") ? "kernel" : NULL;
        if (!st) { free(s); continue; }
        res x[Q], y[Q]; memset(x, 0, sizeof x); memset(y, 0, sizeof y); files++;
        if (two && i % 2) { ask(&b, s, st, y); ask(&a, s, st, x); } else { ask(&a, s, st, x); if (two) ask(&b, s, st, y); }
        ok += !x[0].r;
        if (two) for (int q = 0; q < Q; q++)
            if (x[q].r != y[q].r || x[q].n != y[q].n || (x[q].n && memcmp(x[q].p, y[q].p, x[q].n)) || (x[q].r && strcmp(x[q].e, y[q].e))) {
                if (x[q].r && !y[q].r) { fixed++; printf("NOW WORKS %s %s: %.160s\n", what[q], strrchr(v[i], '/') + 1, x[q].e); }
                else { bad++; printf("DIFFERS %s %s: %d %zu / %d %zu %.200s | %.200s\n", what[q], strrchr(v[i], '/') + 1, x[q].r, x[q].n, y[q].r, y[q].n, x[q].e, y[q].e); }
            }
        for (int q = 0; q < Q; q++) { if (x[q].p) a.fr(x[q].p, x[q].n); if (y[q].p) b.fr(y[q].p, y[q].n); }
        free(s);
    }
    printf("RESULT files %d translated %d differs %d now-works %d old %.2f s new %.2f s\n", files, ok, bad, fixed, a.t, b.t);
    return bad != 0;
}
