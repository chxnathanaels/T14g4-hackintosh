// SPDX-License-Identifier: BSD-2-Clause
// Emits a few thousand pseudo-random draws, dispatches, copies and flushes and prints
// every command dword plus the state memory.  Two builds of the emitters can be
// compared byte for byte with it, and tests/xelp/check.py decodes the output.
#include "nx_cmd.h"

#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <vector>

static uint64_t g_seed = 88172645463325252ull;
static uint32_t rnd(uint32_t n)
{
    g_seed ^= g_seed << 13;
    g_seed ^= g_seed >> 7;
    g_seed ^= g_seed << 17;
    return (uint32_t)((g_seed >> 11) % n);
}
static bool chance(uint32_t pct) { return rnd(100) < pct; }

static void dump(const char *what, int ret, nx_cmd_buf *c, const uint8_t *state, size_t bytes)
{
    printf("== %s ret=%d len=%zu\n", what, ret, nx_cmd_len(c));
    const uint32_t *d = nx_cmd_data(c);
    for (size_t i = 0; i < nx_cmd_len(c); i++)
        printf("%08x%c", d[i], i % 16 == 15 ? '\n' : ' ');
    printf("\n");
    const uint32_t *s = (const uint32_t *)state;
    for (size_t i = 0; state && i < bytes / 4; i++)
        if (s[i])
            printf("@%zx=%08x\n", i * 4, s[i]);
}

static uint32_t bytes_per_pixel(uint32_t f)
{
    switch (f) {
    case NX_CMD_FMT_R8_UNORM: case NX_CMD_FMT_A8_UNORM: return 1;
    case NX_CMD_FMT_RG8_UNORM: case NX_CMD_FMT_R16_FLOAT: return 2;
    case NX_CMD_FMT_RGBA16_FLOAT: case NX_CMD_FMT_RG32_FLOAT: return 8;
    case NX_CMD_FMT_RGBA32_FLOAT: return 16;
    default: return 4;
    }
}
static const uint32_t kFormats[] = {
    NX_CMD_RT_RGBA8, NX_CMD_RT_BGRA8, NX_CMD_RT_BGR10A2, NX_CMD_FMT_BGRA8_SRGB, NX_CMD_FMT_R8_UNORM,
    NX_CMD_FMT_RG8_UNORM, NX_CMD_FMT_R16_FLOAT, NX_CMD_FMT_RGBA16_FLOAT, NX_CMD_FMT_RGBA32_FLOAT,
    NX_CMD_FMT_RGB10A2, NX_CMD_FMT_RG16_FLOAT,
};

static nx_cmd_render_target make_surface(uint32_t pci, uint64_t addr, uint32_t w, uint32_t h, bool allow_tiled)
{
    nx_cmd_render_target t{};
    t.addr = addr;
    t.width = w;
    t.height = h;
    t.format = kFormats[rnd(sizeof(kFormats) / sizeof(*kFormats))];
    t.levels = 1;
    t.array_len = 1;
    t.pitch = (w * bytes_per_pixel(t.format) + 63) & ~63u;
    if (allow_tiled && chance(50)) {
        size_t total = 0;
        uint32_t pitch = 0;
        if (nx_cmd_tile4_layout(pci, t.format, w, h, &total, &pitch) == 0) {
            t.tiled = 1;
            t.pitch = pitch;
        }
    }
    return t;
}

static nx_cmd_sampler make_sampler()
{
    nx_cmd_sampler s{};
    s.present = 1;
    s.normalized = !chance(10);
    s.min_linear = rnd(2);
    s.mag_linear = rnd(2);
    s.mip_filter = rnd(3);
    s.address_u = rnd(NX_ADDR_COUNT);
    s.address_v = rnd(NX_ADDR_COUNT);
    s.address_w = rnd(NX_ADDR_COUNT);
    s.border_color = rnd(3);
    s.max_anisotropy = chance(20) ? 1 + rnd(16) : 1;
    s.lod_max = (float)rnd(15);
    s.lod_bias = (float)rnd(64) / 16.0f - 2.0f;
    return s;
}

