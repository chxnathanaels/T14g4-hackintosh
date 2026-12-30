// rows <plugin or -> <log>: reads textures back the way Safari and Chrome do, row by row, and checks every byte.
// "-" is the driver in use; a path loads that Metal layer into this program only. NVMTL_ROW_AHEAD=0 with NVMTL_PROCESS_ENV=1 is the old way.
#import <Foundation/Foundation.h>
#import <IOKit/IOKitLib.h>
#import <Metal/Metal.h>
#import <objc/message.h>
#include <dlfcn.h>
#include <pthread.h>
#include <time.h>
static FILE *L; static int bad, good; static id<MTLDevice> dev; static id<MTLCommandQueue> q;
static void say(const char *f, ...) { char b[600]; va_list a; va_start(a, f); vsnprintf(b, sizeof b, f, a); va_end(a); puts(b); fflush(stdout); if (L) { fprintf(L, "%s\n", b); fflush(L); fsync(fileno(L)); } }
static double now(void) { return clock_gettime_nsec_np(CLOCK_UPTIME_RAW) / 1e6; }
static uint32_t pat(uint32_t s, uint32_t x, uint32_t y) { uint32_t v = (x * 2654435761u) ^ (y * 40503u + s * 97u); return v ^ v >> 13; }
static id<MTLTexture> tex(MTLPixelFormat f, uint32_t w, uint32_t h, uint32_t mips, uint32_t slices) {
    MTLTextureDescriptor *d = [MTLTextureDescriptor texture2DDescriptorWithPixelFormat:f width:w height:h mipmapped:NO]; d.mipmapLevelCount = mips; if (slices > 1) { d.textureType = MTLTextureType2DArray; d.arrayLength = slices; }
    d.usage = MTLTextureUsageRenderTarget | MTLTextureUsageShaderRead; d.storageMode = MTLStorageModeManaged; return [dev newTextureWithDescriptor:d]; }
static uint32_t *image(uint32_t s, uint32_t words, uint32_t h) { uint32_t *p = malloc((size_t)words * h * 4); for (uint32_t y = 0; y < h; y++) for (uint32_t x = 0; x < words; x++) p[y * words + x] = pat(s, x, y); return p; }
static void put(id<MTLTexture> t, uint32_t s, uint32_t w, uint32_t h, uint32_t words, uint32_t level, uint32_t slice) {   // by the GPU, from a buffer
    uint32_t *p = image(s, words, h); id<MTLBuffer> b = [dev newBufferWithBytes:p length:(size_t)words * h * 4 options:MTLResourceStorageModeShared]; free(p);
    id<MTLCommandBuffer> c = [q commandBuffer]; id<MTLBlitCommandEncoder> e = [c blitCommandEncoder];
    [e copyFromBuffer:b sourceOffset:0 sourceBytesPerRow:words * 4 sourceBytesPerImage:(size_t)words * h * 4 sourceSize:MTLSizeMake(w, h, 1) toTexture:t destinationSlice:slice destinationLevel:level destinationOrigin:MTLOriginMake(0, 0, 0)];
    [e synchronizeResource:t]; [e endEncoding]; [c commit]; [c waitUntilCompleted]; }
static void result(const char *n, long wrong, double ms) { wrong ? bad++ : good++; say("  %s %-34s %8.1f ms%s", wrong ? "SALAH " : "ok    ", n, ms, wrong ? "  <- isi beda" : ""); }
typedef enum { UP, DOWN, REPLACE, COPY, BLOCKS, PART } kind;
static void rows(const char *n, MTLPixelFormat f, uint32_t bpp, uint32_t W, uint32_t H, uint32_t level, uint32_t slice, kind k) {
    id<MTLTexture> t = tex(f, W << level, H << level, level + 1, slice ? 3 : 1); const uint32_t words = W * bpp / 4; put(t, 1, W, H, words, level, slice);
    uint32_t seed = 1, step = k == BLOCKS ? 3 : 1, x0 = k == PART ? 100 : 0, w = k == PART ? 333 : W; uint32_t *r = malloc((size_t)words * 4 * step + 64); long wrong = 0; double t0 = now(), skip = 0;
    for (uint32_t i = 0; i + step <= H; i += step) {
        const uint32_t y = k == DOWN ? H - 1 - i : i;
        if ((k == REPLACE || k == COPY) && (i == 2 || i == 90 || i == 91 || i == H / 2 || i == H - 1)) { const double a = now(); seed++;
            if (k == COPY) put(t, seed, W, H, words, level, slice);
            else { uint32_t *p = image(seed, words, H); [t replaceRegion:MTLRegionMake2D(0, 0, W, H) mipmapLevel:level slice:slice withBytes:p bytesPerRow:words * 4 bytesPerImage:0]; free(p); } skip += now() - a; }
        [t getBytes:r bytesPerRow:words * 4 bytesPerImage:0 fromRegion:MTLRegionMake2D(x0, y, w, step) mipmapLevel:level slice:slice];
        const double a = now(); for (uint32_t j = 0; j < step; j++) for (uint32_t x = 0; x < w * bpp / 4; x++) wrong += r[j * words + x] != pat(seed, x + x0 * bpp / 4, y + j); skip += now() - a; }
    result(n, wrong, now() - t0 - skip); free(r); }
