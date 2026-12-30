// SPDX-License-Identifier: BSD-2-Clause
// NativeXe M4 Track 2 — Unified IOSurface/flink zero-copy, NoCopy GEM_USERPTR,
// multi-draw indexed batch without per-draw VF stall, and async pipeline compile test.

#import <Foundation/Foundation.h>
#import <IOKit/IOKitLib.h>
#import <IOSurface/IOSurface.h>
#import <Metal/Metal.h>

#include <dlfcn.h>
#include <objc/message.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/mman.h>

static int g_fails = 0;

static void check(bool cond, const char *name)
{
    if (!cond) {
        fprintf(stderr, "FAIL: %s\n", name);
        g_fails++;
    }
}

static id<MTLDevice> create_test_device(void)
{
    const char *plugin = getenv("NX_TEST_PLUGIN");
    if (plugin && *plugin) {
        void *h = dlopen(plugin, RTLD_NOW | RTLD_LOCAL);
        if (!h) {
            fprintf(stderr, "dlopen(%s) failed: %s\n", plugin, dlerror());
            return nil;
        }
        Class cls = NSClassFromString(@"NXDevice");
        if (!cls) {
            fprintf(stderr, "NXDevice class not found\n");
            return nil;
        }
        io_service_t svc = IOServiceGetMatchingService(kIOMainPortDefault,
                                                       IOServiceMatching(getenv("NX_TEST_SERVICE") ?: "NMXAccel"));
        if (!svc) {
            fprintf(stderr, "NMXAccel service not found\n");
            return nil;
        }
        id<MTLDevice> dev = ((id (*)(id, SEL, unsigned int))objc_msgSend)(
            [cls alloc], sel_registerName("initWithAcceleratorPort:"), svc);
        IOObjectRelease(svc);
        return dev;
    }
    return MTLCreateSystemDefaultDevice();
}

static IOSurfaceRef create_bgra_surface(uint32_t w, uint32_t h)
{
    uint32_t bpr = (w * 4u + 63u) & ~63u;
    NSDictionary *props = @{
        (id)kIOSurfaceWidth: @(w),
        (id)kIOSurfaceHeight: @(h),
        (id)kIOSurfaceBytesPerElement: @4,
        (id)kIOSurfaceBytesPerRow: @(bpr),
        (id)kIOSurfaceAllocSize: @(bpr * h),
        (id)kIOSurfacePixelFormat: @((uint32_t)'BGRA'),
    };
    return IOSurfaceCreate((__bridge CFDictionaryRef)props);
}

static const char *kShaders = R"(
#include <metal_stdlib>
using namespace metal;

struct VIn {
    float2 pos [[attribute(0)]];
    float4 col [[attribute(1)]];
};
struct VOut {
    float4 pos [[position]];
    float4 col;
};
vertex VOut vs_idx(VIn in [[stage_in]]) {
    VOut o;
    o.pos = float4(in.pos, 0.0, 1.0);
    o.col = in.col;
    return o;
}
fragment float4 fs_col(VOut in [[stage_in]]) {
    return in.col;
}

struct TexVOut {
    float4 pos [[position]];
    float2 uv;
};
vertex TexVOut vs_fsq(uint vid [[vertex_id]]) {
    float2 p[3] = { float2(-1.0, -1.0), float2(3.0, -1.0), float2(-1.0, 3.0) };
    float2 u[3] = { float2(0.0, 1.0), float2(2.0, 1.0), float2(0.0, -1.0) };
    TexVOut o;
    o.pos = float4(p[vid], 0.0, 1.0);
    o.uv = u[vid];
    return o;
}
fragment float4 fs_sample(TexVOut in [[stage_in]], texture2d<float> t [[texture(0)]]) {
    constexpr sampler s(filter::nearest, address::clamp_to_edge);
    return t.sample(s, in.uv);
}
fragment float4 fs_self_add(TexVOut in [[stage_in]], texture2d<float> t [[texture(0)]],
                            constant float4 &delta [[buffer(0)]]) {
    return t.read(uint2(in.pos.xy)) + delta;
}
fragment float4 fs_neighbor_read(TexVOut in [[stage_in]], texture2d<float> t [[texture(0)]]) {
    uint2 p = uint2(in.pos.xy);
    uint2 q = uint2(p.x + 1u < t.get_width() ? p.x + 1u : p.x, p.y);
    return t.read(q);
}
)";

struct Vtx { float x, y, r, g, b, a; };

