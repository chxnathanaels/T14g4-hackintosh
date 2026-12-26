// check <libnvmtl_translate.dylib> <fragment shader .ll>...: loads the library and translates each shader. 0: all fine
#include <dlfcn.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
int main(int n, char **v) {
    void *h = n > 2 ? dlopen(v[1], RTLD_NOW | RTLD_LOCAL) : NULL;
    if (!h) { printf("not loaded: %s\n", n > 2 ? dlerror() : "usage"); return 1; }
    int (*tr)(const char *, const char *, uint8_t **, size_t *, char *, size_t) = dlsym(h, "nvmtl_translate");
    if (!tr) { puts("no nvmtl_translate"); return 1; }
    for (int i = 2; i < n; i++) {
        FILE *f = fopen(v[i], "rb"); if (!f) { printf("cannot read %s\n", v[i]); return 1; }
        fseek(f, 0, SEEK_END); long z = ftell(f); rewind(f); char *b = calloc(1, z + 1); fread(b, 1, z, f); fclose(f);
        uint8_t *o = NULL; size_t l = 0; char e[1024] = "";
        int r = tr(b, "fragment", &o, &l, e, sizeof e);
        printf("%s: %s (%zu bytes) %s\n", v[i], r ? "REFUSED" : "ok", l, e);
        if (r || l < 100) return 2;
        free(b);
    }
    return 0;
}
