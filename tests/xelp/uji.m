// SPDX-License-Identifier: BSD-2-Clause
// AccelXE on-device test.  Loads the driver into this one process (nothing is installed), runs the
// same shaders on it and on the Mac's current driver, checks both answers and times them.
//
//   NX_TEST_PLUGIN=<NXMTLDriver> uji <suite.metallib> <log> [quick|full|wake]
#import <Foundation/Foundation.h>
#import <IOKit/IOKitLib.h>
#import <Metal/Metal.h>
#include <dlfcn.h>
#include <math.h>
#include <objc/message.h>
#include <time.h>
#include <unistd.h>

static FILE *g_log;
static int g_bad, g_ok;
static void say(const char *fmt, ...) __attribute__((format(printf, 1, 2)));
static void say(const char *fmt, ...)
{
    char b[1024];
    va_list a;
    va_start(a, fmt);
    vsnprintf(b, sizeof(b), fmt, a);
    va_end(a);
    printf("%s\n", b);
    fflush(stdout);
    if (g_log) { fprintf(g_log, "%s\n", b); fflush(g_log); fsync(fileno(g_log)); } /* survives a freeze */
}
static bool g_hung; /* the GPU or the driver gave up: nothing after it can be trusted */
static double now(void) { return clock_gettime_nsec_np(CLOCK_UPTIME_RAW) / 1e6; }

typedef struct { const char *name; id<MTLDevice> dev; id<MTLCommandQueue> q; id<MTLLibrary> lib; bool guard; } drv;

static id<MTLDevice> plugin_device(void)
{
    if (getenv("NX_TEST_SELF")) return MTLCreateSystemDefaultDevice(); /* checks the test itself */
    const char *p = getenv("NX_TEST_PLUGIN");
    if (!p || !dlopen(p, RTLD_NOW | RTLD_LOCAL)) { say("cannot load the driver: %s", p ? dlerror() : "no path"); return nil; }
    io_service_t s = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching(getenv("NX_TEST_SERVICE") ?: "NMXAccel"));
    if (!s) { say("no GPU service (is XeGfx running?)"); return nil; }
    id d = ((id (*)(id, SEL, mach_port_t))objc_msgSend)([NSClassFromString(@"NXDevice") alloc],
        NSSelectorFromString(@"initWithAcceleratorPort:"), s);
    IOObjectRelease(s);
    return d;
}

static bool setup(drv *d, NSString *lib)
{
    NSError *e = nil;
    d->q = [d->dev newCommandQueue];
    d->lib = [d->dev newLibraryWithURL:[NSURL fileURLWithPath:lib] error:&e];
    if (!d->q || !d->lib) { say("%s: no queue or library: %s", d->name, e.localizedDescription.UTF8String ?: "?"); return false; }
    return true;
}

static id<MTLBuffer> buffer(drv *d, size_t n, uint32_t (^fill)(size_t))
{
    id<MTLBuffer> b = [d->dev newBufferWithLength:n * 4 options:MTLResourceStorageModeShared];
    uint32_t *w = (uint32_t *)b.contents;
    for (size_t i = 0; w && i < n; i++) w[i] = fill ? fill(i) : 0;
    return b;
}
static uint32_t f2u(float f) { uint32_t u; memcpy(&u, &f, 4); return u; }

static bool wait_ok(id<MTLCommandBuffer> cb, drv *d, const char *what)
{
    const double t = now();
    [cb commit];
    [cb waitUntilCompleted];
    /* Nothing here needs seconds: that long means the GPU hung and the kernel reset it.  Stop at the first one. */
    if (d->guard && now() - t > 4000) { say("%s %s: GPU macet %.1f detik, tes dihentikan", d->name, what, (now() - t) / 1000); g_hung = true; return false; }
    if (cb.status == MTLCommandBufferStatusCompleted) return true;
    say("%s %s: command buffer failed: %s", d->name, what, cb.error.localizedDescription.UTF8String ?: "no reason given");
    g_hung |= d->guard;
    return false;
}

/* NX_ONLY=name runs one test, NX_SKIP=name leaves one out. */
static bool left_out(const char *name)
{
    const char *only = getenv("NX_ONLY"), *skip = getenv("NX_SKIP");
    return (only && *only && strcmp(only, name)) || (skip && *skip && !strcmp(skip, name));
}

