// SPDX-License-Identifier: BSD-2-Clause
// NativeXe M4 — standalone single-process probe for SecurityAgent crash root causes:
//   1. NXDevice.registryID must match NMXAccel's real IORegistryEntryID so
//      MTLCopyDeviceForRegistryID(dev.registryID) returns non-nil (otherwise
//      VFX+0x1652dc crashes with SIGSEGV at 0x18 in [ctx incrementUsageCount]).
//   2. NXTexture must implement setPurgeableState: returning MTLPurgeableStateNonVolatile
//      (otherwise NXProtocolStub returns 0 -> RenderBox precondition failure) and shift
//      storageMode in resourceOptions.
//   3. Instantiates AvatarKit's -[AVTView initWithFrame:options:] on the main thread
//      (exact call path of SecurityAgent / LoginUIKit) in a single isolated process.

#import <AppKit/AppKit.h>
#import <Foundation/Foundation.h>
#import <IOKit/IOKitLib.h>
#import <Metal/Metal.h>
#include <dlfcn.h>
#include <objc/message.h>
#include <objc/runtime.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

extern id<MTLDevice> MTLCopyDeviceForRegistryID(uint64_t registryID);

static uint64_t find_nmxaccel_regid(io_service_t *outSvc)
{
    io_service_t svc = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching(getenv("NX_TEST_SERVICE") ?: "NMXAccel"));
    if (!svc)
        return 0;
    uint64_t rid = 0;
    IORegistryEntryGetRegistryEntryID(svc, &rid);
    if (outSvc)
        *outSvc = svc;
    else
        IOObjectRelease(svc);
    return rid;
}

static id<MTLDevice> load_inproc_plugin(const char *path, io_service_t svc)
{
    void *h = dlopen(path, RTLD_NOW | RTLD_LOCAL);
    if (!h) {
        fprintf(stderr, "dlopen(%s) failed: %s\n", path, dlerror());
        return nil;
    }
    Class cls = objc_getClass("NXDevice");
    if (!cls) {
        fprintf(stderr, "NXDevice class not found in %s\n", path);
        return nil;
    }
    id<MTLDevice> dev = ((id (*)(id, SEL, mach_port_t))objc_msgSend)(
        [cls alloc], sel_registerName("initWithAcceleratorPort:"), svc);
    return dev;
}

