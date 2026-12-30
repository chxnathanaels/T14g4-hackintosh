// SPDX-License-Identifier: BSD-2-Clause
// A backend without a GPU: memory is ordinary memory and every submit is written to
// $NX_NULL_DUMP instead of being executed.  It lets the whole Metal driver run on a
// build machine, and tests/xelp/nx_decode checks what would have reached the hardware.
#include "nx_backend.h"

#include <errno.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#include <map>
#include <mutex>
#include <set>

struct nx_bo { nx_device *dev; uint64_t va; size_t size; void *map; bool host; uint32_t id; };
struct nx_timeline { uint64_t value; };
struct nx_device {
    std::mutex mu;
    uint64_t next = 1ull << 32, next_low = 0x200000;
    std::map<uint32_t, nx_bo *> live;
    uint32_t ids = 0, submits = 0;
};

static uint32_t chipset()
{
    const char *v = getenv("NX_NULL_CHIPSET");
    return v ? (uint32_t)strtoul(v, NULL, 16) : 0xa7a1;
}

extern "C" nx_device *nx_device_open(const char *, char *, size_t) { return new nx_device; }
extern "C" void nx_device_close(nx_device *) {}
extern "C" uint32_t nx_device_chipset(const nx_device *) { return chipset(); }
/* What a Core i5-1345U reports: one slice, dual subslice 3 fused off, 16 EUs each. */
extern "C" int nx_device_topology(nx_device *, void *out, size_t size)
{
    if (chipset() != 0xa7a1)
        return -ENOENT;
    const uint16_t head[8] = { 0, 1, 6, 16, 1, 1, 2, 2 };
    const uint8_t masks[14] = { 1, 0x37, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0, 0, 0xff, 0xff, 0xff, 0xff };
    if (size < sizeof(head) + sizeof(masks))
        return -ENOSPC;
    memcpy(out, head, sizeof(head));
    memcpy((char *)out + sizeof(head), masks, sizeof(masks));
    return (int)(sizeof(head) + sizeof(masks));
}
extern "C" int nx_device_has_llc(const nx_device *) { return 1; }
extern "C" uint32_t nx_device_urb_size_kb(nx_device *) { return 0; }

static nx_bo *make(nx_device *d, size_t size, void *host, bool low)
{
    nx_bo *b = new nx_bo{};
    b->dev = d;
    b->size = (size + 4095) & ~(size_t)4095;
    b->host = host != NULL;
    b->map = host;
    if (!host && posix_memalign(&b->map, 4096, b->size) != 0)
        return NULL;
    if (!host)
        memset(b->map, 0, b->size);
    std::lock_guard<std::mutex> l(d->mu);
    uint64_t &n = low ? d->next_low : d->next;
    b->va = n;
    n += (b->size + 0xfffff) & ~0xfffffull;
    b->id = ++d->ids;
    d->live[b->id] = b;
    return b;
}
extern "C" nx_bo *nx_bo_alloc(nx_device *d, size_t s, char *, size_t) { return make(d, s, NULL, false); }
extern "C" nx_bo *nx_bo_alloc_low(nx_device *d, size_t s, char *, size_t) { return make(d, s, NULL, true); }
extern "C" nx_bo *nx_bo_import_host(nx_device *d, void *p, size_t s, char *, size_t) { return make(d, s, p, false); }
extern "C" int nx_bo_flink(nx_device *, nx_bo *, uint32_t *, char *, size_t) { return -ENOTSUP; }
extern "C" nx_bo *nx_bo_open_flink(nx_device *, uint32_t, size_t, char *, size_t) { return NULL; }
extern "C" void nx_bo_free(nx_device *d, nx_bo *b)
{
    if (!b)
        return;
    std::lock_guard<std::mutex> l(d->mu);
    d->live.erase(b->id);
    if (!b->host)
        free(b->map);
    delete b;
}
extern "C" void *nx_bo_map(nx_bo *b) { return b ? b->map : NULL; }
extern "C" void *nx_bo_map_wb(nx_bo *b) { return b ? b->map : NULL; }
extern "C" uint64_t nx_bo_gpu_addr(const nx_bo *b) { return b ? b->va : 0; }
extern "C" size_t nx_bo_size(const nx_bo *b) { return b ? b->size : 0; }
extern "C" bool nx_bo_recycled(const nx_bo *) { return false; }
extern "C" int nx_device_has_timeline(const nx_device *) { return getenv("NX_NULL_TIMELINE") ? 1 : 0; }
extern "C" nx_timeline *nx_timeline_create(nx_device *, uint64_t v, char *, size_t) { return new nx_timeline{v}; }
extern "C" void nx_timeline_destroy(nx_device *, nx_timeline *t) { delete t; }
extern "C" int nx_timeline_wait(nx_device *, nx_timeline *, uint64_t, uint64_t, uint64_t *us, char *, size_t)
{
    if (us) *us = 0;
    return 0;
}
extern "C" int nx_timeline_query(nx_device *, nx_timeline *t, uint64_t *v, char *, size_t) { *v = t->value; return 0; }

