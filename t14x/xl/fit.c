#include "nvmtl_blit_fit.h"
#include <stdio.h>
#define T(o, s, e, l, want) do { uint64_t g = nvmtl_blit_fit(o, s, e, l); if (g != want) { printf("FAIL %d %d %d %d: %llu\n", (int)(o), (int)(s), (int)(e), (int)(l), (unsigned long long)g); bad = 1; } } while (0)
int main(void) { int bad = 0; T(0, 512, 308, 0, 308); T(0, 308, 308, 0, 308); T(0, 256, 308, 0, 256); T(300, 512, 308, 0, 8); T(308, 5, 308, 0, 5); T(400, 5, 308, 0, 5); T(0, 512, 1024, 1, 512); T(0, 512, 1024, 2, 256); T(0, 9, 8, 10, 1); T(0, 0, 8, 0, 0); T(1, 9, 1, 40, 9); T(0, ~0ull, 7, 0, 7); puts(bad ? "bad" : "fit ok"); return bad; }
