// SPDX-License-Identifier: BSD-2-Clause
// The three scenes of tests/xelp/ref (a dispatch, a triangle, a textured quad), compiled from
// suite.metallib and emitted by NativeXe, in the format nx_decode reads.
#include "nx_air.h"
#include "nx_cmd.h"
#include "nx_compile.h"
#include "nx_devinfo.h"
#include "air_to_nir/air_to_nir_cabi.h"

#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <vector>

static nx_air_module *g_m;
static nx_devinfo g_dev;

static nx_shader_bin compile(const char *name, uint32_t ls)
{
    char err[512] = {};
    for (size_t i = 0; i < nx_air_function_count(g_m); i++) {
        if (strcmp(nx_air_function_name(g_m, i), name))
            continue;
        const nx_air_stage st = nx_air_function_stage(g_m, i);
        nx_air_options o{};
        NmAirInlineSamplerInfo s[NX_AIR_MAX_INLINE_SAMPLERS] = {};
        o.inline_samplers = s;
        if (st == NX_AIR_STAGE_KERNEL) { o.local_size[0] = ls; o.local_size[1] = o.local_size[2] = 1; }
        nir_shader *nir = nx_air_to_nir_ex(g_m, i, nx_compile_nir_options(st), &o, err, sizeof(err));
        nx_shader_bin b{};
        if (!nir || nx_compile(st, &g_dev, nir, &b, err, sizeof(err))) {
            fprintf(stderr, "%s: %s\n", name, err);
            exit(1);
        }
        return b;
    }
    fprintf(stderr, "no %s\n", name);
    exit(1);
}

static void dump(const char *name, int ret, nx_cmd_buf *c, const uint8_t *s, size_t n)
{
    printf("== %s#1 ret=%d\n", name, ret);
    for (size_t i = 0; i < nx_cmd_len(c); i++) printf("%08x\n", nx_cmd_data(c)[i]);
    for (size_t i = 0; i + 4 <= n; i += 4)
        if (*(const uint32_t *)(s + i)) printf("@%zx=%08x\n", i, *(const uint32_t *)(s + i));
}