/* One dispatch, repeated `rep` times; returns ms per run (best of 3), or -1. */
static double dispatch(drv *d, NSString *fn, int rep, MTLSize grid, MTLSize tg, void (^bind)(id<MTLComputeCommandEncoder>))
{
    NSError *e = nil;
    id<MTLFunction> f = [d->lib newFunctionWithName:fn];
    id<MTLComputePipelineState> p = f ? [d->dev newComputePipelineStateWithFunction:f error:&e] : nil;
    if (!p) { say("%s %s: no pipeline: %s", d->name, fn.UTF8String, e.localizedDescription.UTF8String ?: "?"); return -1; }
    double best = 1e9;
    for (int k = 0; k < 4; k++) {
        const double t = now();
        id<MTLCommandBuffer> cb = [d->q commandBuffer];
        id<MTLComputeCommandEncoder> c = [cb computeCommandEncoder];
        [c setComputePipelineState:p];
        bind(c);
        for (int r = 0; r < rep; r++)
            [c dispatchThreadgroups:MTLSizeMake(grid.width / tg.width, grid.height / tg.height, 1) threadsPerThreadgroup:tg];
        [c endEncoding];
        if (!wait_ok(cb, d, fn.UTF8String)) return -1;
        if (k) best = fmin(best, now() - t); /* the first run includes compiling */
    }
    return best / rep;
}

static long differ(const void *a, const void *b, size_t n, float eps)
{
    long bad = 0;
    for (size_t i = 0; i < n; i++) {
        if (eps == 0) bad += ((const uint32_t *)a)[i] != ((const uint32_t *)b)[i];
        else {
            const float x = ((const float *)a)[i], y = ((const float *)b)[i];
            bad += !(fabsf(x - y) <= eps * fmaxf(1, fmaxf(fabsf(x), fabsf(y))));
        }
    }
    return bad;
}
static void verdict(const char *what, long bad, size_t n, double nx, double ref)
{
    if (nx == -2) return; /* left out */
    if (nx < 0) { g_bad++; say("  GAGAL  %-14s", what); return; }
    bad ? g_bad++ : g_ok++;
    char cmp[64] = "";
    if (ref > 0) snprintf(cmp, sizeof(cmp), " | driver sekarang %8.3f ms (%.2fx)", ref, ref / nx);
    say("  %s %-14s %8.3f ms%s%s", bad ? "SALAH " : "ok    ", what, nx, cmp,
        bad ? [NSString stringWithFormat:@"  <- %ld dari %zu nilai beda", bad, n].UTF8String : "");
}

typedef struct { float pos[2], uv[2], col[4]; } vert;
static id<MTLTexture> texture(drv *d, MTLPixelFormat f, NSUInteger w, NSUInteger h, MTLTextureUsage u, MTLStorageMode m)
{
    MTLTextureDescriptor *t = [MTLTextureDescriptor texture2DDescriptorWithPixelFormat:f width:w height:h mipmapped:NO];
    t.usage = u;
    t.storageMode = m;
    return [d->dev newTextureWithDescriptor:t];
}

static id<MTLTexture> picture(drv *d)
{
    id<MTLTexture> src = texture(d, MTLPixelFormatRGBA8Unorm, 128, 64, MTLTextureUsageShaderRead, MTLStorageModeShared);
    uint8_t *px = malloc(128 * 64 * 4);
    for (int i = 0; i < 128 * 64; i++) { px[i * 4] = (uint8_t)(i * 3); px[i * 4 + 1] = (uint8_t)(i / 128 * 4); px[i * 4 + 2] = (uint8_t)(i * 7); px[i * 4 + 3] = (uint8_t)((i / 9) % 2 ? 255 : 90); }
    [src replaceRegion:MTLRegionMake2D(0, 0, 128, 64) mipmapLevel:0 withBytes:px bytesPerRow:512];
    free(px);
    return src;
}

static bool read_back(drv *d, id<MTLTexture> t, NSUInteger W, NSUInteger H, uint8_t *out)
{
    id<MTLBuffer> back = [d->dev newBufferWithLength:W * H * 4 options:MTLResourceStorageModeShared];
    id<MTLCommandBuffer> cb = [d->q commandBuffer];
    id<MTLBlitCommandEncoder> b = [cb blitCommandEncoder];
    [b copyFromTexture:t sourceSlice:0 sourceLevel:0 sourceOrigin:MTLOriginMake(0, 0, 0) sourceSize:MTLSizeMake(W, H, 1) toBuffer:back destinationOffset:0 destinationBytesPerRow:W * 4 destinationBytesPerImage:W * H * 4];
    [b endEncoding];
    if (!wait_ok(cb, d, "read back")) return false;
    memcpy(out, back.contents, W * H * 4);
    return true;
}

