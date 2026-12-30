#include "xg_readahead.h"
#include <stdio.h>
#include <assert.h>
#include <time.h>
#define W 37
#define H 211
#define BPP 4
static uint32_t img[2][H][W]; static _Atomic uint64_t epoch; static _Thread_local uint64_t mine; static pthread_mutex_t gpu = PTHREAD_MUTEX_INITIALIZER; static uint64_t ver[2];
static xg_ra ra = XG_RA_INIT; static _Atomic unsigned long subs, bad, fine, handed; static _Atomic int stop;
typedef struct { int which; uint32_t x, w; } ctx;
static uint64_t ep(void *c) { return atomic_load(&epoch); } static uint64_t own(void *c) { return mine; }
static int rd(void *c, void *dst, size_t rb, uint32_t y, uint32_t n) { ctx *k = c; pthread_mutex_lock(&gpu); atomic_fetch_add(&epoch, 1); mine++; atomic_fetch_add(&subs, 1);
  assert(y + n <= H); for (uint32_t i = 0; i < n; i++) memcpy((char *)dst + i * rb, &img[k->which][y + i][k->x], k->w * BPP); pthread_mutex_unlock(&gpu); return 0; }
static uint32_t rnd(unsigned *s) { return *s = *s * 1103515245u + 12345u, *s >> 8; }
static void change(unsigned *s) { int i = rnd(s) & 1; pthread_mutex_lock(&gpu); atomic_fetch_add(&epoch, 1); mine++; for (int k = 0; k < 40; k++) img[i][rnd(s) % H][rnd(s) % W] = rnd(s); ver[i]++; pthread_mutex_unlock(&gpu); }
static void get(int which, uint32_t x, uint32_t w, uint32_t y, uint32_t h, size_t pad) {
  uint8_t out[8 * (W * BPP + 16)]; memset(out, 0xee, sizeof out); size_t rb = w * BPP + pad; ctx c = { which, x, w }; xg_ra_key k = { img[which], 0, 0, x, w, h }; xg_ra_ops o = { &c, rd, ep, own };
  uint32_t was[8][W]; pthread_mutex_lock(&gpu); uint64_t v0 = ver[which]; for (uint32_t i = 0; i < h; i++) memcpy(was[i], &img[which][y + i][x], w * BPP); pthread_mutex_unlock(&gpu);
  if (xg_ra_rows(&ra, &k, y, H, BPP, out, rb, &o)) atomic_fetch_add(&handed, 1); else rd(&c, out, rb, y, h);
  pthread_mutex_lock(&gpu); int same = ver[which] == v0; pthread_mutex_unlock(&gpu);
  if (same) { int b = 0; for (uint32_t i = 0; i < h; i++) b |= memcmp(out + i * rb, was[i], w * BPP) != 0; if (b) atomic_fetch_add(&bad, 1); else atomic_fetch_add(&fine, 1);
    for (uint32_t i = 0; i + 1 < h; i++) for (size_t p = 0; p < pad; p++) if (out[i * rb + w * BPP + p] != 0xee) atomic_fetch_add(&bad, 1); }
}
static void *reader(void *a) { unsigned s = (unsigned)(uintptr_t)a * 7919 + 1; int changes = ((uintptr_t)a) & 8 ? 1 : 0;
  for (int n = 0; n < 6000; n++) { int wh = rnd(&s) & 1; uint32_t x = rnd(&s) % 9, w = 1 + rnd(&s) % (W - x), h = rnd(&s) % 4 ? 1 : 1 + rnd(&s) % 8, a0 = rnd(&s) % H, cnt = rnd(&s) % 3 ? H : rnd(&s) % 40; int up = rnd(&s) & 1;
    if (rnd(&s) % 3 == 0) a0 = up ? 0 : H - h;
    for (uint32_t i = 0; i < cnt; i++) { int64_t y = up ? (int64_t)a0 + i * h : (int64_t)a0 - i * h; if (y < 0 || y + h > H) break; if (rnd(&s) % 60 == 0) y = rnd(&s) % (H - h + 1); get(wh, x, w, (uint32_t)y, h, rnd(&s) % 3 * 4); if (changes && rnd(&s) % 12 == 0) change(&s); } } return NULL; }
static void *writer(void *a) { unsigned s = 99; while (!atomic_load(&stop)) { change(&s); struct timespec t = { 0, 20000 }; nanosleep(&t, NULL); } return NULL; }
int main(void) { unsigned s = 5; for (int i = 0; i < 100; i++) change(&s); pthread_t t[8];
  unsigned long s0 = subs; for (uint32_t y = 0; y < H; y++) get(0, 0, W, y, 1, 0); printf("forward: %lu submissions for %d rows\n", subs - s0, H); s0 = subs; for (int y = H - 1; y >= 0; y--) get(0, 0, W, y, 1, 0); printf("backward: %lu\n", subs - s0); assert(!ra.px);
  reader((void *)8); printf("one thread, own changes: bad %lu fine %lu handed %lu subs %lu\n", bad, fine, handed, subs);
  pthread_create(&t[7], 0, writer, 0); for (long i = 0; i < 6; i++) pthread_create(&t[i], 0, reader, (void *)(i + 5)); for (int i = 0; i < 6; i++) pthread_join(t[i], 0); atomic_store(&stop, 1); pthread_join(t[7], 0);
  printf("six threads and a writer: bad %lu fine %lu handed %lu subs %lu\n", bad, fine, handed, subs); return bad != 0; }
