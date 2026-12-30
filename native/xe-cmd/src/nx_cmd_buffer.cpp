// SPDX-License-Identifier: BSD-2-Clause
// NativeXe — 命令缓冲区基础实现（骨架里唯一“能跑”的部分）。
//
// 只做 dword 追加与两条 MI 命令；genxml 打包、地址回填、状态块都在 M0 里补。

#include <initializer_list>
#include "nx_cmd.h"

#include <errno.h>
#include <limits.h>
#include <stdlib.h>
#include <string.h>

#define NX_MI_NOOP              0x00000000u
#define NX_MI_BATCH_BUFFER_END  0x05000000u

struct nx_cmd_buf {
    uint32_t *data;
    size_t len;
    size_t cap;
    nx_cmd_track track; /* per-batch hardware state that later draws depend on */
};

extern "C" nx_cmd_buf *nx_cmd_create(size_t initial_dwords)
{
    if (initial_dwords < 16)
        initial_dwords = 16;
    if (initial_dwords > SIZE_MAX / sizeof(uint32_t))
        return NULL;
    nx_cmd_buf *c = (nx_cmd_buf *)calloc(1, sizeof(*c));
    if (!c)
        return NULL;
    c->data = (uint32_t *)malloc(initial_dwords * sizeof(uint32_t));
    if (!c->data) {
        free(c);
        return NULL;
    }
    c->len = 0;
    c->cap = initial_dwords;
    static const bool send_all = getenv("NX_SEND_ALL") != NULL;
    c->track.send_all = send_all;
    return c;
}

extern "C" void nx_cmd_destroy(nx_cmd_buf *c)
{
    if (!c)
        return;
    free(c->data);
    free(c);
}

extern "C" void nx_cmd_reset(nx_cmd_buf *c)
{
    if (c) {
        c->len = 0;
        c->track.post_sync_addr = 0;
        c->track.urb_valid = 0;
        c->track.rt_valid = 0;
        c->track.saved_packets = 0;
        nx_cmd_shadow_reset(c);
    }
}

extern "C" nx_cmd_track *nx_cmd_tracking(nx_cmd_buf *c)
{
    return c ? &c->track : NULL;
}

extern "C" void nx_cmd_shadow_reset(nx_cmd_buf *c)
{
    if (!c)
        return;
    memset(c->track.shadow_key, 0, sizeof(c->track.shadow_key));
    c->track.depth_block_len = 0;
    c->track.const_block_len = 0;
    c->track.dyn_valid = 0;
}

/* Send the next packet of this kind even when it did not change (h: opcode half of the header). */
static void nx_cmd_shadow_forget(nx_cmd_track &t, uint32_t h)
{
    for (uint32_t i = 0; i < NX_CMD_SHADOW_SLOTS; i++)
        if ((t.shadow_key[i] & 0x1ffffu) == (h | 0x10000u))
            t.shadow_len[i] = 0; /* the slot stays taken, so probing still finds the others */
}

extern "C" void nx_cmd_constants_changed(nx_cmd_buf *c)
{
    if (!c)
        return;
    for (uint32_t h = 0x7826u; h <= 0x782au; h++) /* 3DSTATE_BINDING_TABLE_POINTERS_VS..PS */
        nx_cmd_shadow_forget(c->track, h);
}

extern "C" int nx_cmd_emit_state(nx_cmd_buf *c, const uint32_t *dw, size_t n)
{
    /* GFXPIPE 3DSTATE_*: type 3, subtype 3, opcode 0 or 1. */
    const uint32_t h = n ? dw[0] : 0;
    const bool state = (h >> 27) == 0xfu && ((h >> 24) & 7u) <= 1u;
    if (!c || !state || n > NX_CMD_SHADOW_DWORDS || c->track.send_all)
        return nx_cmd_emit_array(c, dw, n);
    /* 3DSTATE_VF_INSTANCING programs one vertex element at a time. */
    uint32_t key = (h >> 16) | 0x10000u;
    if ((h >> 16) == 0x7849u)
        key |= ((dw[1] & 0x3fu) + 1u) << 20;
    uint32_t slot = (key * 2654435761u) >> 25;
    nx_cmd_track &t = c->track;
    for (uint32_t probe = 0; probe < NX_CMD_SHADOW_SLOTS; probe++) {
        if (!t.shadow_key[slot] || t.shadow_key[slot] == key)
            break;
        slot = (slot + 1) % NX_CMD_SHADOW_SLOTS;
    }
    if (t.shadow_key[slot] == key && t.shadow_len[slot] == n &&
        memcmp(t.shadow[slot], dw, n * 4) == 0) {
        t.saved_packets++;
        return 0;
    }
    /* Vertex elements, their instancing and the system generated values go out as one
     * group, as in ANV. */
    if ((h >> 16) == 0x7809u)
        for (uint32_t k : { 0x7849u, 0x784au, 0x7856u })
            nx_cmd_shadow_forget(t, k);
    if (!t.shadow_key[slot] || t.shadow_key[slot] == key) {
        t.shadow_key[slot] = key;
        t.shadow_len[slot] = (uint32_t)n;
        memcpy(t.shadow[slot], dw, n * 4);
    }
    return nx_cmd_emit_array(c, dw, n);
}

extern "C" size_t nx_cmd_len(const nx_cmd_buf *c)
{
    return c ? c->len : 0;
}

extern "C" const uint32_t *nx_cmd_data(const nx_cmd_buf *c)
{
    return c ? c->data : NULL;
}

static int nx_cmd_reserve(nx_cmd_buf *c, size_t extra)
{
    if (extra > SIZE_MAX - c->len)
        return -EOVERFLOW;
    size_t need = c->len + extra;
    if (need <= c->cap)
        return 0;
    size_t cap = c->cap;
    while (cap < need) {
        if (cap > SIZE_MAX / 2)
            return -ENOMEM;
        cap *= 2;
    }
    uint32_t *p = (uint32_t *)realloc(c->data, cap * sizeof(uint32_t));
    if (!p)
        return -ENOMEM;
    c->data = p;
    c->cap = cap;
    return 0;
}

extern "C" int nx_cmd_emit(nx_cmd_buf *c, uint32_t dword)
{
    if (!c)
        return -EINVAL;
    int ret = nx_cmd_reserve(c, 1);
    if (ret)
        return ret;
    c->data[c->len++] = dword;
    return 0;
}

extern "C" int nx_cmd_emit_array(nx_cmd_buf *c, const uint32_t *dw, size_t n)
{
    if (!c || (!dw && n))
        return -EINVAL;
    int ret = nx_cmd_reserve(c, n);
    if (ret)
        return ret;
    for (size_t i = 0; i < n; i++)
        c->data[c->len++] = dw[i];
    return 0;
}

extern "C" int nx_cmd_noop(nx_cmd_buf *c, unsigned count)
{
    if (!c)
        return -EINVAL;
    int ret = nx_cmd_reserve(c, count);
    if (ret)
        return ret;
    for (unsigned i = 0; i < count; i++)
        c->data[c->len++] = NX_MI_NOOP;
    return 0;
}

extern "C" int nx_cmd_batch_end(nx_cmd_buf *c)
{
    return nx_cmd_emit(c, NX_MI_BATCH_BUFFER_END);
}