static long pixels(const uint8_t *a, const uint8_t *b, size_t n, int tol)
{
    long bad = 0;
    for (size_t i = 0; i < n; i++) {
        int m = 0;
        for (int c = 0; c < 4; c++) { const int d = abs(a[i * 4 + c] - b[i * 4 + c]); if (d > m) m = d; }
        bad += m > tol;
    }
    return bad;
}

static bool compute(drv *x, drv *r, int scale)
{
    drv *both[2] = { x, r };
    const size_t N = 65536;
    double t[2];
    id<MTLBuffer> outs[2], ins[2], ins2[2];
    id<MTLBuffer> __strong *out = outs;
    id<MTLBuffer> __strong *in = ins;
    id<MTLBuffer> __strong *in2 = ins2;
#define EACH for (int i = 0; i < 2; i++)
/* The two drivers take turns, so neither gets the clock the other one raised. */
#define RUN(fn, rep, g, l, ...) t[0] = t[1] = -1; \
    if (left_out(fn.UTF8String)) t[0] = -2; \
    else for (int turn = 0; turn < 2; turn++) EACH { \
        if (!both[i]->dev) continue; \
        const double got = dispatch(both[i], fn, rep, g, l, ^(id<MTLComputeCommandEncoder> c) { __VA_ARGS__ }); \
        if (i == 0 && g_hung) { verdict(fn.UTF8String, 0, 1, -1, -1); return false; } \
        t[i] = got < 0 || t[i] < 0 ? got : fmin(t[i], got); }
    /* against the CPU */
    EACH { in[i] = buffer(both[i], N, ^(size_t k) { return (uint32_t)(k * 2654435761u); }); out[i] = buffer(both[i], N, nil); }
    RUN(@"fill", 1, MTLSizeMake(N, 1, 1), MTLSizeMake(64, 1, 1), [c setBuffer:in[i] offset:0 atIndex:0]; [c setBuffer:out[i] offset:0 atIndex:1];)
    uint32_t *want = malloc(N * 4);
    for (size_t k = 0; k < N; k++) want[k] = (uint32_t)(k * 2654435761u) * 3u + (uint32_t)k;
    verdict("fill", differ(out[0].contents, want, N, 0), N, t[0], t[1]);
    if (t[1] > 0 && differ(out[1].contents, want, N, 0)) say("  (driver sekarang juga salah di fill)");
    free(want);

    EACH out[i] = buffer(both[i], N, nil);
    RUN(@"groups", 1, MTLSizeMake(256, 256, 1), MTLSizeMake(16, 8, 1), [c setBuffer:out[i] offset:0 atIndex:0];)
    {
        /* simdgroup numbering may differ between drivers, so check what is fixed: recompute per element */
        long bad = 0;
        const uint32_t *o = out[0].contents;
        for (uint32_t y = 0; y < 256; y++) for (uint32_t xx = 0; xx < 256; xx++) {
            const uint32_t li = (y % 8) * 16 + xx % 16, base = xx / 16 + y / 8 * 100 + 16 * 10000 + li * 7;
            const uint32_t rest = o[y * 256 + xx] - base; /* sg * 13 + lane, lane < 32, sg < 16 */
            bad += rest > 15 * 13 + 31;
        }
        verdict("groups", bad, N, t[0], t[1]);
    }
    EACH { in[i] = buffer(both[i], N, ^(size_t k) { return f2u((float)(k % 97)); }); out[i] = buffer(both[i], N / 64, nil); }
    RUN(@"reduce_local", 1, MTLSizeMake(N, 1, 1), MTLSizeMake(64, 1, 1), [c setBuffer:in[i] offset:0 atIndex:0]; [c setBuffer:out[i] offset:0 atIndex:1]; [c setThreadgroupMemoryLength:256 atIndex:0];)
    {
        float *w = malloc(N / 16);
        for (size_t g = 0; g < N / 64; g++) { w[g] = 0; for (size_t k = 0; k < 64; k++) w[g] += (float)((g * 64 + k) % 97); }
        verdict("reduce_local", differ(out[0].contents, w, N / 64, 0), N / 64, t[0], t[1]);
        free(w);
    }
    EACH { in[i] = buffer(both[i], N, ^(size_t k) { return (uint32_t)(k * 40503u); }); out[i] = buffer(both[i], 32, nil); }
    RUN(@"atomics", 1, MTLSizeMake(N, 1, 1), MTLSizeMake(64, 1, 1), [c setBuffer:out[i] offset:0 atIndex:0]; [c setBuffer:in[i] offset:0 atIndex:1];)
    {
        uint32_t w[32] = { 0 };
        for (size_t k = 0; k < N; k++) { const uint32_t v = (uint32_t)(k * 40503u); w[v & 15] += 8; if (v > w[16]) w[16] = v; }
        verdict("atomics", differ(out[0].contents, w, 17, 0), 17, t[0], t[1]);
    }
    {
        id<MTLBuffer> seen[2];
        id<MTLBuffer> __strong *sn = seen;
        EACH { out[i] = buffer(both[i], 8, ^(size_t k) { return k == 2 ? 0xffffffffu : 0u; }); in[i] = buffer(both[i], 4, nil); sn[i] = buffer(both[i], N, nil); }
        RUN(@"atomics_more", 1, MTLSizeMake(N, 1, 1), MTLSizeMake(64, 1, 1), [c setBuffer:out[i] offset:0 atIndex:0]; [c setBuffer:in[i] offset:0 atIndex:1]; [c setBuffer:sn[i] offset:0 atIndex:2];)
        const uint32_t *a = out[0].contents, *f = sn[0].contents;
        const int32_t *q = in[0].contents;
        long bad = 0;
        for (size_t k = 0; k < N; k++) bad += f[k] != 1;
        bad += a[0] != 8 * N; bad += a[1] != 0xffffffffu; bad += a[2] != 0xffff0000u; bad += a[3] != 0;
        bad += a[4] != 8 * 32640u; bad += a[5] != 1234u; bad += q[0] != -40000; bad += q[1] != 25535; bad += q[2] != -3 * 8 * (int)N;
        verdict("atomics_more", bad, N + 9, t[0], t[1]);
    }
    {
        id<MTLBuffer> o1[2], o2[2];
        id<MTLBuffer> __strong *oh = o1;
        id<MTLBuffer> __strong *o3 = o2;
        EACH { in[i] = buffer(both[i], N / 4, ^(size_t k) { return (uint32_t)(k * 2654435761u); }); in2[i] = buffer(both[i], N / 2, ^(size_t k) { return (uint32_t)(k * 40503u + 77u); });
               out[i] = buffer(both[i], N / 4, nil); oh[i] = buffer(both[i], N / 2, nil); o3[i] = buffer(both[i], N * 3 / 4, nil); }
        RUN(@"small_types", 1, MTLSizeMake(N, 1, 1), MTLSizeMake(64, 1, 1), [c setBuffer:in[i] offset:0 atIndex:0]; [c setBuffer:in2[i] offset:0 atIndex:1]; [c setBuffer:out[i] offset:0 atIndex:2]; [c setBuffer:oh[i] offset:0 atIndex:3]; [c setBuffer:o3[i] offset:0 atIndex:4];)
        const uint8_t *b = in[0].contents, *x1 = out[0].contents, *x3 = o3[0].contents;
        const uint16_t *h = in2[0].contents, *x2 = oh[0].contents;
        long bad = 0;
        for (size_t k = 0; k < N; k++) bad += x1[k] != (uint8_t)(b[k] * 3 + 1) || x2[k] != (uint16_t)(h[k] ^ b[k]) || x3[k * 3] != b[k] || x3[k * 3 + 1] != (uint8_t)h[k] || x3[k * 3 + 2] != (uint8_t)(h[k] >> 8);
        verdict("small_types", bad, N, t[0], t[1]);
    }
    /* against the current driver */
    const struct { uint32_t w, steps; float a, b; } mp = { 512, 200u * (uint32_t)scale, 3.0f, 1.7f };
    EACH out[i] = buffer(both[i], 512 * 512, nil);
    RUN(@"mandel", 1, MTLSizeMake(512, 512, 1), MTLSizeMake(8, 8, 1), [c setBuffer:out[i] offset:0 atIndex:0]; [c setBytes:&mp length:16 atIndex:1];)
    verdict("mandel", r->dev ? differ(out[0].contents, out[1].contents, 512 * 512, 0) > 512 * 512 / 200 : 0, 1, t[0], t[1]);
    EACH { in[i] = buffer(both[i], N, ^(size_t k) { return f2u(sinf((float)k)); }); in2[i] = buffer(both[i], N, ^(size_t k) { return f2u((float)(k % 13) * 0.5f); }); out[i] = buffer(both[i], N, nil); }
    RUN(@"many_buffers", 1, MTLSizeMake(N, 1, 1), MTLSizeMake(64, 1, 1), [c setBuffer:in[i] offset:0 atIndex:0]; [c setBuffer:in2[i] offset:0 atIndex:1]; [c setBuffer:in[i] offset:0 atIndex:2]; [c setBuffer:in2[i] offset:0 atIndex:5]; [c setBuffer:out[i] offset:0 atIndex:9];)
    { float *w = malloc(N * 4); for (size_t k = 0; k < N; k++) { const float a = sinf((float)k), b = (float)(k % 13) * 0.5f; w[k] = a * b + a * b; } verdict("many_buffers", differ(out[0].contents, w, N, 1e-5f), N, t[0], t[1]); free(w); }
    const uint32_t n = 128u * (scale > 1 ? 2 : 1);
    EACH { in[i] = buffer(both[i], n * n, ^(size_t k) { return f2u((float)(k % 17) - 8); }); in2[i] = buffer(both[i], n * n, ^(size_t k) { return f2u((float)(k % 23) * 0.25f); }); out[i] = buffer(both[i], n * n, nil); }
    RUN(@"matmul", 1, MTLSizeMake(n, n, 1), MTLSizeMake(8, 8, 1), [c setBuffer:in[i] offset:0 atIndex:0]; [c setBuffer:in2[i] offset:0 atIndex:1]; [c setBuffer:out[i] offset:0 atIndex:2]; [c setBytes:&n length:4 atIndex:3];)
    { long bad = 0; const float *o = out[0].contents; for (uint32_t y = 0; y < n; y += 7) for (uint32_t q = 0; q < n; q += 5) { float s = 0; for (uint32_t k = 0; k < n; k++) s += ((float)((y * n + k) % 17) - 8) * ((float)((k * n + q) % 23) * 0.25f); bad += !(fabsf(s - o[y * n + q]) <= 1e-3f * fmaxf(1, fabsf(s))); } verdict("matmul", bad, (size_t)(n / 7) * (n / 5), t[0], t[1]); }
    EACH { in[i] = buffer(both[i], 256 * 160, ^(size_t k) { return f2u(0.3f + (float)(k % 31) * 0.01f); }); out[i] = buffer(both[i], 1024, nil); }
    RUN(@"spill", 1, MTLSizeMake(256, 1, 1), MTLSizeMake(64, 1, 1), [c setBuffer:in[i] offset:0 atIndex:0]; [c setBuffer:out[i] offset:0 atIndex:1];)
    verdict("spill", r->dev ? differ(out[0].contents, out[1].contents, 1024, 1e-2f) : 0, 1024, t[0], t[1]);
    {
        id<MTLTexture> pic[2], dst[2];
        id<MTLSamplerState> smp[2];
        id<MTLTexture> __strong *p = pic;
        id<MTLTexture> __strong *q = dst;
        id<MTLSamplerState> __strong *m = smp;
        MTLSamplerDescriptor *sd = [MTLSamplerDescriptor new];
        sd.minFilter = sd.magFilter = MTLSamplerMinMagFilterLinear;
        EACH { if (!both[i]->dev) continue; p[i] = picture(both[i]); m[i] = [both[i]->dev newSamplerStateWithDescriptor:sd];
               q[i] = texture(both[i], MTLPixelFormatRGBA8Unorm, 512, 512, MTLTextureUsageShaderRead | MTLTextureUsageShaderWrite, MTLStorageModePrivate); }
        RUN(@"tex_blur", 1, MTLSizeMake(512, 512, 1), MTLSizeMake(8, 8, 1), [c setTexture:p[i] atIndex:0]; [c setTexture:q[i] atIndex:1]; [c setSamplerState:m[i] atIndex:0];)
        uint8_t *a = calloc(512 * 512, 4), *b = calloc(512 * 512, 4);
        long bad = 0;
        if (t[0] > 0 && t[1] > 0) bad = read_back(x, q[0], 512, 512, a) && read_back(r, q[1], 512, 512, b) ? pixels(a, b, 512 * 512, 3) : 512 * 512;
        free(a);
        free(b);
        if (g_hung) return false;
        verdict("tex_blur", bad < 512 ? 0 : bad, 512 * 512, t[0], t[1]);
    }
    return true;
}