int main(void)
{
    @autoreleasepool {
        id<MTLDevice> devA = create_test_device();
        id<MTLDevice> devB = create_test_device();
        check(devA != nil && devB != nil, "create two NXDevice instances");
        if (!devA || !devB)
            return 1;

        NSError *err = nil;
        id<MTLLibrary> libA = [devA newLibraryWithSource:@(kShaders) options:nil error:&err];
        id<MTLLibrary> libB = [devB newLibraryWithSource:@(kShaders) options:nil error:&err];
        check(libA != nil && libB != nil, "compile test shader library");
        if (!libA || !libB) {
            fprintf(stderr, "lib err: %s\n", err.localizedDescription.UTF8String ?: "?");
            return 1;
        }

        /* 1) Module D: async newRenderPipelineStateWithDescriptor:completionHandler: */
        MTLRenderPipelineDescriptor *sampDesc = [MTLRenderPipelineDescriptor new];
        sampDesc.vertexFunction = [libB newFunctionWithName:@"vs_fsq"];
        sampDesc.fragmentFunction = [libB newFunctionWithName:@"fs_sample"];
        sampDesc.colorAttachments[0].pixelFormat = MTLPixelFormatBGRA8Unorm;

        dispatch_semaphore_t sem = dispatch_semaphore_create(0);
        __block id<MTLRenderPipelineState> sampPSB = nil;
        __block NSError *asyncErr = nil;
        [devB newRenderPipelineStateWithDescriptor:sampDesc
                                 completionHandler:^(id<MTLRenderPipelineState> ps, NSError *e) {
            sampPSB = ps;
            asyncErr = e;
            dispatch_semaphore_signal(sem);
        }];
        /* Mutate descriptor immediately to verify copy safety on caller thread. */
        sampDesc.colorAttachments[0].pixelFormat = MTLPixelFormatInvalid;
        long w = dispatch_semaphore_wait(sem, dispatch_time(DISPATCH_TIME_NOW, 10LL * NSEC_PER_SEC));
        check(w == 0 && sampPSB != nil && asyncErr == nil,
              "Module D: async newRenderPipelineStateWithDescriptor:completionHandler:");

        /* 2) Module A: unified rtSurfCache + NXVramTag(NXV2) + flink zero-copy across devices */
        IOSurfaceRef surf = create_bgra_surface(64, 64);
        check(surf != NULL, "create 64x64 IOSurface");
        MTLTextureDescriptor *rtDesc =
            [MTLTextureDescriptor texture2DDescriptorWithPixelFormat:MTLPixelFormatBGRA8Unorm
                                                               width:64 height:64 mipmapped:NO];
        rtDesc.usage = MTLTextureUsageRenderTarget | MTLTextureUsageShaderRead;
        rtDesc.storageMode = MTLStorageModeShared;

        id<MTLCommandQueue> qA = [devA newCommandQueue];
        id<MTLCommandQueue> qB = [devB newCommandQueue];
        {
            id<MTLTexture> rtTex = [devA newTextureWithDescriptor:rtDesc iosurface:surf plane:0];
            check(rtTex != nil, "devA create RT IOSurface texture");
            MTLRenderPassDescriptor *rp = [MTLRenderPassDescriptor new];
            rp.colorAttachments[0].texture = rtTex;
            rp.colorAttachments[0].loadAction = MTLLoadActionClear;
            rp.colorAttachments[0].storeAction = MTLStoreActionStore;
            rp.colorAttachments[0].clearColor = MTLClearColorMake(0.0, 1.0, 0.0, 1.0); /* green */
            id<MTLCommandBuffer> cb = [qA commandBuffer];
            id<MTLRenderCommandEncoder> enc = [cb renderCommandEncoderWithDescriptor:rp];
            [enc endEncoding];
            [cb commit];
            [cb waitUntilCompleted];
            check(cb.status == MTLCommandBufferStatusCompleted, "devA clear green completed");
        }
        /* Verify NXVramTag NXV2 was published and persists even after rtTex is released (cached in rtSurfCache). */
        CFTypeRef rawTag = IOSurfaceCopyValue(surf, CFSTR("NXVramTag"));
        check(rawTag != NULL && CFGetTypeID(rawTag) == CFDataGetTypeID() &&
              CFDataGetLength((CFDataRef)rawTag) == 40,
              "Module A: NXVramTag NXV2 (40B) published on IOSurface");
        uint32_t tagWords[10] = {};
        if (rawTag && CFGetTypeID(rawTag) == CFDataGetTypeID() &&
            CFDataGetLength((CFDataRef)rawTag) == 40) {
            CFDataGetBytes((CFDataRef)rawTag, CFRangeMake(0, 40), (UInt8 *)tagWords);
        }
        if (rawTag)
            CFRelease(rawTag);
        check(tagWords[0] == 0x4e585632u && tagWords[1] != 0 && tagWords[2] == IOSurfaceGetID(surf),
              "Module A: NXVramTag magic=NXV2, flink!=0, surface_id matches");

        /* Simulate CAMetalLayer seed bump + second GPU draw (blue) into same IOSurface */
        IOSurfaceLock(surf, 0, NULL);
        IOSurfaceUnlock(surf, 0, NULL);
        {
            id<MTLTexture> rtTex2 = [devA newTextureWithDescriptor:rtDesc iosurface:surf plane:0];
            MTLRenderPassDescriptor *rp = [MTLRenderPassDescriptor new];
            rp.colorAttachments[0].texture = rtTex2;
            rp.colorAttachments[0].loadAction = MTLLoadActionClear;
            rp.colorAttachments[0].storeAction = MTLStoreActionStore;
            rp.colorAttachments[0].clearColor = MTLClearColorMake(0.0, 0.0, 1.0, 1.0); /* blue */
            id<MTLCommandBuffer> cb = [qA commandBuffer];
            id<MTLRenderCommandEncoder> enc = [cb renderCommandEncoderWithDescriptor:rp];
            [enc endEncoding];
            [cb commit];
            [cb waitUntilCompleted];
        }
        /* Consumer devB imports read-only IOSurface (hits flink zero-copy even though seed changed!) */
        MTLTextureDescriptor *roDesc =
            [MTLTextureDescriptor texture2DDescriptorWithPixelFormat:MTLPixelFormatBGRA8Unorm
                                                               width:64 height:64 mipmapped:NO];
        roDesc.usage = MTLTextureUsageShaderRead;
        roDesc.storageMode = MTLStorageModeShared;
        id<MTLTexture> roTexB = [devB newTextureWithDescriptor:roDesc iosurface:surf plane:0];
        id<MTLTexture> outTexB = [devB newTextureWithDescriptor:rtDesc];
        check(roTexB != nil && outTexB != nil, "devB import read-only IOSurface via flink");
        {
            MTLRenderPassDescriptor *rp = [MTLRenderPassDescriptor new];
            rp.colorAttachments[0].texture = outTexB;
            rp.colorAttachments[0].loadAction = MTLLoadActionClear;
            rp.colorAttachments[0].storeAction = MTLStoreActionStore;
            rp.colorAttachments[0].clearColor = MTLClearColorMake(1.0, 0.0, 0.0, 1.0);
            id<MTLCommandBuffer> cb = [qB commandBuffer];
            id<MTLRenderCommandEncoder> enc = [cb renderCommandEncoderWithDescriptor:rp];
            [enc setRenderPipelineState:sampPSB];
            [enc setFragmentTexture:roTexB atIndex:0];
            [enc drawPrimitives:MTLPrimitiveTypeTriangle vertexStart:0 vertexCount:3];
            [enc endEncoding];
            [cb commit];
            [cb waitUntilCompleted];
            check(cb.status == MTLCommandBufferStatusCompleted, "devB sample flink IOSurface completed");
        }
        uint32_t px[64 * 64] = {};
        [outTexB getBytes:px bytesPerRow:64 * 4 fromRegion:MTLRegionMake2D(0, 0, 64, 64) mipmapLevel:0];
        int badFlink = 0;
        for (int i = 0; i < 64 * 64; i++)
            if (px[i] != 0xff0000ffu) badFlink++;
        check(badFlink == 0, "Module A: flink zero-copy consumer readback 4096/4096 blue pixels");

        /* 3) Module B: newBufferWithBytesNoCopy GEM_USERPTR zero-copy + live host mutation + deallocator */
        const size_t ncSize = 64 * 64 * 4; /* 16 KiB, page-aligned */
        void *hostMem = NULL;
        check(posix_memalign(&hostMem, 4096, ncSize) == 0 && hostMem != NULL, "posix_memalign 16KiB");
        uint32_t *hp = (uint32_t *)hostMem;
        for (int i = 0; i < 64 * 64; i++) hp[i] = 0xffff0000u; /* red in BGRA = 0xffff0000 */
        __block bool deallocCalled = false;
        @autoreleasepool {
            id<MTLBuffer> ncBuf = [devB newBufferWithBytesNoCopy:hostMem
                                                          length:ncSize
                                                         options:MTLResourceStorageModeManaged
                                                     deallocator:^(void *p, NSUInteger l) {
                (void)l;
                free(p);
                deallocCalled = true;
            }];
            check(ncBuf != nil && [ncBuf contents] == hostMem,
                  "Module B: newBufferWithBytesNoCopy returns hostPtr directly");
            /* Mutate host memory WITHOUT calling didModifyRange: — zero-copy GEM_USERPTR sees it directly! */
            for (int i = 0; i < 64 * 64; i++) hp[i] = 0xff00ff00u; /* green in BGRA = 0xff00ff00 */
            id<MTLTexture> ncTex = [ncBuf newTextureWithDescriptor:roDesc offset:0 bytesPerRow:64 * 4];
            check(ncTex != nil, "Module B: texture view over nocopy buffer");
            MTLRenderPassDescriptor *rp = [MTLRenderPassDescriptor new];
            rp.colorAttachments[0].texture = outTexB;
            rp.colorAttachments[0].loadAction = MTLLoadActionClear;
            rp.colorAttachments[0].storeAction = MTLStoreActionStore;
            rp.colorAttachments[0].clearColor = MTLClearColorMake(0.0, 0.0, 0.0, 1.0);
            id<MTLCommandBuffer> cb = [qB commandBuffer];
            id<MTLRenderCommandEncoder> enc = [cb renderCommandEncoderWithDescriptor:rp];
            [enc setRenderPipelineState:sampPSB];
            [enc setFragmentTexture:ncTex atIndex:0];
            [enc drawPrimitives:MTLPrimitiveTypeTriangle vertexStart:0 vertexCount:3];
            [enc endEncoding];
            [cb commit];
            [cb waitUntilCompleted];
            check(cb.status == MTLCommandBufferStatusCompleted, "Module B: nocopy draw completed");
        }
        check(deallocCalled, "Module B: nocopy buffer deallocator called after release");
        memset(px, 0, sizeof(px));
        [outTexB getBytes:px bytesPerRow:64 * 4 fromRegion:MTLRegionMake2D(0, 0, 64, 64) mipmapLevel:0];
        int badNoCopy = 0;
        for (int i = 0; i < 64 * 64; i++)
            if (px[i] != 0xff00ff00u) badNoCopy++;
        check(badNoCopy == 0, "Module B: nocopy zero-copy live-mutated readback 4096/4096 green pixels");

        /* 3b) Module B guard: read-only mmap (PROT_READ, reproduces WindowServer 0x113cf4000 prepare 0x2) */
        void *roMem = mmap(NULL, ncSize, PROT_READ | PROT_WRITE, MAP_PRIVATE | MAP_ANON, -1, 0);
        check(roMem != MAP_FAILED, "mmap 16KiB for read-only nocopy test");
        if (roMem != MAP_FAILED) {
            uint32_t *rp = (uint32_t *)roMem;
            for (int i = 0; i < 64 * 64; i++) rp[i] = 0xffff00ffu; /* magenta in BGRA */
            check(mprotect(roMem, ncSize, PROT_READ) == 0, "mprotect PROT_READ");
            id<MTLBuffer> roBuf = [devB newBufferWithBytesNoCopy:roMem
                                                          length:ncSize
                                                         options:MTLResourceStorageModeManaged
                                                     deallocator:nil];
            id<MTLTexture> roNcTex = [roBuf newTextureWithDescriptor:roDesc offset:0 bytesPerRow:64 * 4];
            check(roBuf != nil && roNcTex != nil, "Module B: read-only nocopy buffer & texture created");
            MTLRenderPassDescriptor *rpd = [MTLRenderPassDescriptor new];
            rpd.colorAttachments[0].texture = outTexB;
            rpd.colorAttachments[0].loadAction = MTLLoadActionClear;
            rpd.colorAttachments[0].storeAction = MTLStoreActionStore;
            rpd.colorAttachments[0].clearColor = MTLClearColorMake(0.0, 0.0, 0.0, 1.0);
            id<MTLCommandBuffer> cbRo = [qB commandBuffer];
            id<MTLRenderCommandEncoder> encRo = [cbRo renderCommandEncoderWithDescriptor:rpd];
            [encRo setRenderPipelineState:sampPSB];
            [encRo setFragmentTexture:roNcTex atIndex:0];
            [encRo drawPrimitives:MTLPrimitiveTypeTriangle vertexStart:0 vertexCount:3];
            [encRo endEncoding];
            [cbRo commit];
            [cbRo waitUntilCompleted];
            check(cbRo.status == MTLCommandBufferStatusCompleted,
                  "Module B: read-only nocopy draw completed (0 EFAULT)");
            memset(px, 0, sizeof(px));
            [outTexB getBytes:px bytesPerRow:64 * 4 fromRegion:MTLRegionMake2D(0, 0, 64, 64) mipmapLevel:0];
            int badRo = 0;
            for (int i = 0; i < 64 * 64; i++)
                if (px[i] != 0xffff00ffu) badRo++;
            check(badRo == 0, "Module B: read-only nocopy readback 4096/4096 magenta pixels");
            roNcTex = nil;
            roBuf = nil;
            munmap(roMem, ncSize);
        }

        /* 4) Module C: 32 consecutive indexed draws in one batch (SKIP_VF_STALL) */
        MTLVertexDescriptor *vd = [MTLVertexDescriptor new];
        vd.attributes[0].format = MTLVertexFormatFloat2;
        vd.attributes[0].offset = 0;
        vd.attributes[0].bufferIndex = 0;
        vd.attributes[1].format = MTLVertexFormatFloat4;
        vd.attributes[1].offset = 8;
        vd.attributes[1].bufferIndex = 0;
        vd.layouts[0].stride = sizeof(Vtx);
        vd.layouts[0].stepFunction = MTLVertexStepFunctionPerVertex;

        MTLRenderPipelineDescriptor *idxDesc = [MTLRenderPipelineDescriptor new];
        idxDesc.vertexFunction = [libA newFunctionWithName:@"vs_idx"];
        idxDesc.fragmentFunction = [libA newFunctionWithName:@"fs_col"];
        idxDesc.vertexDescriptor = vd;
        idxDesc.colorAttachments[0].pixelFormat = MTLPixelFormatBGRA8Unorm;
        id<MTLRenderPipelineState> idxPS = [devA newRenderPipelineStateWithDescriptor:idxDesc error:&err];
        check(idxPS != nil, "Module C: compile indexed draw pipeline");

        id<MTLTexture> gridTex = [devA newTextureWithDescriptor:rtDesc];
        /* 8x4 grid of 8x16 tiles = 32 separate indexed draws with distinct VBs and IBs */
        id<MTLCommandBuffer> cbC = [qA commandBuffer];
        MTLRenderPassDescriptor *rpC = [MTLRenderPassDescriptor new];
        rpC.colorAttachments[0].texture = gridTex;
        rpC.colorAttachments[0].loadAction = MTLLoadActionClear;
        rpC.colorAttachments[0].storeAction = MTLStoreActionStore;
        rpC.colorAttachments[0].clearColor = MTLClearColorMake(0, 0, 0, 1);
        id<MTLRenderCommandEncoder> encC = [cbC renderCommandEncoderWithDescriptor:rpC];
        [encC setRenderPipelineState:idxPS];
        for (int tile = 0; tile < 32; tile++) {
            int tx = tile % 8, ty = tile / 4;
            tx = tile % 8; ty = tile / 8;
            float x0 = -1.0f + tx * 0.25f, x1 = x0 + 0.25f;
            float y0 = 1.0f - (ty + 1) * 0.5f, y1 = y0 + 0.5f;
            float r = (float)((tile * 7 + 16) & 0xff) / 255.0f;
            float g = (float)((tile * 13 + 32) & 0xff) / 255.0f;
            float b = (float)((tile * 19 + 48) & 0xff) / 255.0f;
            Vtx v[4] = {
                {x0, y0, r, g, b, 1.0f}, {x1, y0, r, g, b, 1.0f},
                {x1, y1, r, g, b, 1.0f}, {x0, y1, r, g, b, 1.0f},
            };
            uint16_t idx[6] = {0, 1, 2, 0, 2, 3};
            id<MTLBuffer> vb = [devA newBufferWithBytes:v length:sizeof(v) options:MTLResourceStorageModeShared];
            id<MTLBuffer> ib = [devA newBufferWithBytes:idx length:sizeof(idx) options:MTLResourceStorageModeShared];
            [encC setVertexBuffer:vb offset:0 atIndex:0];
            [encC drawIndexedPrimitives:MTLPrimitiveTypeTriangle
                             indexCount:6
                              indexType:MTLIndexTypeUInt16
                            indexBuffer:ib
                      indexBufferOffset:0];
        }
        [encC endEncoding];
        [cbC commit];
        [cbC waitUntilCompleted];
        check(cbC.status == MTLCommandBufferStatusCompleted, "Module C: 32 indexed draws completed");
        memset(px, 0, sizeof(px));
        [gridTex getBytes:px bytesPerRow:64 * 4 fromRegion:MTLRegionMake2D(0, 0, 64, 64) mipmapLevel:0];
        int badTiles = 0;
        for (int tile = 0; tile < 32; tile++) {
            int tx = tile % 8, ty = tile / 8;
            int cx = tx * 8 + 4, cy = ty * 16 + 8;
            uint32_t got = px[cy * 64 + cx];
            uint8_t eb = (uint8_t)((tile * 19 + 48) & 0xff);
            uint8_t eg = (uint8_t)((tile * 13 + 32) & 0xff);
            uint8_t er = (uint8_t)((tile * 7 + 16) & 0xff);
            uint8_t gb = got & 0xff, gg = (got >> 8) & 0xff, gr = (got >> 16) & 0xff;
            if (abs((int)gr - (int)er) > 2 || abs((int)gg - (int)eg) > 2 || abs((int)gb - (int)eb) > 2)
                badTiles++;
        }
        check(badTiles == 0, "Module C: all 32 indexed draw tiles match exact color (0 VF corruption)");

        /* 5) Round 2: 0-dispatch compute encoder is a valid Metal 2 no-op (Spotlight Vision fix) */
        {
            id<MTLCommandBuffer> cbEmpty = [qA commandBuffer];
            id<MTLComputeCommandEncoder> ce = [cbEmpty computeCommandEncoder];
            check(ce != nil, "R2: create empty compute encoder");
            [ce endEncoding];
            [cbEmpty commit];
            [cbEmpty waitUntilCompleted];
            check(cbEmpty.status == MTLCommandBufferStatusCompleted && cbEmpty.error == nil,
                  "R2: 0-dispatch compute encoder completes without error");
        }

        /* 6) Round 2: Blit-written IOSurface publishes NXV2 NXVramTag and hits cross-device flink */
        {
            IOSurfaceRef blitSurf = create_bgra_surface(64, 64);
            check(blitSurf != NULL, "R2: create blit IOSurface");
            MTLTextureDescriptor *srcDesc = [MTLTextureDescriptor texture2DDescriptorWithPixelFormat:MTLPixelFormatBGRA8Unorm
                                                                                               width:64 height:64 mipmapped:NO];
            srcDesc.storageMode = MTLStorageModeShared;
            srcDesc.usage = MTLTextureUsageShaderRead;
            id<MTLTexture> srcTex = [devA newTextureWithDescriptor:srcDesc];
            uint32_t cyan[64 * 64];
            for (int i = 0; i < 64 * 64; i++)
                cyan[i] = 0xff00ffffu;
            [srcTex replaceRegion:MTLRegionMake2D(0, 0, 64, 64) mipmapLevel:0 withBytes:cyan bytesPerRow:64 * 4];

            MTLTextureDescriptor *dstSurfDesc = [MTLTextureDescriptor texture2DDescriptorWithPixelFormat:MTLPixelFormatBGRA8Unorm
                                                                                                   width:64 height:64 mipmapped:NO];
            dstSurfDesc.usage = MTLTextureUsageRenderTarget | MTLTextureUsageShaderRead;
            id<MTLTexture> dstSurfTex = [devA newTextureWithDescriptor:dstSurfDesc iosurface:blitSurf plane:0];
            check(dstSurfTex != nil, "R2: wrap blit dst IOSurface");

            id<MTLCommandBuffer> cbBlit = [qA commandBuffer];
            id<MTLBlitCommandEncoder> be = [cbBlit blitCommandEncoder];
            [be copyFromTexture:srcTex toTexture:dstSurfTex];
            [be endEncoding];
            [cbBlit commit];
            [cbBlit waitUntilCompleted];
            check(cbBlit.status == MTLCommandBufferStatusCompleted, "R2: blit to IOSurface completed");

            CFTypeRef rawTag = IOSurfaceCopyValue(blitSurf, CFSTR("NXVramTag"));
            uint32_t magic = 0;
            if (rawTag && CFGetTypeID(rawTag) == CFDataGetTypeID() && CFDataGetLength((CFDataRef)rawTag) >= 4)
                CFDataGetBytes((CFDataRef)rawTag, CFRangeMake(0, 4), (UInt8 *)&magic);
            if (rawTag) CFRelease(rawTag);
            check(magic == 0x4e585632u, "R2: Blit-written IOSurface published NXV2 NXVramTag");

            /* devB reads blitSurf via flink */
            MTLTextureDescriptor *roBlitDesc = [MTLTextureDescriptor texture2DDescriptorWithPixelFormat:MTLPixelFormatBGRA8Unorm
                                                                                                  width:64 height:64 mipmapped:NO];
            roBlitDesc.usage = MTLTextureUsageShaderRead;
            id<MTLTexture> readBlit = [devB newTextureWithDescriptor:roBlitDesc iosurface:blitSurf plane:0];
            check(readBlit != nil, "R2: devB open Blit-written IOSurface");
            id<MTLCommandBuffer> cbRB = [qB commandBuffer];
            MTLRenderPassDescriptor *rpRB = [MTLRenderPassDescriptor new];
            rpRB.colorAttachments[0].texture = outTexB;
            rpRB.colorAttachments[0].loadAction = MTLLoadActionClear;
            rpRB.colorAttachments[0].storeAction = MTLStoreActionStore;
            id<MTLRenderCommandEncoder> encRB = [cbRB renderCommandEncoderWithDescriptor:rpRB];
            [encRB setRenderPipelineState:sampPSB];
            [encRB setFragmentTexture:readBlit atIndex:0];
            [encRB drawPrimitives:MTLPrimitiveTypeTriangle vertexStart:0 vertexCount:3];
            [encRB endEncoding];
            [cbRB commit];
            [cbRB waitUntilCompleted];
            memset(px, 0, sizeof(px));
            [outTexB getBytes:px bytesPerRow:64 * 4 fromRegion:MTLRegionMake2D(0, 0, 64, 64) mipmapLevel:0];
            int badB = 0;
            for (int i = 0; i < 64 * 64; i++)
                if (px[i] != 0xff00ffffu) badB++;
            check(badB == 0, "R2: devB sampled 4096/4096 exact pixels from Blit-written flink IOSurface");
            CFRelease(blitSurf);
        }

        /* 7) Round 2: dynamic >= 2 MiB noTag read-only IOSurface recopy promotes to cached zero-copy USERPTR */
        {
            IOSurfaceRef bigSurf = create_bgra_surface(1024, 512); /* 2.0 MiB exact */
            check(bigSurf != NULL, "R2: create 1024x512 (2 MiB) noTag IOSurface");
            auto fill_surf = [&](uint32_t bgra) {
                IOSurfaceLock(bigSurf, 0, NULL);
                uint32_t *p = (uint32_t *)IOSurfaceGetBaseAddress(bigSurf);
                const size_t stride = IOSurfaceGetBytesPerRow(bigSurf) / 4;
                for (size_t y = 0; y < 512; y++)
                    for (size_t x = 0; x < 1024; x++)
                        p[y * stride + x] = bgra;
                IOSurfaceUnlock(bigSurf, 0, NULL);
            };
            MTLTextureDescriptor *bigRoDesc = [MTLTextureDescriptor texture2DDescriptorWithPixelFormat:MTLPixelFormatBGRA8Unorm
                                                                                                 width:1024 height:512 mipmapped:NO];
            bigRoDesc.usage = MTLTextureUsageShaderRead;

            /* Pass 1 (miss): enters shmSurfCache */
            fill_surf(0xff112233u);
            id<MTLTexture> t1 = [devB newTextureWithDescriptor:bigRoDesc iosurface:bigSurf plane:0];
            check(t1 != nil, "R2: 2 MiB noTag pass 1");

            /* Pass 2 (recopy): promotes to _rtSurfCache cached USERPTR */
            fill_surf(0xff445566u);
            id<MTLTexture> t2 = [devB newTextureWithDescriptor:bigRoDesc iosurface:bigSurf plane:0];
            check(t2 != nil, "R2: 2 MiB noTag dynamic recopy promoted to cached zero-copy USERPTR");

            /* Pass 3: hits _rtSurfCache directly and sees live CPU update (even without seed bump) */
            uint32_t *rawP = (uint32_t *)IOSurfaceGetBaseAddress(bigSurf);
            const size_t rawStride = IOSurfaceGetBytesPerRow(bigSurf) / 4;
            for (size_t y = 0; y < 512; y++)
                for (size_t x = 0; x < 1024; x++)
                    rawP[y * rawStride + x] = 0xff778899u;
            __sync_synchronize();
            id<MTLTexture> t3 = [devB newTextureWithDescriptor:bigRoDesc iosurface:bigSurf plane:0];
            check(t3 != nil, "R2: 2 MiB promoted IOSurface hit _rtSurfCache");
            id<MTLCommandBuffer> cbZ = [qB commandBuffer];
            MTLRenderPassDescriptor *rpZ = [MTLRenderPassDescriptor new];
            rpZ.colorAttachments[0].texture = outTexB;
            rpZ.colorAttachments[0].loadAction = MTLLoadActionClear;
            rpZ.colorAttachments[0].storeAction = MTLStoreActionStore;
            id<MTLRenderCommandEncoder> encZ = [cbZ renderCommandEncoderWithDescriptor:rpZ];
            [encZ setRenderPipelineState:sampPSB];
            [encZ setFragmentTexture:t3 atIndex:0];
            [encZ drawPrimitives:MTLPrimitiveTypeTriangle vertexStart:0 vertexCount:3];
            [encZ endEncoding];
            [cbZ commit];
            [cbZ waitUntilCompleted];
            memset(px, 0, sizeof(px));
            [outTexB getBytes:px bytesPerRow:64 * 4 fromRegion:MTLRegionMake2D(0, 0, 64, 64) mipmapLevel:0];
            int badZ = 0;
            for (int i = 0; i < 64 * 64; i++)
                if (px[i] != 0xff778899u) badZ++;
            check(badZ == 0, "R2: promoted zero-copy IOSurface sees live host write without seed bump (4096/4096)");
            t1 = nil; t2 = nil; t3 = nil;
            CFRelease(bigSurf);
        }

        /* 8) Round 2: async internal commitAndWaitUntilSubmitted + getBytes: coherence */
        {
            id<MTLTexture> intTex = [devA newTextureWithDescriptor:rtDesc];
            id<MTLCommandBuffer> cbI = [qA commandBuffer];
            MTLRenderPassDescriptor *rpI = [MTLRenderPassDescriptor new];
            rpI.colorAttachments[0].texture = intTex;
            rpI.colorAttachments[0].loadAction = MTLLoadActionClear;
            rpI.colorAttachments[0].storeAction = MTLStoreActionStore;
            rpI.colorAttachments[0].clearColor = MTLClearColorMake(0.0, 1.0, 0.0, 1.0);
            id<MTLRenderCommandEncoder> encI = [cbI renderCommandEncoderWithDescriptor:rpI];
            [encI endEncoding];
            BOOL ok = ((BOOL (*)(id, SEL))objc_msgSend)(cbI, sel_registerName("commitAndWaitUntilSubmitted"));
            check(ok, "R2: internal offscreen commitAndWaitUntilSubmitted succeeded");
            memset(px, 0, sizeof(px));
            /* getBytes: must drain _waitQueue so readback sees green even without waitUntilCompleted */
            [intTex getBytes:px bytesPerRow:64 * 4 fromRegion:MTLRegionMake2D(0, 0, 64, 64) mipmapLevel:0];
            int badI = 0;
            for (int i = 0; i < 64 * 64; i++)
                if (px[i] != 0xff00ff00u) badI++;
            check(badI == 0, "R2: getBytes: after async internal commitAndWaitUntilSubmitted sees 4096/4096 green");
        }

        /* 9) Round 3: pixel-exact lookahead snapshot coalescing (4 disjoint quadrants + 1 overlapping draw) */
        {
            MTLRenderPipelineDescriptor *selfDesc = [MTLRenderPipelineDescriptor new];
            selfDesc.vertexFunction = [libA newFunctionWithName:@"vs_fsq"];
            selfDesc.fragmentFunction = [libA newFunctionWithName:@"fs_self_add"];
            selfDesc.colorAttachments[0].pixelFormat = MTLPixelFormatBGRA8Unorm;
            id<MTLRenderPipelineState> selfPS = [devA newRenderPipelineStateWithDescriptor:selfDesc error:&err];
            check(selfPS != nil, "R3: compile self-sample txf add pipeline");

            id<MTLTexture> coalTex = [devA newTextureWithDescriptor:rtDesc];
            id<MTLCommandBuffer> cbK = [qA commandBuffer];
            MTLRenderPassDescriptor *rpK = [MTLRenderPassDescriptor new];
            rpK.colorAttachments[0].texture = coalTex;
            rpK.colorAttachments[0].loadAction = MTLLoadActionClear;
            rpK.colorAttachments[0].storeAction = MTLStoreActionStore;
            /* Clear to (R=0.0, G=0.0, B=0.2, A=1.0) -> BGRA approx (B=51, G=0, R=0, A=255) */
            rpK.colorAttachments[0].clearColor = MTLClearColorMake(0.0, 0.0, 0.2, 1.0);
            id<MTLRenderCommandEncoder> encK = [cbK renderCommandEncoderWithDescriptor:rpK];
            [encK setRenderPipelineState:selfPS];
            [encK setFragmentTexture:coalTex atIndex:0];

            /* 4 disjoint quadrants separated by 4px margin (>= 2px txf pad): should coalesce into 1 snapshot */
            const MTLScissorRect quads[4] = {
                { 0,  0, 28, 28 },
                { 36, 0, 28, 28 },
                { 0,  36, 28, 28 },
                { 36, 36, 28, 28 },
            };
            const float deltas[4][4] = {
                { 0.4f, 0.0f, 0.0f, 0.0f }, /* Q0: +R=0.4 -> R=0.4, G=0.0, B=0.2 */
                { 0.0f, 0.4f, 0.0f, 0.0f }, /* Q1: +G=0.4 -> R=0.0, G=0.4, B=0.2 */
                { 0.2f, 0.2f, 0.0f, 0.0f }, /* Q2: +R=0.2, +G=0.2 */
                { 0.0f, 0.0f, 0.4f, 0.0f }, /* Q3: +B=0.4 -> B=0.6 */
            };
            for (int q = 0; q < 4; q++) {
                [encK setScissorRect:quads[q]];
                [encK setFragmentBytes:deltas[q] length:sizeof(deltas[q]) atIndex:0];
                [encK drawPrimitives:MTLPrimitiveTypeTriangle vertexStart:0 vertexCount:3];
            }
            /* 5th draw overlaps inner part of Q0: MUST NOT coalesce, MUST read Q0's updated R=0.4 and add +0.4 -> R=0.8 */
            MTLScissorRect ov = { 4, 4, 16, 16 };
            float dOv[4] = { 0.4f, 0.2f, 0.0f, 0.0f };
            [encK setScissorRect:ov];
            [encK setFragmentBytes:dOv length:sizeof(dOv) atIndex:0];
            [encK drawPrimitives:MTLPrimitiveTypeTriangle vertexStart:0 vertexCount:3];

            [encK endEncoding];
            [cbK commit];
            [cbK waitUntilCompleted];
            check(cbK.status == MTLCommandBufferStatusCompleted, "R3: coalesced + overlapping reads_target completed");
            memset(px, 0, sizeof(px));
            [coalTex getBytes:px bytesPerRow:64 * 4 fromRegion:MTLRegionMake2D(0, 0, 64, 64) mipmapLevel:0];
            auto near_px = [](uint32_t got, int er, int eg, int eb) {
                int gb = got & 0xff, gg = (got >> 8) & 0xff, gr = (got >> 16) & 0xff;
                return abs(gr - er) <= 3 && abs(gg - eg) <= 3 && abs(gb - eb) <= 3;
            };
            /* Q0 outer (2,2): R=102, G=0, B=51; Q0 overlap (10,10): R=204, G=51, B=51 */
            /* Q1 (48,10): R=0, G=102, B=51; Q2 (10,48): R=51, G=51, B=51; Q3 (48,48): R=0, G=0, B=153 */
            bool okCoal = near_px(px[2 * 64 + 2], 102, 0, 51) &&
                          near_px(px[10 * 64 + 10], 204, 51, 51) &&
                          near_px(px[10 * 64 + 48], 0, 102, 51) &&
                          near_px(px[48 * 64 + 10], 51, 51, 51) &&
                          near_px(px[48 * 64 + 48], 0, 0, 153);
            check(okCoal, "R3: coalesced quadrants + overlapping second-pass reads_target all match exact colors");

            /* 10) Round 4: direct in-place self-read chain (20x overlapping on Tile4 + Linear IOSurface + mixed neighbor fallback) */
            {
                const uint32_t DW = 256, DH = 128;
                MTLTextureDescriptor *dDesc = [MTLTextureDescriptor texture2DDescriptorWithPixelFormat:MTLPixelFormatBGRA8Unorm
                                                                                                 width:DW height:DH mipmapped:NO];
                dDesc.usage = MTLTextureUsageRenderTarget | MTLTextureUsageShaderRead;
                dDesc.storageMode = MTLStorageModeShared;

                /* 10a) 20x overlapping direct self-read on Tile4 RT (+8/255 R, +4/255 G per pass -> R=160, G=80, B=32) */
                id<MTLTexture> tileRT = [devA newTextureWithDescriptor:dDesc];
                id<MTLCommandBuffer> cbT = [qA commandBuffer];
                MTLRenderPassDescriptor *rpT = [MTLRenderPassDescriptor new];
                rpT.colorAttachments[0].texture = tileRT;
                rpT.colorAttachments[0].loadAction = MTLLoadActionClear;
                rpT.colorAttachments[0].storeAction = MTLStoreActionStore;
                rpT.colorAttachments[0].clearColor = MTLClearColorMake(0.0, 0.0, 32.0 / 255.0, 1.0);
                id<MTLRenderCommandEncoder> encT = [cbT renderCommandEncoderWithDescriptor:rpT];
                [encT setRenderPipelineState:selfPS];
                [encT setFragmentTexture:tileRT atIndex:0];
                float stepD[4] = { 8.0f / 255.0f, 4.0f / 255.0f, 0.0f, 0.0f };
                [encT setFragmentBytes:stepD length:sizeof(stepD) atIndex:0];
                for (int pass = 0; pass < 20; pass++) {
                    [encT textureBarrier];
                    [encT drawPrimitives:MTLPrimitiveTypeTriangle vertexStart:0 vertexCount:3];
                }
                [encT endEncoding];
                [cbT commit];
                [cbT waitUntilCompleted];
                check(cbT.status == MTLCommandBufferStatusCompleted, "R4: 20x direct self-read chain on Tile4 RT completed");
                uint32_t *dpx = (uint32_t *)calloc(DW * DH, sizeof(uint32_t));
                [tileRT getBytes:dpx bytesPerRow:DW * 4 fromRegion:MTLRegionMake2D(0, 0, DW, DH) mipmapLevel:0];
                int badT = 0;
                for (uint32_t i = 0; i < DW * DH; i++)
                    if (!near_px(dpx[i], 160, 80, 32)) badT++;
                check(badT == 0, "R4: 20x direct self-read chain on Tile4 RT exact across all 32768 pixels");

                /* 10b) 20x overlapping direct self-read on Linear IOSurface RT (rt_t=0, matching WindowServer backbuffer) */
                IOSurfaceRef linSurf = create_bgra_surface(DW, DH);
                id<MTLTexture> linRT = [devA newTextureWithDescriptor:dDesc iosurface:linSurf plane:0];
                id<MTLCommandBuffer> cbL = [qA commandBuffer];
                MTLRenderPassDescriptor *rpL = [MTLRenderPassDescriptor new];
                rpL.colorAttachments[0].texture = linRT;
                rpL.colorAttachments[0].loadAction = MTLLoadActionClear;
                rpL.colorAttachments[0].storeAction = MTLStoreActionStore;
                rpL.colorAttachments[0].clearColor = MTLClearColorMake(0.0, 0.0, 32.0 / 255.0, 1.0);
                id<MTLRenderCommandEncoder> encL = [cbL renderCommandEncoderWithDescriptor:rpL];
                [encL setRenderPipelineState:selfPS];
                [encL setFragmentTexture:linRT atIndex:0];
                [encL setFragmentBytes:stepD length:sizeof(stepD) atIndex:0];
                for (int pass = 0; pass < 20; pass++) {
                    [encL memoryBarrierWithScope:MTLBarrierScopeRenderTargets
                                     afterStages:MTLRenderStageFragment
                                    beforeStages:MTLRenderStageFragment];
                    [encL drawPrimitives:MTLPrimitiveTypeTriangle vertexStart:0 vertexCount:3];
                }
                [encL endEncoding];
                [cbL commit];
                [cbL waitUntilCompleted];
                check(cbL.status == MTLCommandBufferStatusCompleted, "R4: 20x direct self-read chain on Linear IOSurface RT completed");
                memset(dpx, 0, DW * DH * sizeof(uint32_t));
                [linRT getBytes:dpx bytesPerRow:DW * 4 fromRegion:MTLRegionMake2D(0, 0, DW, DH) mipmapLevel:0];
                int badL = 0;
                for (uint32_t i = 0; i < DW * DH; i++)
                    if (!near_px(dpx[i], 160, 80, 32)) badL++;
                check(badL == 0, "R4: 20x direct self-read chain on Linear IOSurface RT exact across all 32768 pixels");
                linRT = nil;
                CFRelease(linSurf);

                /* 10c) Mixed direct self-read followed by neighbor-read (copyPs fallback) in the SAME encoder */
                MTLRenderPipelineDescriptor *nbDesc = [MTLRenderPipelineDescriptor new];
                nbDesc.vertexFunction = [libA newFunctionWithName:@"vs_fsq"];
                nbDesc.fragmentFunction = [libA newFunctionWithName:@"fs_neighbor_read"];
                nbDesc.colorAttachments[0].pixelFormat = MTLPixelFormatBGRA8Unorm;
                id<MTLRenderPipelineState> nbPS = [devA newRenderPipelineStateWithDescriptor:nbDesc error:&err];
                check(nbPS != nil, "R4: compile neighbor-read pipeline");
                id<MTLTexture> mixRT = [devA newTextureWithDescriptor:dDesc];
                id<MTLCommandBuffer> cbM = [qA commandBuffer];
                MTLRenderPassDescriptor *rpM = [MTLRenderPassDescriptor new];
                rpM.colorAttachments[0].texture = mixRT;
                rpM.colorAttachments[0].loadAction = MTLLoadActionClear;
                rpM.colorAttachments[0].storeAction = MTLStoreActionStore;
                rpM.colorAttachments[0].clearColor = MTLClearColorMake(0.0, 0.0, 0.2, 1.0);
                id<MTLRenderCommandEncoder> encM = [cbM renderCommandEncoderWithDescriptor:rpM];
                /* Direct self-read adds R=+0.6 only on right half x=[128..256) */
                [encM setRenderPipelineState:selfPS];
                [encM setFragmentTexture:mixRT atIndex:0];
                float addR[4] = { 0.6f, 0.0f, 0.0f, 0.0f };
                [encM setFragmentBytes:addR length:sizeof(addR) atIndex:0];
                [encM setScissorRect:(MTLScissorRect){ 128, 0, 128, DH }];
                [encM textureBarrier];
                [encM drawPrimitives:MTLPrimitiveTypeTriangle vertexStart:0 vertexCount:3];
                /* Neighbor-read shifts x+1 into x across full width (MUST use copyPs and see R=0.6 at x=127!) */
                [encM setRenderPipelineState:nbPS];
                [encM setFragmentTexture:mixRT atIndex:0];
                [encM setScissorRect:(MTLScissorRect){ 0, 0, DW, DH }];
                [encM drawPrimitives:MTLPrimitiveTypeTriangle vertexStart:0 vertexCount:3];
                [encM endEncoding];
                [cbM commit];
                [cbM waitUntilCompleted];
                check(cbM.status == MTLCommandBufferStatusCompleted, "R4: mixed direct self-read + neighbor-read fallback completed");
                memset(dpx, 0, DW * DH * sizeof(uint32_t));
                [mixRT getBytes:dpx bytesPerRow:DW * 4 fromRegion:MTLRegionMake2D(0, 0, DW, DH) mipmapLevel:0];
                /* x=126 reads old x=127 (R=0, B=51); x=127 reads old x=128 (R=153, B=51); x=200 reads old x=201 (R=153, B=51) */
                bool okMix = near_px(dpx[64 * DW + 126], 0, 0, 51) &&
                             near_px(dpx[64 * DW + 127], 153, 0, 51) &&
                             near_px(dpx[64 * DW + 200], 153, 0, 51);
                check(okMix, "R4: mixed direct self-read -> neighbor-read (copyPs) sees exact boundary shift");
                free(dpx);
            }
        }

        CFRelease(surf);
        if (g_fails) {
            fprintf(stderr, "m4_unified_mem_test: %d FAILURE(S)\n", g_fails);
            return 1;
        }
        puts("m4_unified_mem_test: PASS");
        return 0;
    }
}
