// check <libnvmtl_translate.dylib> <fragment shader .ll>...: loads the library and translates each shader. 0: all fine
// check uuid <dylib>: its build number.  check same <a> <b>: 0 when both have the same code, whatever build number and signature
#include <dlfcn.h>
#include <mach-o/loader.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
static uint8_t *all(const char *p, size_t *n) {
    FILE *f = fopen(p, "rb"); if (!f) return NULL; fseek(f, 0, SEEK_END); long z = ftell(f); rewind(f);
    uint8_t *b = calloc(1, z + 1); if (fread(b, 1, z, f) != (size_t)z) { fclose(f); return NULL; } fclose(f); *n = z; return b;
}
static const struct load_command *cmd(const uint8_t *b, size_t n, uint32_t what, const char *seg) {
    const struct mach_header_64 *h = (const void *)b; if (n < sizeof *h || h->magic != MH_MAGIC_64) return NULL;
    size_t o = sizeof *h;
    for (uint32_t i = 0; i < h->ncmds && o + 8 <= n; i++) { const struct load_command *c = (const void *)(b + o); if (c->cmdsize < 8 || o + c->cmdsize > n) return NULL;
        if (c->cmd == what && (!seg || !strcmp(((const struct segment_command_64 *)c)->segname, seg))) return c; o += c->cmdsize; }
    return NULL;
}
static const struct section_64 *text(const uint8_t *b, size_t n) {
    const struct segment_command_64 *g = (const void *)cmd(b, n, LC_SEGMENT_64, "__TEXT"); if (!g) return NULL;
    const struct section_64 *s = (const void *)(g + 1);
    for (uint32_t i = 0; i < g->nsects; i++) if (!strcmp(s[i].sectname, "__text") && s[i].offset + s[i].size <= n) return s + i;
    return NULL;
}
int main(int n, char **v) {
    if (n == 3 && !strcmp(v[1], "uuid")) {
        size_t z; uint8_t *b = all(v[2], &z); const struct uuid_command *u = b ? (const void *)cmd(b, z, LC_UUID, NULL) : NULL; if (!u) return 1;
        for (int i = 0; i < 16; i++) printf("%02x", u->uuid[i]); puts(""); return 0;
    }
    if (n == 4 && !strcmp(v[1], "same")) {
        size_t za, zb; uint8_t *a = all(v[2], &za), *b = all(v[3], &zb); if (!a || !b) return 1;
        const struct section_64 *x = text(a, za), *y = text(b, zb);
        return !x || !y || x->size != y->size || memcmp(a + x->offset, b + y->offset, x->size) != 0;
    }
    if (n == 3 && !strcmp(v[1], "loads")) { void *b = dlopen(v[2], RTLD_NOW | RTLD_LOCAL); if (!b) puts(dlerror()); return b == NULL; }
    void *h = n > 2 ? dlopen(v[1], RTLD_NOW | RTLD_LOCAL) : NULL;
    if (!h) { printf("not loaded: %s\n", n > 2 ? dlerror() : "usage"); return 1; }
    int (*tr)(const char *, const char *, uint8_t **, size_t *, char *, size_t) = dlsym(h, "nvmtl_translate");
    if (!tr) { puts("no nvmtl_translate"); return 1; }
    for (int i = 2; i < n; i++) {
        size_t z; char *b = (char *)all(v[i], &z); if (!b) { printf("cannot read %s\n", v[i]); return 1; }
        uint8_t *o = NULL; size_t l = 0; char e[1024] = "";
        int r = tr(b, "fragment", &o, &l, e, sizeof e);
        printf("%s: %s (%zu bytes) %s\n", v[i], r ? "REFUSED" : "ok", l, e);
        if (r || l < 100) return 2;
        free(b);
    }
    return 0;
}