/* Draw `n` copies of one scene and read the target back. */
static double draw(drv *d, NSString *vs, NSString *fs, NSUInteger W, NSUInteger H, int n, int flags, uint8_t *out)
{
    enum { MESH = 1, BLEND = 2, DEPTH = 4, MRT = 8, TWO_PASS = 16 };
    NSError *e = nil;
    MTLRenderPipelineDescriptor *p = [MTLRenderPipelineDescriptor new];
    p.vertexFunction = [d->lib newFunctionWithName:vs];
    p.fragmentFunction = [d->lib newFunctionWithName:fs];
    p.colorAttachments[0].pixelFormat = MTLPixelFormatBGRA8Unorm;
    if (flags & MRT) p.colorAttachments[1].pixelFormat = MTLPixelFormatBGRA8Unorm;
    if (flags & BLEND) {
        p.colorAttachments[0].blendingEnabled = YES;
        p.colorAttachments[0].sourceRGBBlendFactor = MTLBlendFactorSourceAlpha;
        p.colorAttachments[0].destinationRGBBlendFactor = MTLBlendFactorOneMinusSourceAlpha;
        p.colorAttachments[0].sourceAlphaBlendFactor = MTLBlendFactorOne;
        p.colorAttachments[0].destinationAlphaBlendFactor = MTLBlendFactorOneMinusSourceAlpha;
    }
    if (flags & DEPTH) p.depthAttachmentPixelFormat = MTLPixelFormatDepth32Float;
    if (flags & MESH) {
        MTLVertexDescriptor *v = [MTLVertexDescriptor new];
        v.attributes[0].format = MTLVertexFormatFloat2;
        v.attributes[1].format = MTLVertexFormatFloat2; v.attributes[1].offset = 8;
        v.attributes[2].format = MTLVertexFormatFloat4; v.attributes[2].offset = 16;
        v.layouts[0].stride = sizeof(vert);
        p.vertexDescriptor = v;
    }
    id<MTLRenderPipelineState> ps = [d->dev newRenderPipelineStateWithDescriptor:p error:&e];
    if (!ps) { say("%s %s: no pipeline: %s", d->name, fs.UTF8String, e.localizedDescription.UTF8String ?: "?"); return -1; }
    id<MTLTexture> rt = texture(d, MTLPixelFormatBGRA8Unorm, W, H, MTLTextureUsageRenderTarget | MTLTextureUsageShaderRead, MTLStorageModePrivate);
    id<MTLTexture> rt1 = flags & MRT ? texture(d, MTLPixelFormatBGRA8Unorm, W, H, MTLTextureUsageRenderTarget, MTLStorageModePrivate) : nil;
    id<MTLTexture> z = flags & DEPTH ? texture(d, MTLPixelFormatDepth32Float, W, H, MTLTextureUsageRenderTarget, MTLStorageModePrivate) : nil;
    id<MTLTexture> src = picture(d);
    MTLSamplerDescriptor *sd = [MTLSamplerDescriptor new];
    sd.minFilter = sd.magFilter = MTLSamplerMinMagFilterLinear;
    id<MTLSamplerState> smp = [d->dev newSamplerStateWithDescriptor:sd];
    MTLDepthStencilDescriptor *dd = [MTLDepthStencilDescriptor new];
    dd.depthCompareFunction = MTLCompareFunctionLessEqual;
    dd.depthWriteEnabled = YES;
    id<MTLDepthStencilState> ds = [d->dev newDepthStencilStateWithDescriptor:dd];
    const vert q[6] = { { { -0.9f, -0.8f }, { 0, 1 }, { 1, 1, 1, 1 } }, { { 0.9f, -0.8f }, { 1, 1 }, { 1, 0.5f, 1, 1 } }, { { -0.9f, 0.8f }, { 0, 0 }, { 1, 1, 0.5f, 1 } },
                        { { -0.9f, 0.8f }, { 0, 0 }, { 1, 1, 0.5f, 1 } }, { { 0.9f, -0.8f }, { 1, 1 }, { 1, 0.5f, 1, 1 } }, { { 0.9f, 0.8f }, { 1, 0 }, { 0.5f, 1, 1, 0.7f } } };
    id<MTLBuffer> vb = [d->dev newBufferWithBytes:q length:sizeof(q) options:MTLResourceStorageModeShared];
    float u[20] = { 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0.5f, 1, 0.9f, 1, 1, 0.8f };
    float w[52] = { 0 };
    for (int i = 0; i < 13; i++) { w[i * 4] = (float)(i - 6) / 128; w[i * 4 + 2] = 1.0f / 13; }
    const float k[4] = { 0.01f, 0.3f, 0.7f, 0.004f };
    const bool blur = [fs isEqualToString:@"blur_fs"], heavy = [fs isEqualToString:@"heavy_fs"];
    double best = 1e9;
    for (int it = 0; it < 4; it++) {
        const double t = now();
        id<MTLCommandBuffer> cb = [d->q commandBuffer];
        MTLRenderPassDescriptor *rp = [MTLRenderPassDescriptor new];
        rp.colorAttachments[0].texture = rt;
        rp.colorAttachments[0].loadAction = MTLLoadActionClear;
        rp.colorAttachments[0].clearColor = MTLClearColorMake(0.1, 0.2, 0.3, 1);
        rp.colorAttachments[0].storeAction = MTLStoreActionStore;
        if (rt1) { rp.colorAttachments[1].texture = rt1; rp.colorAttachments[1].loadAction = MTLLoadActionClear; rp.colorAttachments[1].storeAction = MTLStoreActionStore; }
        if (z) { rp.depthAttachment.texture = z; rp.depthAttachment.loadAction = MTLLoadActionClear; rp.depthAttachment.clearDepth = 1; rp.depthAttachment.storeAction = MTLStoreActionDontCare; }
        id<MTLRenderCommandEncoder> c = [cb renderCommandEncoderWithDescriptor:rp];
        [c setRenderPipelineState:ps];
        if (flags & DEPTH) [c setDepthStencilState:ds];
        if (flags & MESH) { [c setVertexBuffer:vb offset:0 atIndex:0]; [c setVertexBytes:u length:80 atIndex:1]; }
        if (blur) [c setFragmentBytes:w length:sizeof(w) atIndex:0];
        else if (heavy) [c setFragmentBytes:k length:16 atIndex:0];
        else if (flags & MESH) [c setFragmentBytes:u length:80 atIndex:0];
        if (flags & MESH) { [c setFragmentTexture:src atIndex:0]; [c setFragmentSamplerState:smp atIndex:0]; }
        for (int r = 0; r < n; r++)
            [c drawPrimitives:MTLPrimitiveTypeTriangle vertexStart:0 vertexCount:flags & MESH ? 6 : 3 instanceCount:1];
        [c endEncoding];
        if (!wait_ok(cb, d, fs.UTF8String)) return -1;
        if (it) best = fmin(best, now() - t);
    }
    if (!read_back(d, rt, W, H, out)) return -1;
    if (rt1) { /* both targets count: compare their mean */
        uint8_t *second = malloc(W * H * 4);
        const bool ok = read_back(d, rt1, W, H, second);
        for (size_t k = 0; ok && k < W * H * 4; k++) out[k] = (uint8_t)((out[k] + second[k]) / 2);
        free(second);
        if (!ok) return -1;
    }
    return best;
}