static volatile int stop; static void *busy(void *a) { @autoreleasepool { id<MTLTexture> t = tex(MTLPixelFormatRGBA8Unorm, 256, 256, 1, 1); uint32_t s = 5; while (!stop) { @autoreleasepool { put(t, s++, 256, 256, 256, 0, 0); } } } return NULL; }
int main(int c, char **v) { @autoreleasepool { if (c < 3) return 2; L = fopen(v[2], "a");
    if (strcmp(v[1], "-")) { if (!dlopen(v[1], RTLD_NOW | RTLD_LOCAL)) { say("BERHENTI: %s", dlerror()); return 3; }
        io_service_t s = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("NMXAccel")); Class k = NSClassFromString(@"XeMTLDevice"); if (!s || !k) { say("BERHENTI: %s", s ? "kelas driver tidak ada" : "XeGfx tidak jalan"); return 3; }
        dev = ((id (*)(id, SEL, mach_port_t))objc_msgSend)([k alloc], NSSelectorFromString(@"initWithAcceleratorPort:"), s); }
    else dev = MTLCreateSystemDefaultDevice();
    if (!dev) { say("BERHENTI: driver tidak bisa dibuka"); return 3; } q = [dev newCommandQueue]; say("%s", dev.name.UTF8String);
    const MTLPixelFormat A = MTLPixelFormatRGBA8Unorm, B = MTLPixelFormatBGRA8Unorm, H = MTLPixelFormatRGBA16Uint;
    rows("1920x1080, atas ke bawah", A, 4, 1920, 1080, 0, 0, UP); rows("1920x1080, bawah ke atas", B, 4, 1920, 1080, 0, 0, DOWN); rows("1920x1080, 8 byte", H, 8, 1920, 1080, 0, 0, UP); rows("sebagian lebar", A, 4, 1920, 1080, 0, 0, PART);
    rows("tiga baris sekaligus", A, 4, 640, 480, 0, 0, BLOCKS); rows("level 1", A, 4, 512, 300, 1, 0, UP); rows("lapisan 2", B, 4, 512, 300, 0, 2, DOWN); rows("diisi ulang di tengah, CPU", A, 4, 1000, 700, 0, 0, REPLACE); rows("diisi ulang di tengah, GPU", A, 4, 1000, 700, 0, 0, COPY);
    { pthread_t t; stop = 0; pthread_create(&t, NULL, busy, NULL); rows("GPU dipakai thread lain", A, 4, 1920, 1080, 0, 0, UP); rows("sama, diisi ulang di tengah", A, 4, 800, 500, 0, 0, COPY); stop = 1; pthread_join(t, NULL); }
    { id<MTLTexture> t = tex(A, 3000, 2000, 1, 1); uint32_t *p = image(3, 3000, 2000), *r = calloc(3000 * 2000, 4); double b = 1e9, g = 1e9; for (int i = 0; i < 4; i++) { double a = now(); [t replaceRegion:MTLRegionMake2D(0, 0, 3000, 2000) mipmapLevel:0 withBytes:p bytesPerRow:12000]; b = fmin(b, now() - a); a = now(); [t getBytes:r bytesPerRow:12000 fromRegion:MTLRegionMake2D(0, 0, 3000, 2000) mipmapLevel:0]; g = fmin(g, now() - a); }
      result("3000x2000 kirim", memcmp(p, r, 3000 * 2000 * 4) != 0, b); say("         3000x2000 baca sekaligus          %8.1f ms", g);
      id<MTLBuffer> u = [dev newBufferWithBytes:p length:3000 * 2000 * 4 options:MTLResourceStorageModeShared]; double m = 1e9; for (int i = 0; i < 4; i++) { double a = now(); memcpy(r, u.contents, 3000 * 2000 * 4); m = fmin(m, now() - a); } say("         baca buffer 24 MB oleh CPU        %8.1f ms", m); free(p); free(r); }
    { double a = 0, b = 0, m = 0; const int N = 8; for (int i = 0; i < N; i++) @autoreleasepool { NSString *s = [NSString stringWithFormat:@"#include <metal_stdlib>\nusing namespace metal; struct V { float4 p [[position]]; float2 u; }; vertex V vs(uint i [[vertex_id]]) { V o; float2 p(i & 1, i >> 1); o.u = p * 2; o.p = float4(p * 4 - 1, 0, 1); return o; }\nfragment float4 fs(V v [[stage_in]], texture2d<float> t [[texture(0)]], sampler s [[sampler(0)]], constant float4 &k [[buffer(0)]]) { float4 c = t.sample(s, v.u); c.rgb += sin(c.r * %u.%06u) * .001; float l = dot(c.rgb, float3(.2126, .7152, .0722)); float3 x = mix(float3(l), c.rgb, k.x); x = pow(max((x - .5) * k.y + .5 + k.z, 0), k.w); return float4(x, c.a); }", i + 1, arc4random_uniform(1000000)]; NSError *e = nil;
        double t0 = now(); id<MTLLibrary> l = [dev newLibraryWithSource:s options:nil error:&e]; double t1 = now(); MTLRenderPipelineDescriptor *d = [MTLRenderPipelineDescriptor new]; d.vertexFunction = [l newFunctionWithName:@"vs"]; d.fragmentFunction = [l newFunctionWithName:@"fs"]; d.colorAttachments[0].pixelFormat = B;
        id ps = l ? [dev newRenderPipelineStateWithDescriptor:d error:&e] : nil; double t2 = now(); if (!ps) { say("  SALAH  shader: %s", e.localizedDescription.UTF8String ?: "?"); bad++; break; } a += t1 - t0; b += t2 - t1; m = fmax(m, t2 - t0); }
      say("         shader baru: compiler Apple %.1f ms, driver %.1f ms, terlama %.1f ms", a / N, b / N, m); }
    say("HASIL: %d ok, %d salah", good, bad); return bad ? 1 : 0; } }