static nx_cmd_blend make_blend()
{
    nx_cmd_blend b{};
    b.enabled = rnd(2);
    b.disable_mask = chance(20) ? rnd(16) : 0;
    b.src_rgb = (nx_cmd_blend_factor)rnd(15);
    b.dst_rgb = (nx_cmd_blend_factor)rnd(15);
    b.src_alpha = (nx_cmd_blend_factor)rnd(15);
    b.dst_alpha = (nx_cmd_blend_factor)rnd(15);
    b.rgb_op = (nx_cmd_blend_op)rnd(NX_BLEND_OP_COUNT);
    b.alpha_op = (nx_cmd_blend_op)rnd(NX_BLEND_OP_COUNT);
    return b;
}

int main(int argc, char **argv)
{
    const uint32_t pci = argc > 1 ? (uint32_t)strtoul(argv[1], NULL, 16) : 0x7d51;
    const int n = argc > 2 ? atoi(argv[2]) : 2000;
    /* First slice a draw may use; the original interface has no such notion. */
    const uint32_t first_slice = argc > 3 ? (uint32_t)atoi(argv[3]) : 0;
    const uint32_t urb_kb = pci == 0x7d51 ? 480 : 512;
    std::vector<uint8_t> pool(2u << 20);
    std::vector<uint8_t> cstate(NX_CMD_STATE_MEM_SIZE);
    nx_cmd_buf *c = nx_cmd_create(1024);
    const uint64_t pool_va = 0x1000000ull;

    uint32_t slice = first_slice;
    bool in_batch = false;
    uint32_t last_urb = 0;
    for (int k = 0; k < n; k++) {
        const uint32_t kind = rnd(100);
        if (kind < 78) {
            static nx_cmd_draw_3d d;
            memset(&d, 0, sizeof(d));
            nx_cmd_state_mem st{};
            const bool use_pool = !chance(10);
            if (!use_pool)
                in_batch = false;
            if (in_batch && (slice + 1 >= 256 || chance(5)))
                in_batch = false;
            if (!in_batch) {
                nx_cmd_reset(c);
                slice = first_slice;
            }
            const uint32_t off = use_pool ? slice * NX_CMD_RENDER_SLICE_STRIDE : 0;
            slice++;
            st.map = pool.data() + off;
            st.gpu_addr = pool_va + off;
            if (use_pool) {
                st.pool_gpu_addr = pool_va;
                st.pool_size = 2u << 20;
                st.pool_offset = off;
            }
            st.pci_device = pci;
            st.urb_size_kb = urb_kb;
            st.instr_base = 0x5000000ull;
            st.instr_pages = 64;
            d.state = &st;
            const uint32_t w = 1 + rnd(2000), h = 1 + rnd(1300);
            d.rt = make_surface(pci, 0x10000000ull, w, h, true);
            d.pipe.vs_addr = 0x5000000ull + rnd(16) * 64;
            d.pipe.vs_size = 4096;
            d.pipe.vs.simd8_dispatch = 1;
            d.pipe.vs.max_threads_minus1 = 545;
            d.pipe.vs.urb_entry_size = in_batch && chance(80) ? last_urb : 1 + rnd(6);
            d.pipe.vs.urb_read_length = 1 + rnd(4);
            d.pipe.vs.dispatch_grf_start = 1 + rnd(4);
            d.pipe.vs.uses_vertexid = rnd(2);
            d.pipe.vs.uses_instanceid = rnd(2);
            d.pipe.vs.uses_firstvertex = rnd(2);
            d.pipe.vs.uses_baseinstance = rnd(2);
            for (unsigned i = 0; i < NX_MAX_USER_VARYINGS; i++)
                d.pipe.vs.varying_slots[i] = (uint8_t)(3 + i % 30);
            d.pipe.ps_addr = 0x5010000ull + rnd(16) * 64;
            d.pipe.ps_size = 4096;
            nx_ps_meta &ps = d.pipe.ps;
            const uint32_t widths = 1 + rnd(7);
            ps.dispatch_8 = widths & 1;
            ps.dispatch_16 = (widths >> 1) & 1;
            ps.dispatch_32 = (widths >> 2) & 1;
            ps.grf_start_8 = 2 + rnd(5);
            ps.grf_start_16 = 2 + rnd(5);
            ps.grf_start_32 = 2 + rnd(5);
            ps.prog_offset_16 = 64 * rnd(20);
            ps.prog_offset_32 = 64 * rnd(20);
            ps.max_threads_per_psd_minus1 = 63;
            ps.num_varying_inputs = rnd(9);
            ps.flat_inputs = rnd(256) & ((1u << ps.num_varying_inputs) - 1);
            for (unsigned i = 0; i < ps.num_varying_inputs; i++)
                ps.varying_locations[i] = (uint8_t)(1 + rnd(8));
            ps.barycentric_interp_modes = 1u << rnd(6);
            ps.uses_kill = rnd(2);
            ps.uses_src_depth = rnd(2);
            ps.uses_src_w = rnd(2);
            ps.uses_vmask = rnd(2);
            ps.computed_depth_mode = rnd(4);
            ps.uses_omask = chance(10);
            ps.color_target_count = 1;
            d.width = w;
            d.height = h;
            d.vertex_count = 3 + rnd(300);
            d.instance_count = 1 + rnd(4);
            d.first_vertex = rnd(10);
            d.topology = rnd(6);
            d.flip_y = rnd(2);
            if (chance(50)) {
                d.have_scissor = 1;
                d.scissor_x = rnd(w);
                d.scissor_y = rnd(h);
                d.scissor_width = 1 + rnd(w);
                d.scissor_height = 1 + rnd(h);
            }
            if (chance(60)) {
                const unsigned vb = 1 + rnd(4), ve = 1 + rnd(8);
                d.vertex_buffer_count = vb;
                for (unsigned i = 0; i < vb; i++)
                    d.vertex_buffers[i] = { 0x20000000ull + i * 0x100000ull, 1u << 20, 64, rnd(3) };
                d.pipe.vs.input_count = ve;
                for (unsigned i = 0; i < ve; i++)
                    d.attributes[i] = { 4 * rnd(12), (nx_cmd_vertex_format)(1 + rnd(6)), (uint8_t)rnd(vb) };
            }
            if (chance(40))
                d.indices = { 0x30000000ull, 1u << 16, chance(50) ? 2u : 4u, (int32_t)rnd(20) };
            uint8_t bti = 1;
            if (chance(25)) {
                d.has_rt1 = 1;
                ps.color_target_count = 2;
                bti = 2;
                if (chance(75))
                    d.rt1 = make_surface(pci, 0x18000000ull, w, h, true);
                d.blend1 = make_blend();
            }
            for (unsigned i = 0, m = rnd(6); i < m; i++) {
                const unsigned slot = rnd(200);
                if (d.sampled_textures[slot].addr)
                    continue;
                d.sampled_textures[slot] = make_surface(pci, 0x40000000ull + i * 0x4000000ull,
                                                        1 + rnd(1000), 1 + rnd(1000), true);
                if (chance(20)) {
                    nx_cmd_render_target &t = d.sampled_textures[slot];
                    t.has_swizzle = 1;
                    for (int q = 0; q < 4; q++)
                        t.swizzle[q] = rnd(6);
                }
                d.texture_bti[slot] = bti++;
            }
            for (unsigned i = 0, m = rnd(4); i < m; i++)
                d.ps_constants[rnd(NX_MAX_RENDER_BUFFERS)] = {};
            for (unsigned i = 0, m = rnd(4); i < m; i++)
                d.ps_constants[i * 3] = { 0x60000000ull + i * 0x10000, 16 * (1 + rnd(400)), bti++ };
            for (unsigned i = 0, m = rnd(4); i < m; i++)
                d.vs_constants[i * 2] = { 0x61000000ull + i * 0x10000, 16 * (1 + rnd(400)), (uint8_t)i };
            for (unsigned i = 0, m = rnd(4); i < m; i++)
                d.samplers[rnd(NX_MAX_RENDER_SAMPLERS)] = make_sampler();
            d.blend = make_blend();
            for (int q = 0; q < 4; q++)
                d.blend_color[q] = (float)rnd(256) / 255.0f;
            if (chance(35)) {
                nx_cmd_depth_stencil &z = d.ds;
                z.format = 1 + rnd(6);
                z.has_depth = z.format != NX_CMD_DS_STENCIL8;
                z.has_stencil = z.format >= NX_CMD_DS_STENCIL8;
                z.depth_addr = z.has_depth ? 0x70000000ull : 0;
                z.stencil_addr = z.has_stencil ? 0x78000000ull : 0;
                z.width = w;
                z.height = h;
                z.depth_test = rnd(2);
                z.depth_write = rnd(2);
                z.depth_compare = rnd(8);
                z.stencil_test = rnd(2);
                z.stencil_write = rnd(2);
                z.double_sided = rnd(2);
                z.ref_front = rnd(256);
                z.ref_back = rnd(256);
                for (nx_cmd_stencil_face *f : { &z.front, &z.back }) {
                    f->compare = rnd(8);
                    f->fail = rnd(8);
                    f->depth_fail = rnd(8);
                    f->pass = rnd(8);
                    f->read_mask = rnd(256);
                    f->write_mask = rnd(256);
                }
                if (z.has_depth && chance(20)) {
                    z.bounds_enable = 1;
                    z.bounds_max = 0.5f;
                }
            }
            d.batch_flags = NX_CMD_DRAW_NO_FABRIC_FLUSH;
            if (in_batch) {
                d.batch_flags |= NX_CMD_DRAW_NO_PIPELINE_SELECT;
                if (chance(90))
                    d.batch_flags |= NX_CMD_DRAW_SKIP_SBA_BTPA;
                if (d.pipe.vs.urb_entry_size == last_urb && chance(95))
                    d.batch_flags |= NX_CMD_DRAW_SKIP_URB_ALLOC;
            }
            if (chance(70))
                d.batch_flags |= NX_CMD_DRAW_NO_END_STALL;
            else if (chance(50))
                d.batch_flags |= NX_CMD_DRAW_COLOR_ONLY_FLUSH;
            if (chance(50))
                d.batch_flags |= NX_CMD_DRAW_SKIP_VF_STALL;
            if (!in_batch && chance(20))
                d.batch_flags = 0;
            const size_t before = nx_cmd_len(c);
            const int r = nx_cmd_render_draw(c, &d);
            char name[64];
            snprintf(name, sizeof(name), "draw#%d %s off=%x from=%zu", k, use_pool ? "pool" : "single", off, before);
            dump(name, r, c, pool.data() + off, NX_CMD_RENDER_SLICE_STRIDE);
            if (use_pool && first_slice)
                for (unsigned i = 0; i < 64; i++) {
                    const uint32_t v = ((const uint32_t *)(pool.data() + slice * 256 - 256))[i];
                    if (v)
                        printf("bt%u=%08x\n", i, v);
                }
            last_urb = d.pipe.vs.urb_entry_size;
            in_batch = use_pool && r == 0;
            if (r != 0)
                nx_cmd_reset(c);
        } else if (kind < 92) {
            nx_cmd_reset(c);
            in_batch = false;
            nx_cmd_compute s{};
            static nx_cmd_render_target tex[NX_MAX_COMPUTE_TEXTURES];
            static uint8_t bti[NX_MAX_COMPUTE_TEXTURES];
            static nx_cmd_sampler smp[NX_MAX_RENDER_SAMPLERS];
            memset(tex, 0, sizeof(tex));
            memset(bti, 0, sizeof(bti));
            memset(smp, 0, sizeof(smp));
            s.code_addr = 0x5000000ull;
            s.code_size = 4096 * (1 + rnd(4));
            s.simd = 8u << rnd(3);
            s.threads = 1 + rnd(56);
            s.right_mask = 0xffffffffu >> rnd(31);
            for (int q = 0; q < 3; q++) {
                s.local_size[q] = 1 + rnd(32);
                s.num_groups[q] = 1 + rnd(100);
            }
            s.max_threads = 560;
            s.generate_local_id = pci == 0x7d51 ? rnd(8) : 0;
            s.walk_order = pci == 0x7d51 ? rnd(6) : 0;
            s.mocs = 6;
            s.slm_bytes = chance(50) ? rnd(65536) : 0;
            s.uses_barrier = rnd(2);
            s.inline_dwords = 2 * rnd(5);
            for (uint32_t q = 0; q < s.inline_dwords; q++)
                s.inline_data[q] = rnd(0x7fffffff);
#ifdef NX_CMD_OFF_CURBE
            if (pci != 0x7d51) {
                s.push_cross_regs = s.inline_dwords ? 1 : rnd(2);
                s.push_per_thread_regs = rnd(2);
                if (chance(20)) {
                    s.scratch_bytes = 1024u << rnd(6);
                    s.scratch_addr = 0x2000000ull;
                }
            }
            const bool need_state = pci != 0x7d51 || chance(60);
#else
            const bool need_state = chance(60);
#endif
            if (need_state) {
                uint8_t next = 1;
                for (unsigned i = 0, m = rnd(6); i < m; i++) {
                    const unsigned slot = rnd(NX_MAX_COMPUTE_TEXTURES);
                    if (bti[slot])
                        continue;
                    tex[slot] = make_surface(pci, 0x40000000ull + i * 0x4000000ull, 1 + rnd(900), 1 + rnd(900), true);
                    bti[slot] = next++;
                }
                for (unsigned i = 0, m = rnd(4); i < m; i++)
                    smp[rnd(NX_MAX_RENDER_SAMPLERS)] = make_sampler();
                s.state_map = cstate.data();
                s.state_addr = 0x1800000ull;
                s.pci_device = pci;
                s.textures = tex;
                s.texture_bti = bti;
                s.samplers = smp;
            }
            const int r = nx_cmd_emit_compute(c, &s);
            char name[64];
            snprintf(name, sizeof(name), "compute#%d", k);
            dump(name, r, c, need_state ? cstate.data() : NULL, cstate.size());
        } else if (kind < 97) {
            nx_cmd_reset(c);
            in_batch = false;
            nx_cmd_blt_copy_params p{};
            const uint32_t w = 1 + rnd(1500), h = 1 + rnd(1500);
            p.bpp = 4;
            p.src = { 0x10000000ull, w, h, (w * 4 + 127) & ~127u, rnd(2) };
            p.dst = { 0x20000000ull, w, h, (w * 4 + 127) & ~127u, rnd(2) };
            p.src_x = rnd(w);
            p.src_y = rnd(h);
            p.width = 1 + rnd(w - p.src_x);
            p.height = 1 + rnd(h - p.src_y);
            p.dst_x = rnd(w - p.width + 1);
            p.dst_y = rnd(h - p.height + 1);
            int r = nx_cmd_blt_copy(c, &p);
            if (r == 0)
                r = nx_cmd_blt_end(c);
            char name[64];
            snprintf(name, sizeof(name), "blt#%d", k);
            dump(name, r, c, NULL, 0);
        } else {
            nx_cmd_reset(c);
            in_batch = false;
            const uint32_t which = rnd(3);
            const int r = which == 0 ? nx_cmd_render_barrier(c)
                        : which == 1 ? nx_cmd_render_color_flush(c) : nx_cmd_render_end(c);
            char name[64];
            snprintf(name, sizeof(name), "flush%u#%d", which, k);
            dump(name, r, c, NULL, 0);
        }
    }
    nx_cmd_destroy(c);
    return 0;
}