int main(int argc, char **argv)
{
    FILE *f = fopen(argv[1], "rb");
    std::vector<uint8_t> lib(1u << 22);
    lib.resize(fread(lib.data(), 1, lib.size(), f));
    fclose(f);
    char err[256] = {};
    if (nx_devinfo_init_from_pci(&g_dev, 0xa7a1) || !(g_m = nx_air_parse(lib.data(), lib.size(), err, sizeof(err)))) {
        fprintf(stderr, "%s\n", err);
        return 1;
    }
    nx_compile_set_target(&g_dev);
    nx_cmd_buf *c = nx_cmd_create(4096);
    std::vector<uint8_t> pool(2u << 20);
    const char *scene = argv[2];
    if (!strcmp(scene, "init")) {
        dump("init", nx_cmd_emit_context_init(c, 0xa7a1, 0x1000), c, nullptr, 0);
        return 0;
    }
    if (!strcmp(scene, "fill")) {
        nx_shader_bin b = compile("fill", 64);
        static nx_cmd_render_target t[NX_MAX_COMPUTE_TEXTURES];
        static uint8_t bti[NX_MAX_COMPUTE_TEXTURES];
        static nx_cmd_sampler smp[NX_MAX_RENDER_SAMPLERS];
        nx_cmd_compute s{};
        s.code_addr = 0x500000000ull; s.code_size = b.size; s.simd = b.simd; s.threads = b.threads;
        s.right_mask = b.right_mask; s.local_size[0] = 64; s.local_size[1] = s.local_size[2] = 1;
        s.num_groups[0] = 1024; s.num_groups[1] = s.num_groups[2] = 1; s.max_threads = b.max_threads;
        s.mocs = nx_mocs_default(&g_dev); s.slm_bytes = b.slm_size; s.uses_barrier = b.uses_barrier;
        s.push_cross_regs = b.cs_push_cross_regs; s.push_per_thread_regs = b.cs_push_per_thread_regs;
        s.inline_data[1] = 6; s.inline_data[3] = 7; s.inline_dwords = 4;
        s.state_map = pool.data(); s.state_addr = 0x600000000ull; s.pci_device = 0xa7a1;
        s.textures = t; s.texture_bti = bti; s.samplers = smp;
        dump("fill", nx_cmd_emit_compute(c, &s), c, pool.data(), NX_CMD_STATE_MEM_SIZE);
        return 0;
    }
    const bool quad = !strcmp(scene, "quad");
    nx_shader_bin v = compile(quad ? "quad_vs" : "tri_vs", 0), p = compile(quad ? "quad_fs" : "green_fs", 0);
    static nx_cmd_draw_3d d;
    nx_cmd_state_mem st{};
    const uint32_t off = nx_cmd_render_reserved_slices() * NX_CMD_RENDER_SLICE_STRIDE;
    st.map = pool.data() + off; st.gpu_addr = 0x600000000ull + off; st.pool_gpu_addr = 0x600000000ull;
    st.pool_size = 2u << 20; st.pool_offset = off; st.pci_device = 0xa7a1;
    st.urb_size_kb = nx_devinfo_default_urb_kb(&g_dev); st.instr_base = 0x500000000ull; st.instr_pages = 64;
    d.state = &st;
    size_t total; uint32_t pitch;
    nx_cmd_tile4_layout(0xa7a1, NX_CMD_RT_BGRA8, 256, 256, &total, &pitch);
    d.rt.addr = 0x700000000ull; d.rt.width = d.rt.height = 256; d.rt.pitch = pitch; d.rt.tiled = 1;
    d.rt.format = NX_CMD_RT_BGRA8; d.rt.levels = d.rt.array_len = 1;
    d.pipe.vs_addr = 0x500000000ull; d.pipe.vs_size = v.size; d.pipe.vs = v.vs;
    d.pipe.ps_addr = 0x500010000ull; d.pipe.ps_size = p.size; d.pipe.ps = p.ps;
    d.width = d.height = 256; d.vertex_count = quad ? 6 : 3; d.instance_count = quad ? 2 : 1;
    if (quad) {
        d.vertex_buffer_count = 1;
        d.vertex_buffers[0] = { 0x710000000ull, 4096, 32, 0 };
        const nx_cmd_vertex_attribute a[3] = { { 0, NX_VERTEX_FLOAT2, 0 }, { 8, NX_VERTEX_FLOAT2, 0 }, { 16, NX_VERTEX_FLOAT4, 0 } };
        for (unsigned i = 0; i < v.vs.input_count; i++) d.attributes[i] = a[v.vs.input_metal_index[i]];
        nx_cmd_tile4_layout(0xa7a1, NX_CMD_RT_RGBA8, 128, 64, &total, &pitch);
        d.sampled_textures[0] = d.rt; d.sampled_textures[0].addr = 0x720000000ull; d.sampled_textures[0].pitch = pitch;
        d.sampled_textures[0].width = 128; d.sampled_textures[0].height = 64; d.sampled_textures[0].format = NX_CMD_RT_RGBA8;
        d.texture_bti[0] = p.texture_bti[0];
        d.samplers[0] = { 1, 1, 1, 1, 1, 0, 0, 0, 0, 1, 0, 0, 0 };
        d.vs_constants[1] = { 0x730000000ull, 80, v.constant_bti[1] };
        d.ps_constants[0] = { 0x730000000ull, 80, p.constant_bti[0] };
        memcpy(d.vs_push, v.push, sizeof(d.vs_push));
        memcpy(d.ps_push, p.push, sizeof(d.ps_push));
        d.blend.enabled = 1; d.blend.src_rgb = NX_BLEND_SRC_ALPHA; d.blend.dst_rgb = NX_BLEND_INV_SRC_ALPHA;
        d.blend.src_alpha = NX_BLEND_ONE; d.blend.dst_alpha = NX_BLEND_INV_SRC_ALPHA;
        d.ds.format = NX_CMD_DS_DEPTH32_FLOAT; d.ds.has_depth = 1; d.ds.depth_addr = 0x740000000ull;
        d.ds.width = d.ds.height = 256; d.ds.depth_test = d.ds.depth_write = 1; d.ds.depth_compare = NX_CMP_LEQUAL;
        d.ds.front = d.ds.back = { NX_CMP_ALWAYS, 0, 0, 0, 0xff, 0xff };
    }
    const int r = nx_cmd_render_draw(c, &d);
    if (r) { nx_cmd_render_last_error(err, sizeof(err)); fprintf(stderr, "draw %d %s\n", r, err); }
    dump(scene, r, c, pool.data(), pool.size());
    return 0;
}