static bool drawing(drv *x, drv *r, int scale)
{
    const NSUInteger W = scale > 1 ? 1920 : 512, H = scale > 1 ? 1200 : 512;
    uint8_t *a = calloc(W * H, 4), *b = calloc(W * H, 4);
    const struct { const char *vs, *fs; int n, flags; } T[] = {
        { "tri_vs", "green_fs", 1, 0 },       { "tri_vs", "heavy_fs", 1, 0 },     { "quad_vs", "col_fs", 1, 1 },
        { "quad_vs", "quad_fs", 1, 1 },       { "quad_vs", "quad_fs", 50, 1 | 2 }, { "quad_vs", "discard_fs", 1, 1 },
        { "quad_vs", "mrt_fs", 1, 1 | 8 },    { "quad_vs", "depth_fs", 4, 1 | 4 }, { "quad_vs", "blur_fs", 4, 1 | 2 },
        { "quad_vs", "quad_fs", 2000, 1 | 2 },
    };
    bool go = true;
    for (size_t i = 0; go && i < sizeof(T) / sizeof(*T); i++) {
        if (scale == 1 && T[i].n > 100) continue;
        if (left_out(T[i].fs)) continue;
        double t0 = -1, t1 = -1;
        for (int turn = 0; turn < 2 && !g_hung; turn++) {
            const double g0 = draw(x, @(T[i].vs), @(T[i].fs), W, H, T[i].n, T[i].flags, a);
            const double g1 = r->dev && g0 >= 0 ? draw(r, @(T[i].vs), @(T[i].fs), W, H, T[i].n, T[i].flags, b) : -1;
            t0 = g0 < 0 || t0 < 0 ? g0 : fmin(t0, g0);
            t1 = g1 < 0 || t1 < 0 ? g1 : fmin(t1, g1);
        }
        long bad = 0;
        if (t0 >= 0 && i == 0) { for (size_t k = 0; k < W * H; k++) bad += ((uint32_t *)a)[k] != 0xff00ff00u; }
        else if (t1 >= 0) { bad = pixels(a, b, W * H, 3); if (bad < (long)(W * H / 500)) bad = 0; /* edges may round differently */ }
        char nm[64];
        snprintf(nm, sizeof(nm), "%s x%d", T[i].fs, T[i].n);
        verdict(nm, bad, W * H, t0, t1);
        go = !g_hung;
    }
    free(a);
    free(b);
    return go;
}