int main(int argc, char **argv)
{
    @autoreleasepool {
        bool run_avt = true;
        bool use_system = false;
        for (int i = 1; i < argc; i++) {
            if (strcmp(argv[i], "--no-avt") == 0)
                run_avt = false;
            else if (strcmp(argv[i], "--system") == 0)
                use_system = true;
        }

        io_service_t svc = 0;
        uint64_t real_rid = find_nmxaccel_regid(&svc);
        if (!svc || !real_rid) {
            fprintf(stderr, "m4_avt_vfx_probe: NMXAccel service not found\n");
            return 1;
        }
        printf("NMXAccel real IORegistryEntryID = 0x%llx\n", (unsigned long long)real_rid);

        const char *plug = getenv("NX_TEST_PLUGIN");
        id<MTLDevice> dev = nil;
        if (use_system || !plug || strcmp(plug, "1") == 0) {
            dev = MTLCreateSystemDefaultDevice();
            printf("Using system MTLCreateSystemDefaultDevice(): %s\n",
                   dev ? dev.name.UTF8String : "(nil)");
        } else {
            dev = load_inproc_plugin(plug, svc);
            printf("Using in-process plugin %s: %s\n", plug,
                   dev ? dev.name.UTF8String : "(nil)");
        }
        IOObjectRelease(svc);

        if (!dev) {
            fprintf(stderr, "m4_avt_vfx_probe: failed to obtain MTLDevice\n");
            return 1;
        }

        int fails = 0;
        uint64_t dev_rid = dev.registryID;
        printf("dev.registryID = 0x%llx (expected 0x%llx) -> %s\n",
               (unsigned long long)dev_rid, (unsigned long long)real_rid,
               dev_rid == real_rid ? "OK" : "MISMATCH");
        if (dev_rid != real_rid)
            fails++;

        id<MTLDevice> looked = MTLCopyDeviceForRegistryID(dev_rid);
        printf("MTLCopyDeviceForRegistryID(0x%llx) = %p (%s) -> %s\n",
               (unsigned long long)dev_rid, (__bridge void *)looked,
               looked ? looked.name.UTF8String : "nil",
               looked != nil ? "OK" : "FAIL");
        if (!looked)
            fails++;

        MTLTextureDescriptor *td = [MTLTextureDescriptor texture2DDescriptorWithPixelFormat:MTLPixelFormatBGRA8Unorm
                                                                                      width:64
                                                                                     height:64
                                                                                  mipmapped:NO];
        td.storageMode = MTLStorageModePrivate;
        td.usage = MTLTextureUsageShaderRead | MTLTextureUsageRenderTarget;
        id<MTLTexture> tex = [dev newTextureWithDescriptor:td];
        if (!tex) {
            fprintf(stderr, "newTextureWithDescriptor failed\n");
            return 1;
        }
        MTLPurgeableState ps1 = [tex setPurgeableState:MTLPurgeableStateNonVolatile];
        MTLPurgeableState ps2 = [tex setPurgeableState:MTLPurgeableStateVolatile];
        MTLPurgeableState ps3 = [tex setPurgeableState:MTLPurgeableStateKeepCurrent];
        NSUInteger ro = [tex resourceOptions];
        MTLStorageMode sm_from_ro = (MTLStorageMode)((ro >> MTLResourceStorageModeShift) & 0xF);
        printf("NXTexture setPurgeableState: %lu / %lu / %lu (expected %lu), resourceOptions=0x%lx (sm=%lu) -> %s\n",
               (unsigned long)ps1, (unsigned long)ps2, (unsigned long)ps3,
               (unsigned long)MTLPurgeableStateNonVolatile,
               (unsigned long)ro, (unsigned long)sm_from_ro,
               (ps1 == MTLPurgeableStateNonVolatile &&
                ps2 == MTLPurgeableStateNonVolatile &&
                ps3 == MTLPurgeableStateNonVolatile &&
                sm_from_ro == MTLStorageModePrivate) ? "OK" : "FAIL");
        if (ps1 != MTLPurgeableStateNonVolatile ||
            ps2 != MTLPurgeableStateNonVolatile ||
            ps3 != MTLPurgeableStateNonVolatile ||
            sm_from_ro != MTLStorageModePrivate)
            fails++;

        if (run_avt) {
            [NSApplication sharedApplication];
            void *avt = dlopen("/System/Library/PrivateFrameworks/AvatarKit.framework/AvatarKit",
                               RTLD_NOW | RTLD_GLOBAL);
            if (!avt) {
                fprintf(stderr, "dlopen(AvatarKit) failed: %s\n", dlerror());
                return 1;
            }
            Class avtViewCls = objc_getClass("AVTView");
            if (!avtViewCls) {
                fprintf(stderr, "AVTView class not found\n");
                return 1;
            }
            /* Pass preferred device when testing in-process plugin; nil when testing system bundle. */
            NSDictionary *opts = use_system ? nil : @{ @"VFXPreferredDeviceKey": dev, @"SCNPreferredDeviceKey": dev };
            printf("Instantiating -[AVTView initWithFrame:options:] (opts=%s)...\n",
                   opts ? "preferredDevice" : "nil");
            fflush(stdout);
            id view = ((id (*)(id, SEL, NSRect, NSDictionary *))objc_msgSend)(
                [avtViewCls alloc],
                sel_registerName("initWithFrame:options:"),
                NSMakeRect(0, 0, 128, 128),
                opts);
            printf("AVTView = %p -> %s\n", (__bridge void *)view, view ? "OK" : "FAIL");
            if (!view)
                fails++;
            view = nil;
        }

        printf("m4_avt_vfx_probe: %s (fails=%d)\n", fails == 0 ? "PASS" : "FAIL", fails);
        return fails == 0 ? 0 : 1;
    }
}
