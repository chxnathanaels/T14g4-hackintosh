// SPDX-License-Identifier: BSD-2-Clause
// Shaders used to compare NativeXe's Xe-LP output with Mesa's own Vulkan driver, and to
// time both drivers.  suite.comp/.vert/.frag hold the GLSL twins of the first few.
#include <metal_stdlib>
using namespace metal;

// ---- compute ----
kernel void fill(device const uint *src [[buffer(0)]], device uint *dst [[buffer(1)]],
                 uint i [[thread_position_in_grid]])
{ dst[i] = src[i] * 3u + i; }

kernel void groups(device uint *dst [[buffer(0)]], uint3 g [[thread_position_in_grid]],
                   uint3 n [[threadgroups_per_grid]], uint3 tg [[threadgroup_position_in_grid]],
                   uint li [[thread_index_in_threadgroup]], uint sg [[simdgroup_index_in_threadgroup]],
                   uint lane [[thread_index_in_simdgroup]])
{ dst[g.x + g.y * 256u] = tg.x + tg.y * 100u + n.x * 10000u + li * 7u + sg * 13u + lane; }

kernel void reduce_local(device const float *src [[buffer(0)]], device float *dst [[buffer(1)]],
                         threadgroup float *t [[threadgroup(0)]], uint g [[threadgroup_position_in_grid]],
                         uint i [[thread_index_in_threadgroup]])
{
    t[i] = src[g * 64 + i];
    threadgroup_barrier(mem_flags::mem_threadgroup);
    for (uint s = 32; s > 0; s >>= 1) {
        if (i < s) t[i] += t[i + s];
        threadgroup_barrier(mem_flags::mem_threadgroup);
    }
    if (i == 0) dst[g] = t[0];
}

kernel void atomics(device atomic_uint *a [[buffer(0)]], device const uint *v [[buffer(1)]],
                    uint i [[thread_position_in_grid]])
{ atomic_fetch_add_explicit(&a[v[i] & 15u], 1u, memory_order_relaxed);
  atomic_fetch_max_explicit(&a[16], v[i], memory_order_relaxed); }

// Every other kind of atomic, with and without its result.
kernel void atomics_more(device atomic_uint *a [[buffer(0)]], device atomic_int *s [[buffer(1)]],
                         device uint *seen [[buffer(2)]], uint i [[thread_position_in_grid]])
{
    seen[atomic_fetch_add_explicit(&a[0], 1u, memory_order_relaxed) & 65535u] = 1u;  // each number once
    atomic_fetch_or_explicit(&a[1], 1u << (i & 31u), memory_order_relaxed);
    atomic_fetch_and_explicit(&a[2], ~(1u << (i & 15u)), memory_order_relaxed);
    atomic_fetch_xor_explicit(&a[3], i, memory_order_relaxed);
    atomic_fetch_min_explicit(&s[0], int(i) - 40000, memory_order_relaxed);
    atomic_fetch_max_explicit(&s[1], int(i) - 40000, memory_order_relaxed);
    atomic_fetch_sub_explicit(&s[2], 3, memory_order_relaxed);
    uint old = atomic_load_explicit(&a[4], memory_order_relaxed);
    if (i < 256u)
        while (!atomic_compare_exchange_weak_explicit(&a[4], &old, old + i, memory_order_relaxed, memory_order_relaxed)) {}
    if (i == 77u) atomic_store_explicit(&a[5], 1234u, memory_order_relaxed);
}

// Elements smaller than a register: every byte and half word must land in its own place.
kernel void small_types(device const uchar *b [[buffer(0)]], device const ushort *h [[buffer(1)]],
                        device uchar *ob [[buffer(2)]], device ushort *oh [[buffer(3)]],
                        device packed_uchar3 *o3 [[buffer(4)]], uint i [[thread_position_in_grid]])
{
    ob[i] = uchar(b[i] * 3 + 1);
    oh[i] = ushort(h[i] ^ ushort(b[i]));
    o3[i] = packed_uchar3(b[i], uchar(h[i]), uchar(h[i] >> 8));
}

struct Params { uint width, steps; float a, b; };
kernel void mandel(device uint *dst [[buffer(0)]], constant Params &p [[buffer(1)]],
                   uint2 g [[thread_position_in_grid]])
{
    float2 c = float2(g) / float(p.width) * p.a - p.b, z = c;
    uint n = 0;
    for (; n < p.steps && dot(z, z) < 4.0f; n++) z = float2(z.x * z.x - z.y * z.y, 2 * z.x * z.y) + c;
    dst[g.y * p.width + g.x] = n;
}