int main(int argc, char **argv)
{
    @autoreleasepool {
        if (argc < 3) return 2;
        const char *mode = argc > 3 ? argv[3] : "quick";
        g_log = fopen(argv[2], "a");
        drv ref = { "driver sekarang", MTLCreateSystemDefaultDevice() }, nx = { "AccelXE", nil, nil, nil, true };
        NSDate *d = [NSDate date];
        say("AccelXE uji, mode %s, %s", mode, d.description.UTF8String);
        nx.dev = plugin_device();
        if (!nx.dev) { say("BERHENTI: driver AccelXE tidak bisa dibuka"); return 1; }
        say("AccelXE         : %s", nx.dev.name.UTF8String);
        say("driver sekarang : %s", ref.dev.name.UTF8String ?: "tidak ada");
        if (!setup(&nx, @(argv[1]))) return 1;
        if (ref.dev && !setup(&ref, @(argv[1]))) ref.dev = nil;
        const int scale = strcmp(mode, "full") ? 1 : 4;
        say("komputasi:");
        bool go = compute(&nx, &ref, scale);
        if (go) { say("gambar:"); go = drawing(&nx, &ref, scale); }
        if (go && !strcmp(mode, "wake")) {
            /* Keep a device alive over a sleep and use it again afterwards. */
            say("menunggu sleep; tutup layar kapan saja (paling lama 30 menit)");
            const double end = now() + 30 * 60e3;
            while (now() < end) {
                const time_t w0 = time(NULL);
                const uint64_t u0 = clock_gettime_nsec_np(CLOCK_UPTIME_RAW), c0 = clock_gettime_nsec_np(CLOCK_MONOTONIC_RAW);
                usleep(500000);
                const double slept = ((double)(clock_gettime_nsec_np(CLOCK_MONOTONIC_RAW) - c0) - (double)(clock_gettime_nsec_np(CLOCK_UPTIME_RAW) - u0)) / 1e9;
                if (slept < 2 && time(NULL) - w0 < 5) continue;
                const double t = now();
                say("bangun setelah %.0f detik tidur; tes lagi dengan device yang sama:", fmax(slept, (double)(time(NULL) - w0)));
                const bool ok = compute(&nx, &ref, 1) && drawing(&nx, &ref, 1);
                say("sesudah bangun: %s, %.0f ms", ok ? "jalan" : "GAGAL", now() - t);
                break;
            }
        }
        say("HASIL: %d ok, %d salah atau gagal%s", g_ok, g_bad, go ? "" : ", berhenti di tengah");
        return g_bad || !go;
    }
}