extern "C" int nx_submit_async(nx_device *d, const nx_submit *s, uint32_t *out, char *err, size_t errlen)
{
    std::lock_guard<std::mutex> l(d->mu);
    std::set<uint32_t> seen;
    for (size_t i = 0; i < s->n_bos; i++) {
        /* i915 rejects a list with an unknown or repeated object the same way. */
        const bool known = s->bos[i] && d->live.count(s->bos[i]->id);
        if (!known || !seen.insert(s->bos[i]->id).second) {
            snprintf(err, errlen, "bo %zu %s", i, known ? "listed twice" : "not live");
            fprintf(stderr, "NX_NULL: %s\n", err);
            return known ? -EINVAL : -ENOENT;
        }
    }
    if (s->bos[s->n_bos - 1]->size < s->cmd_dwords * 4)
        return -EINVAL;
    if (s->signal_timeline)
        s->signal_timeline->value = s->signal_value;
    if (s->exec_us) *s->exec_us = 0;
    *out = s->bos[s->n_bos - 1]->id;
    d->submits++;
    const char *path = getenv("NX_NULL_DUMP");
    FILE *f = path ? fopen(path, "a") : NULL;
    if (!f)
        return 0;
    fprintf(f, "== %s#%u ret=0 len=%zu\n", s->ring == NX_RING_COPY ? "blt" : "submit", d->submits, s->cmd_dwords);
    for (size_t i = 0; i < s->cmd_dwords; i++)
        fprintf(f, "%08x%c", s->cmd[i], i % 16 == 15 ? '\n' : ' ');
    fprintf(f, "\n");
    for (size_t i = 0; i < s->n_bos; i++) {
        const nx_bo *b = s->bos[i];
        fprintf(f, "#bo %llx %zx\n", (unsigned long long)b->va, b->size);
        /* Contents of everything small enough to hold state, tables or shaders. */
        const uint32_t *w = (const uint32_t *)b->map;
        const size_t n = b->size <= (4u << 20) ? b->size / 4 : 0;
        for (size_t k = 0; k < n; k += 8) {
            uint32_t any = 0;
            for (size_t q = 0; q < 8; q++) any |= w[k + q];
            if (!any) continue;
            fprintf(f, "@%zx", k * 4);
            for (size_t q = 0; q < 8; q++) fprintf(f, " %x", w[k + q]);
            fprintf(f, "\n");
        }
    }
    fclose(f);
    return 0;
}
extern "C" int nx_wait_handle(nx_device *, uint32_t, uint64_t *us, char *, size_t)
{
    if (us) *us = 0;
    return 0;
}
extern "C" int nx_submit_exec(nx_device *d, const nx_submit *s, char *err, size_t errlen)
{
    uint32_t h = 0;
    if (s->wait_us) *s->wait_us = 0;
    return nx_submit_async(d, s, &h, err, errlen);
}
extern "C" int nx_ws_surface_mark(uint32_t, int) { return -ENOTSUP; }