kernel void many_buffers(device const float *a [[buffer(0)]], device const float *b [[buffer(1)]],
                         device const float *c [[buffer(2)]], device const float *d [[buffer(5)]],
                         device float *o [[buffer(9)]], uint i [[thread_position_in_grid]])
{ o[i] = a[i] * b[i] + c[i] * d[i]; }

kernel void tex_blur(texture2d<float, access::sample> src [[texture(0)]],
                     texture2d<float, access::write> dst [[texture(1)]],
                     sampler s [[sampler(0)]], uint2 g [[thread_position_in_grid]])
{
    float2 sz = float2(dst.get_width(), dst.get_height());
    float2 uv = (float2(g) + 0.5f) / sz;
    float4 c = 0;
    for (int y = -2; y <= 2; y++) for (int x = -2; x <= 2; x++) c += src.sample(s, uv + float2(x, y) / sz, level(0));
    dst.write(c / 25.0f, g);
}

kernel void matmul(device const float *a [[buffer(0)]], device const float *b [[buffer(1)]],
                   device float *c [[buffer(2)]], constant uint &n [[buffer(3)]],
                   uint2 g [[thread_position_in_grid]])
{ float s = 0; for (uint k = 0; k < n; k++) s += a[g.y * n + k] * b[k * n + g.x]; c[g.y * n + g.x] = s; }

// Needs more live values than the register file holds: exercises spill memory.
kernel void spill(device const float4 *a [[buffer(0)]], device float4 *o [[buffer(1)]],
                  uint i [[thread_position_in_grid]])
{
    float4 v[40];
    for (int k = 0; k < 40; k++) v[k] = a[i * 40 + k];
    for (int r = 0; r < 3; r++)
        for (int k = 0; k < 40; k++) v[k] = v[(k * 7 + r) % 40] * v[(k * 13 + 5) % 40] + v[(k * 3 + 1) % 40];
    float4 s = 0;
    for (int k = 0; k < 40; k++) s += v[k] * float(k);
    o[i] = s;
}

// ---- drawing ----
struct V0 { float4 pos [[position]]; };
vertex V0 tri_vs(uint vid [[vertex_id]])
{ float2 p = float2(vid == 1 ? 3.0f : -1.0f, vid == 2 ? 3.0f : -1.0f); V0 o; o.pos = float4(p, 0, 1); return o; }
fragment float4 green_fs() { return float4(0, 1, 0, 1); }

struct VIn { float2 pos [[attribute(0)]]; float2 uv [[attribute(1)]]; float4 col [[attribute(2)]]; };
struct VOut { float4 pos [[position]]; float2 uv; float4 col; float flatv [[flat]]; };
struct U { float4x4 m; float4 tint; };
vertex VOut quad_vs(VIn in [[stage_in]], constant U &u [[buffer(1)]], uint iid [[instance_id]])
{ VOut o; o.pos = u.m * float4(in.pos, 0, 1); o.uv = in.uv; o.col = in.col; o.flatv = float(iid); return o; }
fragment float4 col_fs(VOut in [[stage_in]]) { return in.col; }
fragment float4 quad_fs(VOut in [[stage_in]], texture2d<float> t [[texture(0)]], sampler s [[sampler(0)]],
                        constant U &u [[buffer(0)]])
{ return t.sample(s, in.uv) * in.col * u.tint + in.flatv * 0.001f; }

fragment float4 discard_fs(VOut in [[stage_in]], texture2d<float> t [[texture(0)]], sampler s [[sampler(0)]])
{ float4 c = t.sample(s, in.uv); if (c.a < 0.5f) discard_fragment(); return c; }

struct DOut { float4 c [[color(0)]]; float d [[depth(any)]]; };
fragment DOut depth_fs(VOut in [[stage_in]]) { DOut o; o.c = in.col; o.d = in.uv.x; return o; }

struct MOut { float4 a [[color(0)]]; float4 b [[color(1)]]; };
fragment MOut mrt_fs(VOut in [[stage_in]]) { MOut o; o.a = in.col; o.b = float4(in.uv, 0, 1); return o; }

fragment float4 blur_fs(VOut in [[stage_in]], texture2d<float> t [[texture(0)]], sampler s [[sampler(0)]],
                        constant float4 *w [[buffer(0)]])
{ float4 c = 0; for (int i = 0; i < 13; i++) c += t.sample(s, in.uv + w[i].xy) * w[i].z; return c; }

fragment float4 heavy_fs(V0 in [[stage_in]], constant float4 &k [[buffer(0)]])
{
    float2 p = in.pos.xy * k.x; float v = 0;
    for (int i = 0; i < 64; i++) { p = float2(sin(p.y + k.y), cos(p.x - k.z)) * 1.3f; v += length(p); }
    return float4(v * k.w, p, 1);
}
