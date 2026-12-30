// SPDX-License-Identifier: BSD-2-Clause
// NativeXe — NXDevice / NXLibrary / NXFunction / NXComputePipelineState（M1 compute）。

#import "NXMetal.h"

#include "air_to_nir/air_to_nir_cabi.h"

#import <CommonCrypto/CommonDigest.h>
#import <IOKit/IOKitLib.h>
#import <os/log.h>
#include <objc/message.h>
#include <objc/runtime.h>

#include <algorithm>
#include <atomic>
#include <errno.h>
#include <fnmatch.h>
#include <mach/mach.h>
#include <mach/mach_vm.h>
#include <map>
#include <sys/mman.h>
#include <sys/sysctl.h>
#include <math.h>
#include <stdarg.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>
#include <unistd.h>
#include <vector>

int nx_log_enabled(void)
{
    static int cached = -1;
    if (cached < 0) {
        const char *v = getenv("NX_LOG");
        cached = (v && *v && strcmp(v, "0") != 0) ? 1 : 0;
    }
    return cached;
}

void nx_log_msg(const char *fmt, ...)
{
    if (!nx_log_enabled())
        return;
    va_list ap;
    va_start(ap, fmt);
    fprintf(stderr, "NativeXe: ");
    vfprintf(stderr, fmt, ap);
    fputc('\n', stderr);
    va_end(ap);
}

void nx_oslog_msg(const char *fmt, ...)
{
    char buf[512];
    va_list ap;
    va_start(ap, fmt);
    vsnprintf(buf, sizeof(buf), fmt, ap);
    va_end(ap);
    os_log(OS_LOG_DEFAULT, "NativeXe: %{public}s", buf);
}

id nx_fail(NSError **out, NSString *msg)
{
    nx_log_msg("error: %s", msg.UTF8String ?: "?");
    nx_oslog_msg("error: %s", msg.UTF8String ?: "?");
    if (out)
        *out = nx_make_error(msg);
    return nil;
}

static bool nx_accel_armed(void)
{
    int v = 0;
    size_t n = sizeof(v);
    if (sysctlbyname("debug.xegfx_stage", &v, &n, NULL, 0) == 0 && v >= 7)
        return true;
    v = 0;
    n = sizeof(v);
    if (sysctlbyname("debug.nvaccelfb", &v, &n, NULL, 0) == 0 && v != 0)
        return true;
    return false;
}

static bool nx_process_allowed(const char *me)
{
    /* 进程内加载测试插件时放行（NX_TEST_PLUGIN 由测试 harness 设置）。 */
    if (getenv("NX_TEST_PLUGIN"))
        return true;
    if (!me || !*me)
        return false;
    FILE *f = fopen("/Library/GPUBundles/nvmtl-allow.txt", "r");
    if (!f)
        f = fopen("/Library/Extensions/nvmtl-allow.txt", "r");
    if (!f) {
        nx_log_msg("allow-list unreadable: no device for %s", me);
        return false;
    }
    char line[256];
    bool allowed = false;
    const bool armed = nx_accel_armed();
    while (fgets(line, sizeof(line), f)) {
        char *nl = strpbrk(line, "\r\n");
        if (nl)
            *nl = '\0';
        char *p = line;
        while (*p == ' ' || *p == '\t')
            p++;
        if (!*p || *p == '#')
            continue;
        bool deny = false;
        if (*p == '-' || *p == '+') {
            deny = (*p == '-');
            p++;
            while (*p == ' ' || *p == '\t')
                p++;
        }
        bool armed_only = false;
        if (*p == '!') {
            armed_only = true;
            p++;
            while (*p == ' ' || *p == '\t')
                p++;
        }
        if (fnmatch(p, me, 0) != 0)
            continue;
        if (deny) {
            allowed = false;
            break;
        }
        if (armed_only && !armed) {
            nx_log_msg("'%s' is armed-only and accelerator is not armed: no device", me);
            allowed = false;
            break;
        }
        allowed = true;
        break;
    }
    fclose(f);
    if (!allowed) {
        nx_log_msg("not allow-listed: no device for %s", me);
        nx_oslog_msg("not allow-listed: no device for %s", me);
    } else {
        nx_oslog_msg("allow-listed: device for %s", me);
    }
    return allowed;
}

static nx_cmd_vertex_format nx_vertex_format(MTLVertexFormat f)
{
    switch (f) {
    case MTLVertexFormatFloat: return NX_VERTEX_FLOAT1;
    case MTLVertexFormatFloat2: return NX_VERTEX_FLOAT2;
    case MTLVertexFormatFloat3: return NX_VERTEX_FLOAT3;
    case MTLVertexFormatFloat4: return NX_VERTEX_FLOAT4;
    case MTLVertexFormatUChar4Normalized: return NX_VERTEX_UCHAR4_NORMALIZED;
    case MTLVertexFormatUShort2: return NX_VERTEX_USHORT2;
    case MTLVertexFormatUChar2: return NX_VERTEX_UCHAR2;
    case MTLVertexFormatUChar3: return NX_VERTEX_UCHAR3;
    case MTLVertexFormatUChar4: return NX_VERTEX_UCHAR4;
    case MTLVertexFormatChar2: return NX_VERTEX_CHAR2;
    case MTLVertexFormatChar3: return NX_VERTEX_CHAR3;
    case MTLVertexFormatChar4: return NX_VERTEX_CHAR4;
    case MTLVertexFormatUChar2Normalized: return NX_VERTEX_UCHAR2_NORM;
    case MTLVertexFormatUChar3Normalized: return NX_VERTEX_UCHAR3_NORM;
    case MTLVertexFormatChar2Normalized: return NX_VERTEX_CHAR2_NORM;
    case MTLVertexFormatChar3Normalized: return NX_VERTEX_CHAR3_NORM;
    case MTLVertexFormatChar4Normalized: return NX_VERTEX_CHAR4_NORM;
    case MTLVertexFormatUShort3: return NX_VERTEX_USHORT3;
    case MTLVertexFormatUShort4: return NX_VERTEX_USHORT4;
    case MTLVertexFormatShort2: return NX_VERTEX_SHORT2;
    case MTLVertexFormatShort3: return NX_VERTEX_SHORT3;
    case MTLVertexFormatShort4: return NX_VERTEX_SHORT4;
    case MTLVertexFormatUShort2Normalized: return NX_VERTEX_USHORT2_NORM;
    case MTLVertexFormatUShort3Normalized: return NX_VERTEX_USHORT3_NORM;
    case MTLVertexFormatUShort4Normalized: return NX_VERTEX_USHORT4_NORM;
    case MTLVertexFormatShort2Normalized: return NX_VERTEX_SHORT2_NORM;
    case MTLVertexFormatShort3Normalized: return NX_VERTEX_SHORT3_NORM;
    case MTLVertexFormatShort4Normalized: return NX_VERTEX_SHORT4_NORM;
    case MTLVertexFormatHalf2: return NX_VERTEX_HALF2;
    case MTLVertexFormatHalf3: return NX_VERTEX_HALF3;
    case MTLVertexFormatHalf4: return NX_VERTEX_HALF4;
    case MTLVertexFormatInt: return NX_VERTEX_INT1;
    case MTLVertexFormatInt2: return NX_VERTEX_INT2;
    case MTLVertexFormatInt3: return NX_VERTEX_INT3;
    case MTLVertexFormatInt4: return NX_VERTEX_INT4;
    case MTLVertexFormatUInt: return NX_VERTEX_UINT1;
    case MTLVertexFormatUInt2: return NX_VERTEX_UINT2;
    case MTLVertexFormatUInt3: return NX_VERTEX_UINT3;
    case MTLVertexFormatUInt4: return NX_VERTEX_UINT4;
    case MTLVertexFormatInt1010102Normalized: return NX_VERTEX_INT1010102_NORM;
    case MTLVertexFormatUInt1010102Normalized: return NX_VERTEX_UINT1010102_NORM;
    case MTLVertexFormatUChar4Normalized_BGRA: return NX_VERTEX_UCHAR4_NORM_BGRA;
    case MTLVertexFormatUChar: return NX_VERTEX_UCHAR1;
    case MTLVertexFormatChar: return NX_VERTEX_CHAR1;
    case MTLVertexFormatUCharNormalized: return NX_VERTEX_UCHAR1_NORM;
    case MTLVertexFormatCharNormalized: return NX_VERTEX_CHAR1_NORM;
    case MTLVertexFormatUShort: return NX_VERTEX_USHORT1;
    case MTLVertexFormatShort: return NX_VERTEX_SHORT1;
    case MTLVertexFormatUShortNormalized: return NX_VERTEX_USHORT1_NORM;
    case MTLVertexFormatShortNormalized: return NX_VERTEX_SHORT1_NORM;
    case MTLVertexFormatHalf: return NX_VERTEX_HALF1;
    case MTLVertexFormatFloatRG11B10: return NX_VERTEX_FLOAT_RG11B10;
    /* RGB9E5: the vertex fetcher cannot read it. */
    default: return (nx_cmd_vertex_format)0;
    }
}

@interface MTLIOAccelDevice (NXRegistryID)
- (uint64_t)registryID;
@end

@implementation NXDevice

+ (BOOL)resolveInstanceMethod:(SEL)sel
{
    if (nx_install_protocol_stub(self, @protocol(MTLDevice), sel))
        return YES;
    if (nx_install_catchall_stub(self, sel))
        return YES;
    return [super resolveInstanceMethod:sel];
}

+ (void)load
{
    os_log(OS_LOG_DEFAULT, "NativeXe: NXDevice +load (pid %d)", getpid());
}

- (instancetype)initWithAcceleratorPort:(mach_port_t)port
{
    self = [super initWithAcceleratorPort:port];
    if (!self)
        return nil;
    if (!nx_process_allowed(getprogname()))
        return nil;
    _accelPort = port;
    char err[256] = {};
    _dev = nx_device_open(NULL, err, sizeof(err));
    if (!_dev) {
        nx_log_msg("initWithAcceleratorPort: backend open failed: %s", err);
        nx_oslog_msg("backend open failed for %s: %s", getprogname() ?: "?", err);
        return nil;
    }
    const uint32_t chipset = nx_device_chipset(_dev);
    {
        /* Header: flags, then the seven u16 values nx_topology starts with, then masks. */
        uint16_t raw[256] = {};
        const int n = nx_device_topology(_dev, raw, sizeof(raw));
        nx_topology topo = {};
        if (n > 16 && (size_t)n - 16 <= sizeof(topo.data)) {
            memcpy(&topo, raw + 1, 14);
            topo.data_len = (uint16_t)(n - 16);
            memcpy(topo.data, raw + 8, topo.data_len);
        }
        const int tr = nx_devinfo_set_topology(chipset, &topo);
        if (tr != 0)
            nx_oslog_msg("GPU topology unknown (query %d, use %d): assuming the full chip", n, tr);
    }
    if (nx_devinfo_init_from_pci(&_devinfo, chipset) != 0) {
        nx_log_msg("initWithAcceleratorPort: this build does not support chipset 0x%04x", chipset);
        nx_oslog_msg("unsupported chipset 0x%04x for %s", chipset, getprogname() ?: "?");
        nx_device_close(_dev);
        _dev = NULL;
        return nil;
    }
    nx_compile_set_target(&_devinfo);
    _gpuName = [NSString stringWithFormat:@"%s (NativeXe)", nx_devinfo_name(&_devinfo)];
    /* Like ANV, trust the firmware's table only from 12.5 on. */
    _urbSizeKb = _devinfo.graphics_ver >= 1250 ? nx_device_urb_size_kb(_dev) : 0;
    if (!_urbSizeKb)
        _urbSizeKb = nx_devinfo_default_urb_kb(&_devinfo);
    nx_log_msg("device ready: %s, chipset 0x%04x, %u subslices, %u EUs, URB %u KiB, %s mappings",
               _gpuName.UTF8String, chipset, _devinfo.xe_cores, _devinfo.eu_count, _urbSizeKb,
               nx_device_has_llc(_dev) ? "WB" : "WC");
    if (![self nx_initContext]) {
        nx_device_close(_dev);
        _dev = NULL;
        return nil;
    }
    _execQueue = dispatch_queue_create("org.nativexe.exec", DISPATCH_QUEUE_SERIAL);
    _waitQueue = dispatch_queue_create("org.nativexe.wait", DISPATCH_QUEUE_SERIAL);
    dispatch_queue_set_specific(_execQueue, (__bridge void *)_execQueue, (__bridge void *)_execQueue, NULL);
    dispatch_queue_set_specific(_waitQueue, (__bridge void *)_waitQueue, (__bridge void *)_waitQueue, NULL);
    for (uint32_t s = 0; s < NX_RENDER_SCRATCH_SLOTS; s++)
        _renderSlotFree[s] = dispatch_semaphore_create(1);
    // Hardware timeline syncobj wait is enabled by default (XeGfx.kext _idr_preload
    // preemption_level 1 panic is fixed in M4 Track 1); set NX_USE_TIMELINE=0 to fall back to GEM_WAIT.
    const char *useTl = getenv("NX_USE_TIMELINE");
    if ((!useTl || strcmp(useTl, "0") != 0) && nx_device_has_timeline(_dev)) {
        char terr[128] = {};
        _renderTimeline = nx_timeline_create(_dev, 0, terr, sizeof(terr));
        if (!_renderTimeline)
            nx_oslog_msg("timeline syncobj unavailable (%s), using GEM_WAIT", terr);
    }
    _rtSurfCacheLock = OS_UNFAIR_LOCK_INIT;
    _shmSurfCacheLock = OS_UNFAIR_LOCK_INIT;
    // Metal validates descriptors against the inherited limit table.
    if ([MTLIOAccelDevice instancesRespondToSelector:@selector(initLimits)])
        [super initLimits];
    return self;
}

/* Xe-LP: program the once-per-context registers ANV sets at queue creation. */
- (BOOL)nx_initContext
{
    char err[256] = {};
    nx_bo *batch = nx_bo_alloc(_dev, 8192, err, sizeof(err));
    nx_cmd_buf *cb = nx_cmd_create(512);
    BOOL ok = NO;
    if (batch && cb) {
        int ret = nx_cmd_emit_context_init(cb, _devinfo.pci_device, nx_bo_gpu_addr(batch) + 4096);
        if (ret == 0 && nx_cmd_len(cb) == 0) {
            ok = YES; /* this generation needs none */
        } else if (ret == 0) {
            if ((nx_cmd_len(cb) & 1) == 0)
                ret = nx_cmd_noop(cb, 1);
            if (ret == 0)
                ret = nx_cmd_batch_end(cb);
            nx_submit sub{};
            sub.cmd = nx_cmd_data(cb);
            sub.cmd_dwords = nx_cmd_len(cb);
            sub.bos = &batch;
            sub.n_bos = 1;
            sub.ring = NX_RING_RENDER;
            if (ret == 0 && nx_cmd_len(cb) * 4 <= 4096)
                ret = nx_submit_exec(_dev, &sub, err, sizeof(err));
            ok = ret == 0;
        }
        if (!ok)
            nx_oslog_msg("context init failed (%d): %s", ret, err);
    }
    if (cb)
        nx_cmd_destroy(cb);
    if (batch)
        nx_bo_free(_dev, batch);
    return ok;
}

- (nx_bo *)nx_scratchForStage:(unsigned)stage bin:(const nx_shader_bin *)bin
{
    if (!bin->scratch_bytes || stage > 2)
        return NULL;
    const unsigned slot = (unsigned)__builtin_ctz(bin->scratch_bytes) - 10u;
    if (slot >= 12)
        return NULL;
    @synchronized (self) {
        nx_bo *bo = _scratchBO[stage][slot];
        if (!bo) {
            char err[256] = {};
            bo = nx_bo_alloc_low(_dev, (size_t)bin->scratch_bytes * bin->scratch_threads, err, sizeof(err));
            if (!bo)
                nx_oslog_msg("scratch alloc failed: %s", err);
            _scratchBO[stage][slot] = bo; /* kept for the life of the device, as ANV does */
        }
        return bo;
    }
}

- (void)nx_drainWaitQueue
{
    if (_waitQueue && dispatch_get_specific((__bridge void *)_waitQueue) != (__bridge void *)_waitQueue)
        dispatch_sync(_waitQueue, ^{});
}

- (void)nx_drainAllQueues
{
    if (_execQueue && dispatch_get_specific((__bridge void *)_execQueue) != (__bridge void *)_execQueue)
        dispatch_sync(_execQueue, ^{});
    [self nx_drainWaitQueue];
}

- (void)dealloc
{
    if (_execQueue)
        dispatch_sync(_execQueue, ^{});
    if (_waitQueue)
        dispatch_sync(_waitQueue, ^{});
    _copyPipeline = nil;
    _snapshotCache = nil;
    NSMutableArray *oldSurf = nil;
    os_unfair_lock_lock(&_rtSurfCacheLock);
    oldSurf = _rtSurfCache;
    _rtSurfCache = nil;
    _rtSurfCacheBytes = 0;
    os_unfair_lock_unlock(&_rtSurfCacheLock);
    oldSurf = nil;
    NSMutableArray *oldShm = nil;
    nx_bo *freeBOs[NX_SHM_FREE_MAX] = {};
    size_t nFree = 0;
    os_unfair_lock_lock(&_shmSurfCacheLock);
    oldShm = _shmSurfCache;
    _shmSurfCache = nil;
    _shmSurfCacheBytes = 0;
    nFree = _shmFreeCount <= NX_SHM_FREE_MAX ? _shmFreeCount : NX_SHM_FREE_MAX;
    for (size_t i = 0; i < nFree; i++) {
        freeBOs[i] = _shmFreeBOs[i];
        _shmFreeBOs[i] = NULL;
    }
    _shmFreeCount = 0;
    _shmFreeBytes = 0;
    os_unfair_lock_unlock(&_shmSurfCacheLock);
    oldShm = nil;
    for (size_t i = 0; i < nFree; i++) {
        if (freeBOs[i] && _dev)
            nx_bo_free(_dev, freeBOs[i]);
    }
    for (uint32_t s = 0; s < NX_RENDER_SCRATCH_SLOTS; s++) {
        if (_renderCmdBuf[s]) {
            nx_cmd_destroy(_renderCmdBuf[s]);
            _renderCmdBuf[s] = NULL;
        }
        if (_renderBatchBO[s] && _dev) {
            nx_bo_free(_dev, _renderBatchBO[s]);
            _renderBatchBO[s] = NULL;
        }
        if (_renderStateBO[s] && _dev) {
            nx_bo_free(_dev, _renderStateBO[s]);
            _renderStateBO[s] = NULL;
            _renderStateMap[s] = NULL;
        }
    }
    if (_computeCmdBuf) {
        nx_cmd_destroy(_computeCmdBuf);
        _computeCmdBuf = NULL;
    }
    if (_computeBatchBO && _dev) {
        nx_bo_free(_dev, _computeBatchBO);
        _computeBatchBO = NULL;
    }
    if (_computeBytesBO && _dev) {
        nx_bo_free(_dev, _computeBytesBO);
        _computeBytesBO = NULL;
        _computeBytesMap = NULL;
    }
    if (_computeTableBO && _dev) {
        nx_bo_free(_dev, _computeTableBO);
        _computeTableBO = NULL;
        _computeTableMap = NULL;
    }
    if (_computeStateBO && _dev) {
        nx_bo_free(_dev, _computeStateBO);
        _computeStateBO = NULL;
        _computeStateMap = NULL;
    }
    for (unsigned s = 0; _dev && s < 3; s++)
        for (unsigned i = 0; i < 12; i++) {
            if (_scratchBO[s][i])
                nx_bo_free(_dev, _scratchBO[s][i]);
            _scratchBO[s][i] = NULL;
        }
    if (_renderTimeline && _dev) {
        nx_timeline_destroy(_dev, _renderTimeline);
        _renderTimeline = NULL;
    }
    if (_dev)
        nx_device_close(_dev);
    _dev = NULL;
}

- (NXTexture *)nx_snapshotTextureForFormat:(MTLPixelFormat)fmt
                                     width:(NSUInteger)width
                                    height:(NSUInteger)height
                                    levels:(NSUInteger)levels
{
    if (!_snapshotCache)
        _snapshotCache = [NSMutableArray new];
    for (NSUInteger i = 0; i < _snapshotCache.count; i++) {
        NXTexture *t = _snapshotCache[i];
        if (t->_pixelFormat == fmt && t->_width == width && t->_height == height &&
            t.mipmapLevelCount == levels) {
            if (i > 0) {
                [_snapshotCache removeObjectAtIndex:i];
                [_snapshotCache insertObject:t atIndex:0];
            }
            return t;
        }
    }
    MTLTextureDescriptor *desc = nil;
    if (levels > 1) {
        desc = [[MTLTextureDescriptor alloc] init];
        desc.textureType = MTLTextureType2D;
        desc.pixelFormat = fmt;
        desc.width = width;
        desc.height = height;
        desc.depth = 1;
        desc.mipmapLevelCount = levels;
        desc.sampleCount = 1;
        desc.arrayLength = 1;
        desc.usage = MTLTextureUsageShaderRead | MTLTextureUsageRenderTarget;
        desc.storageMode = MTLStorageModeShared;
    } else {
        desc = [MTLTextureDescriptor texture2DDescriptorWithPixelFormat:fmt
                                                                  width:width
                                                                 height:height
                                                              mipmapped:NO];
        desc.usage = MTLTextureUsageShaderRead | MTLTextureUsageRenderTarget;
        if (fmt != MTLPixelFormatRG16Uint)
            desc.storageMode = MTLStorageModePrivate;
    }
    NXTexture *t = [[NXTexture alloc] initWithDevice:self descriptor:desc zeroFill:NO];
    if (!t)
        return nil;
    if (_snapshotCache.count >= 32)
        [_snapshotCache removeLastObject];
    [_snapshotCache insertObject:t atIndex:0];
    return t;
}

- (BOOL)nx_ensureRenderScratchSlot:(uint32_t)slot batchBytes:(size_t)batchBytes error:(NSError **)err
{
    if (slot >= NX_RENDER_SCRATCH_SLOTS) {
        nx_fail(err, @"NativeXe: invalid render scratch slot");
        return NO;
    }
    char berr[256] = {};
    if (!_renderStateBO[slot]) {
        _renderStateBO[slot] = nx_bo_alloc(_dev, (size_t)NX_RENDER_STATE_SLICES * NX_CMD_RENDER_SLICE_STRIDE,
                                           berr, sizeof(berr));
        if (!_renderStateBO[slot]) {
            nx_fail(err, [NSString stringWithFormat:@"NativeXe: state pool BO alloc: %s", berr]);
            return NO;
        }
        _renderStateMap[slot] = nx_bo_map(_renderStateBO[slot]);
        if (!_renderStateMap[slot]) {
            nx_bo_free(_dev, _renderStateBO[slot]);
            _renderStateBO[slot] = NULL;
            nx_fail(err, @"NativeXe: state pool BO map failed");
            return NO;
        }
    }
    const size_t wantBatch = batchBytes > (128u << 10) ? ((batchBytes + 4095u) & ~(size_t)4095u) : (128u << 10);
    if (!_renderBatchBO[slot] || nx_bo_size(_renderBatchBO[slot]) < wantBatch) {
        nx_bo *nb = nx_bo_alloc(_dev, wantBatch, berr, sizeof(berr));
        if (!nb) {
            nx_fail(err, [NSString stringWithFormat:@"NativeXe: batch pool BO alloc: %s", berr]);
            return NO;
        }
        if (!nx_bo_map(nb)) {
            nx_bo_free(_dev, nb);
            nx_fail(err, @"NativeXe: batch pool BO map failed");
            return NO;
        }
        if (_renderBatchBO[slot])
            nx_bo_free(_dev, _renderBatchBO[slot]);
        _renderBatchBO[slot] = nb;
    }
    return YES;
}

- (BOOL)nx_ensureComputeScratchNeedState:(BOOL)needState
                               needTable:(BOOL)needTable
                               needBytes:(BOOL)needBytes
                              batchBytes:(size_t)batchBytes
                                   error:(NSError **)err
{
    if (!_dev) {
        nx_fail(err, @"NativeXe: no backend device");
        return NO;
    }
    char berr[256] = {};
    auto ensure_bo = [&](nx_bo **slotBO, void **slotMap, size_t size, const char *what) -> BOOL {
        if (*slotBO && nx_bo_size(*slotBO) >= size && (!slotMap || *slotMap))
            return YES;
        nx_bo *nb = nx_bo_alloc(_dev, size, berr, sizeof(berr));
        if (!nb) {
            nx_fail(err, [NSString stringWithFormat:@"NativeXe: compute %s BO alloc: %s", what, berr]);
            return NO;
        }
        void *mp = nx_bo_map(nb);
        if (!mp) {
            nx_bo_free(_dev, nb);
            nx_fail(err, [NSString stringWithFormat:@"NativeXe: compute %s BO map failed", what]);
            return NO;
        }
        if (*slotBO)
            nx_bo_free(_dev, *slotBO);
        *slotBO = nb;
        if (slotMap)
            *slotMap = mp;
        return YES;
    };
    if (needState && !ensure_bo(&_computeStateBO, &_computeStateMap, NX_CMD_STATE_MEM_SIZE, "state"))
        return NO;
    if (needTable && !ensure_bo(&_computeTableBO, &_computeTableMap, 4096, "table"))
        return NO;
    if (needBytes && !ensure_bo(&_computeBytesBO, &_computeBytesMap, 8u * 4096u, "bytes"))
        return NO;
    if (batchBytes > 0) {
        const size_t wantBatch = batchBytes > 16384u ? ((batchBytes + 4095u) & ~(size_t)4095u) : 16384u;
        if (!ensure_bo(&_computeBatchBO, NULL, wantBatch, "batch"))
            return NO;
    }
    if (!_computeCmdBuf) {
        _computeCmdBuf = nx_cmd_create(256);
        if (!_computeCmdBuf) {
            nx_fail(err, @"NativeXe: nx_cmd_create failed");
            return NO;
        }
    }
    return YES;
}

- (NXRenderPipelineState *)nx_copyPipelineWithError:(NSError **)err
{
    if (_copyPipeline)
        return _copyPipeline;
    static NSString *const kCopySrc =
        @"#include <metal_stdlib>\n"
         "using namespace metal;\n"
         "struct NxCopyOut { float4 pos [[position]]; };\n"
         "vertex NxCopyOut nx_copy_vs(uint vid [[vertex_id]]) {\n"
         "    float2 p = float2((vid == 1) ? 3.0 : -1.0, (vid == 2) ? 3.0 : -1.0);\n"
         "    NxCopyOut o; o.pos = float4(p, 0.0, 1.0); return o;\n"
         "}\n"
         "fragment float4 nx_copy_fs(NxCopyOut in [[stage_in]], texture2d<float> t [[texture(0)]]) {\n"
         "    return t.read(uint2(in.pos.xy));\n"
         "}\n";
    NSError *e = nil;
    id<MTLLibrary> lib = [self newLibraryWithSource:kCopySrc options:nil error:&e];
    if (!lib)
        return nx_fail(err, [NSString stringWithFormat:@"NativeXe: copy shader compile failed: %@",
                             e ? e.localizedDescription : @"?"]);
    id<MTLFunction> vf = [lib newFunctionWithName:@"nx_copy_vs"];
    id<MTLFunction> ff = [lib newFunctionWithName:@"nx_copy_fs"];
    if (![vf isKindOfClass:[NXFunction class]] || ![ff isKindOfClass:[NXFunction class]])
        return nx_fail(err, @"NativeXe: copy library missing entry points");
    MTLRenderPipelineDescriptor *desc = [MTLRenderPipelineDescriptor new];
    desc.vertexFunction = vf;
    desc.fragmentFunction = ff;
    desc.colorAttachments[0].pixelFormat = MTLPixelFormatBGRA8Unorm;
    id<MTLRenderPipelineState> state = [self newRenderPipelineStateWithDescriptor:desc error:err];
    if (!state)
        return nil;
    NXRenderPipelineState *ps = (NXRenderPipelineState *)state;
    ps->_label = @"NativeXe snapshot copy";
    _copyPipeline = ps;
    return ps;
}

- (NSString *)name { return _gpuName ?: @"Intel GPU (NativeXe)"; }
- (NSString *)vendorName { return @"Intel"; }
- (uint64_t)registryID
{
    uint64_t rid = [super registryID];
    if (!rid && _accelPort)
        IORegistryEntryGetRegistryEntryID(_accelPort, &rid);
    return rid;
}
- (BOOL)isLowPower { return NO; }
- (BOOL)isHeadless { return NO; }
- (BOOL)hasUnifiedMemory { return YES; }
- (uint64_t)recommendedMaxWorkingSetSize { return (uint64_t)8 << 30; }
- (NSUInteger)maxBufferLength { return (NSUInteger)1 << 32; }
- (MTLSize)maxThreadsPerThreadgroup { return MTLSizeMake(1024, 1024, 64); }
- (MTLReadWriteTextureTier)readWriteTextureSupport { return MTLReadWriteTextureTier1; }
- (MTLArgumentBuffersTier)argumentBuffersSupport { return MTLArgumentBuffersTier1; }
- (BOOL)isDepth24Stencil8PixelFormatSupported { return YES; }
- (BOOL)isRemovable { return NO; }

- (BOOL)supportsTextureSampleCount:(NSUInteger)sampleCount { return sampleCount == 1; }
- (BOOL)supportsSampleCount:(NSUInteger)sampleCount { return sampleCount == 1; }

- (BOOL)supportsFamily:(MTLGPUFamily)gpuFamily
{
    switch (gpuFamily) {
    case MTLGPUFamilyCommon1:
    case MTLGPUFamilyCommon2:
    case MTLGPUFamilyCommon3:
    case MTLGPUFamilyMac2:
        return YES;
    default:
        return NO;
    }
}

- (BOOL)supportsFeatureSet:(MTLFeatureSet)featureSet
{
    return featureSet <= MTLFeatureSet_macOS_GPUFamily1_v4;
}

- (id<MTLCommandQueue>)newCommandQueue
{
    NXCommandQueue *q = [NXCommandQueue new];
    q->_device = self;
    return q;
}

- (id<MTLCommandQueue>)newCommandQueueWithMaxCommandBufferCount:(NSUInteger)maxCount
{
    (void)maxCount;
    return [self newCommandQueue];
}

- (id<MTLCommandQueue>)newCommandQueueWithDescriptor:(MTLCommandQueueDescriptor *)descriptor
{
    (void)descriptor;
    return [self newCommandQueue];
}

- (id<MTLBuffer>)newBufferWithLength:(NSUInteger)length options:(MTLResourceOptions)options
{
    if (!_dev || length == 0)
        return nil;
    return [[NXBuffer alloc] initWithDevice:self length:length options:options];
}

- (id<MTLBuffer>)newBufferWithBytes:(const void *)pointer length:(NSUInteger)length
                            options:(MTLResourceOptions)options
{
    id<MTLBuffer> b = [self newBufferWithLength:length options:options];
    if (b && pointer)
        memcpy([b contents], pointer, length);
    return b;
}

static bool nx_nocopy_userptr_enabled(void)
{
    static std::atomic<uint64_t> last_chk{0};
    static std::atomic<int> enabled{1};
    const uint64_t now = clock_gettime_nsec_np(CLOCK_UPTIME_RAW);
    uint64_t prev = last_chk.load(std::memory_order_relaxed);
    if (now - prev > 1000000000ull &&
        last_chk.compare_exchange_strong(prev, now, std::memory_order_relaxed)) {
        enabled.store(access("/Library/XeGfx/nonocopyup", F_OK) != 0 ? 1 : 0, std::memory_order_relaxed);
    }
    return enabled.load(std::memory_order_relaxed) != 0;
}

enum NxVmRangeKind {
    NX_VM_RANGE_FALLBACK = 0,
    NX_VM_RANGE_READONLY = 1,
    NX_VM_RANGE_WRITABLE_ANON = 2,
};

static NxVmRangeKind nx_classify_vm_range(void *pointer, size_t pageSize)
{
    mach_vm_address_t cur = (mach_vm_address_t)(uintptr_t)pointer;
    const mach_vm_address_t end = cur + (mach_vm_size_t)pageSize;
    if (end <= cur)
        return NX_VM_RANGE_FALLBACK;
    bool anyWritable = false;
    bool allWritableAnon = true;
    while (cur < end) {
        mach_vm_address_t raddr = cur;
        mach_vm_size_t rsize = 0;
        natural_t depth = 1;
        vm_region_submap_info_data_64_t info{};
        mach_msg_type_number_t count = VM_REGION_SUBMAP_INFO_COUNT_64;
        kern_return_t kr = mach_vm_region_recurse(mach_task_self(), &raddr, &rsize, &depth,
                                                  (vm_region_recurse_info_t)&info, &count);
        if (kr != KERN_SUCCESS || rsize == 0 || raddr > cur)
            return NX_VM_RANGE_FALLBACK;
        if (!(info.protection & VM_PROT_READ))
            return NX_VM_RANGE_FALLBACK;
        const bool writable = (info.protection & VM_PROT_WRITE) != 0;
        if (writable)
            anyWritable = true;
        if (!writable || info.external_pager != 0 ||
            info.share_mode == SM_COW || info.share_mode == SM_EMPTY) {
            allWritableAnon = false;
        }
        const mach_vm_address_t next = raddr + rsize;
        if (next <= cur)
            return NX_VM_RANGE_FALLBACK;
        cur = next;
    }
    if (!anyWritable)
        return NX_VM_RANGE_READONLY;
    return allWritableAnon ? NX_VM_RANGE_WRITABLE_ANON : NX_VM_RANGE_FALLBACK;
}

- (id<MTLBuffer>)newBufferWithBytesNoCopy:(void *)pointer length:(NSUInteger)length
                                  options:(MTLResourceOptions)options
                              deallocator:(void (^)(void *, NSUInteger))deallocator
{
    if (!_dev || length == 0)
        return nil;
    // 主线 1 已根治 GEM_USERPTR 的 pmap_recycle_page；但 WindowServer 会对只读 mmap 资产
    // （VM_PROT_READ 无写权限）调用 newBufferWithBytesNoCopy:，若直接走可写 GEM_USERPTR
    // 会在 EXECBUFFER2 时触发 xg_vm_x_hold_user prepare 0x2 (KERN_PROTECTION_FAILURE / EFAULT)。
    // 用 mach_vm_region_recurse 分类：
    //   1. 可写匿名页对齐区 -> GEM_USERPTR 零拷贝（0 memcpy / 0 memcmp，支持 /Library/XeGfx/nonocopyup 热关）；
    //   2. 纯只读区（!VM_PROT_WRITE）-> 一次性拷贝到 WB BO 并标 _hostImmutable=YES（0 memcmp）；
    //   3. 其他（非对齐/COW/external_pager）-> WB 映射 staging BO（比旧 WC 快 ~100x）。
    const bool pageAligned = pointer && (((uintptr_t)pointer & 4095u) == 0);
    const size_t pageSize = ((size_t)length + 4095u) & ~(size_t)4095u;
    const NxVmRangeKind vmKind = (pageAligned && pageSize >= (size_t)length)
        ? nx_classify_vm_range(pointer, pageSize) : NX_VM_RANGE_FALLBACK;

    if (vmKind == NX_VM_RANGE_WRITABLE_ANON && nx_nocopy_userptr_enabled()) {
        const size_t npages = pageSize / 4096u;
        char svec[256];
        char *vec = npages <= sizeof(svec) ? svec : (char *)calloc(npages, 1);
        if (vec) {
            const int mc = mincore(pointer, pageSize, vec);
            if (vec != svec)
                free(vec);
            if (mc == 0) {
                char uerr[256] = {};
                nx_bo *ubo = nx_bo_import_host(_dev, pointer, pageSize, uerr, sizeof(uerr));
                if (ubo) {
                    NXBuffer *b = [NXBuffer new];
                    if (b) {
                        b->_device = self;
                        b->_bo = ubo;
                        b->_length = length;
                        b->_options = options;
                        b->_hostPtr = pointer;
                        b->_hostLen = length;
                        b->_hostUserptr = YES;
                        b->_hostImmutable = NO;
                        if (deallocator)
                            b->_hostDealloc = [deallocator copy];
                        static unsigned s_up_log = 0;
                        if (s_up_log < 12) {
                            s_up_log++;
                            nx_oslog_msg("nocopy-buf(userptr): len=%lu ptr=%p dealloc=%d opt=0x%lx",
                                         (unsigned long)length, pointer, deallocator != nil,
                                         (unsigned long)options);
                        }
                        return b;
                    }
                    nx_bo_free(_dev, ubo);
                }
            }
        }
    }

    char err[256] = {};
    nx_bo *sbo = nx_bo_alloc(_dev, length, err, sizeof(err));
    if (!sbo) {
        nx_log_msg("nocopy buffer alloc %lu failed: %s", (unsigned long)length, err);
        return nil;
    }
    void *m = nx_bo_map_wb(sbo);
    if (!m)
        m = nx_bo_map(sbo);
    if (!m) {
        nx_bo_free(_dev, sbo);
        return nil;
    }
    if (pointer)
        memcpy(m, pointer, length);
    NXBuffer *b = [NXBuffer new];
    if (!b) {
        nx_bo_free(_dev, sbo);
        return nil;
    }
    b->_device = self;
    b->_bo = sbo;
    b->_length = length;
    b->_options = options;
    if (pointer) {
        b->_hostPtr = pointer;
        b->_hostLen = length;
        b->_hostUserptr = NO;
        b->_hostImmutable = (vmKind == NX_VM_RANGE_READONLY) ? YES : NO;
        if (deallocator)
            b->_hostDealloc = [deallocator copy];
    }
    static unsigned s_nc_log = 0;
    if (s_nc_log < 12) {
        s_nc_log++;
        nx_oslog_msg("nocopy-buf(%s): len=%lu ptr=%p dealloc=%d opt=0x%lx",
                     b->_hostImmutable ? "ro-wb" : "wb-stage",
                     (unsigned long)length, pointer, deallocator != nil, (unsigned long)options);
    }
    return b;
}

- (id<MTLLibrary>)nx_newLibraryWithData:(NSData *)bytes error:(NSError **)err
{
    return [self nx_newLibraryWithData:bytes sourcePath:nil error:err];
}

- (id<MTLLibrary>)nx_newLibraryWithData:(NSData *)bytes sourcePath:(NSString *)sourcePath error:(NSError **)err
{
    if (!bytes || bytes.length < 4)
        return nx_fail(err, @"NativeXe: empty metallib");
    char e[512] = {};
    nx_air_module *m = nx_air_parse(bytes.bytes, bytes.length, e, sizeof(e));
    if (!m)
        return nx_fail(err, [NSString stringWithFormat:@"NativeXe: AIR parse failed: %s", e]);
    NXLibrary *lib = [NXLibrary new];
    lib->_device = self;
    lib->_module = m;
    lib->_data = [bytes copy];
    lib->_sourcePath = [sourcePath copy];
    nx_log_msg("library: %zu functions from %lu bytes", nx_air_function_count(m),
               (unsigned long)bytes.length);
    return lib;
}

- (id<MTLLibrary>)newLibraryWithData:(dispatch_data_t)data error:(NSError **)err
{
    NSData *bytes = [NSData dataWithData:(NSData *)data];
    return [self nx_newLibraryWithData:bytes sourcePath:nil error:err];
}

- (id<MTLLibrary>)newLibraryWithURL:(NSURL *)url error:(NSError **)err
{
    NSData *bytes = url.isFileURL ? [NSData dataWithContentsOfURL:url]
                                  : [NSData dataWithContentsOfFile:url.path];
    if (!bytes)
        return nx_fail(err, [NSString stringWithFormat:@"NativeXe: cannot read %@", url]);
    return [self nx_newLibraryWithData:bytes sourcePath:(url.isFileURL ? url.path : nil) error:err];
}

- (id<MTLLibrary>)newLibraryWithFile:(NSString *)filepath error:(NSError **)err
{
    NSData *bytes = [NSData dataWithContentsOfFile:filepath];
    if (!bytes)
        return nx_fail(err, [NSString stringWithFormat:@"NativeXe: cannot read %@", filepath]);
    return [self nx_newLibraryWithData:bytes sourcePath:filepath error:err];
}

- (id<MTLLibrary>)newLibraryWithSource:(NSString *)source options:(MTLCompileOptions *)options
                                 error:(NSError **)err
{
    if (err)
        *err = nil;
    if (!source)
        return nx_fail(err, @"NativeXe: nil source");
    /* 用 MTLIOAccelDevice（super）的系统 Metal 编译器把 MSL 编成 MTLB 容器，
     * 再取出 libraryDataContents 交给 AIR→NIR。与上游 plugin/NVMTLDevice.m 同法。 */
    struct objc_super sup = { self, class_getSuperclass(object_getClass(self)) };
    NSError *super_err = nil;
    id apple = ((id (*)(struct objc_super *, SEL, id, id, NSError **))objc_msgSendSuper)(
        &sup, @selector(newLibraryWithSource:options:error:), source, options, &super_err);
    if (!apple) {
        if (err && super_err) {
            *err = super_err;
            return nil;
        }
        return nx_fail(err, super_err ? super_err.localizedDescription
                                      : @"NativeXe: system Metal source compiler failed");
    }
    SEL sel = sel_registerName("libraryDataContents");
    if (![apple respondsToSelector:sel])
        return nx_fail(err, @"NativeXe: compiler result has no libraryDataContents");
    NSData *mtlb = ((id (*)(id, SEL))objc_msgSend)(apple, sel);
    if (![mtlb isKindOfClass:[NSData class]] || mtlb.length < 4)
        return nx_fail(err, @"NativeXe: compiler result is not a metallib");
    return [self nx_newLibraryWithData:mtlb error:err];
}

- (void)newLibraryWithSource:(NSString *)source options:(MTLCompileOptions *)options
           completionHandler:(MTLNewLibraryCompletionHandler)completionHandler
{
    NSString *srcCopy = [source copy];
    MTLCompileOptions *optCopy = [options copy];
    MTLNewLibraryCompletionHandler cb = [completionHandler copy];
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        NSError *e = nil;
        id<MTLLibrary> lib = [self newLibraryWithSource:srcCopy options:optCopy error:&e];
        if (cb)
            cb(lib, e);
    });
}

/* CoreImage（含 iconservicesagent / WindowServer / Spotlight）在 Tahoe 上会调用
 * newLibraryWithStitchedDescriptor:error:。直接掉进 _MTLDevice 会在
 * createStitchingScriptHash 处空指针 SIGSEGV（传入的是 NXFunction 而非 Apple 对象）。
 * 与 newLibraryWithSource:options:error: 同法：先把描述符里的 NXFunction 换成
 * super 的同名 Apple 函数，交给 Apple 拼接器生成 MTLB，再取出 libraryDataContents
 * 交给 AIR→NIR。 */
- (id<MTLLibrary>)nx_appleTwinOfLibrary:(NXLibrary *)lib
{
    if (![lib isKindOfClass:[NXLibrary class]])
        return nil;
    @synchronized (lib) {
        if (lib->_appleTwinTried)
            return lib->_appleTwin;
        lib->_appleTwinTried = YES;
        Class base = class_getSuperclass(object_getClass(self));
        if (!base)
            return nil;
        struct objc_super sup = { self, base };
        if (lib->_sourcePath.length &&
            class_respondsToSelector(base, @selector(newLibraryWithURL:error:))) {
            NSError *ue = nil;
            NSURL *url = [NSURL fileURLWithPath:lib->_sourcePath];
            id apple = ((id (*)(struct objc_super *, SEL, NSURL *, NSError **))objc_msgSendSuper)(
                &sup, @selector(newLibraryWithURL:error:), url, &ue);
            if (apple) {
                lib->_appleTwin = apple;
                return apple;
            }
        }
        NSData *raw = lib->_data;
        if (!raw.length || !class_respondsToSelector(base, @selector(newLibraryWithData:error:)))
            return nil;
        dispatch_data_t dd = dispatch_data_create(raw.bytes, raw.length,
                                                  dispatch_get_global_queue(QOS_CLASS_DEFAULT, 0),
                                                  DISPATCH_DATA_DESTRUCTOR_DEFAULT);
        NSError *de = nil;
        id apple = ((id (*)(struct objc_super *, SEL, dispatch_data_t, NSError **))objc_msgSendSuper)(
            &sup, @selector(newLibraryWithData:error:), dd, &de);
        if (apple) {
            lib->_appleTwin = apple;
            return apple;
        }
        nx_oslog_msg("stitch: apple twin failed for %lu B library: %s",
                     (unsigned long)raw.length,
                     de ? (de.localizedDescription.UTF8String ?: "?") : "nil");
        return nil;
    }
}

- (NSArray *)nx_appleFunctionsFor:(NSArray *)fns swapped:(NSUInteger *)swappedOut error:(NSError **)err
{
    if (err)
        *err = nil;
    if (swappedOut)
        *swappedOut = 0;
    NSMutableArray *subbed = [NSMutableArray arrayWithCapacity:fns.count];
    NSUInteger swapped = 0;
    for (id f in fns) {
        if (![f isKindOfClass:[NXFunction class]]) {
            [subbed addObject:f];
            continue;
        }
        NXFunction *ours = (NXFunction *)f;
        id appleLib = [self nx_appleTwinOfLibrary:ours->_library];
        if (!appleLib) {
            return nx_fail(err, [NSString stringWithFormat:
                @"NativeXe: stitch could not build Apple twin for '%@'", ours->_name ?: @"?"]);
        }
        id appleFn = nil;
        NSError *fe = nil;
        if (ours->_constantValues &&
            [appleLib respondsToSelector:@selector(newFunctionWithName:constantValues:error:)]) {
            appleFn = [appleLib newFunctionWithName:ours->_name
                                    constantValues:ours->_constantValues
                                             error:&fe];
        } else {
            appleFn = [appleLib newFunctionWithName:ours->_name];
        }
        if (!appleFn) {
            return nx_fail(err, [NSString stringWithFormat:
                @"NativeXe: stitch Apple twin missing '%@': %@",
                ours->_name ?: @"?", fe ? fe.localizedDescription : @"not found"]);
        }
        [subbed addObject:appleFn];
        swapped++;
    }
    if (swappedOut)
        *swappedOut = swapped;
    return subbed;
}

- (id<MTLLibrary>)newLibraryWithStitchedDescriptor:(MTLStitchedLibraryDescriptor *)descriptor
                                             error:(NSError **)err
{
    if (err)
        *err = nil;
    if (access("/Library/XeGfx/nostitch", F_OK) == 0)
        return nx_fail(err, @"NativeXe: stitched libraries disabled by /Library/XeGfx/nostitch");
    if (!descriptor)
        return nx_fail(err, @"NativeXe: nil stitched library descriptor");
    Class base = class_getSuperclass(object_getClass(self));
    if (!base || !class_respondsToSelector(base, @selector(newLibraryWithStitchedDescriptor:error:)))
        return nx_fail(err, @"NativeXe: base class has no stitched library compiler");

    id sendDesc = descriptor;
    NSArray *fns = [descriptor respondsToSelector:@selector(functions)]
        ? [descriptor functions] : nil;
    if (fns.count) {
        NSUInteger swapped = 0;
        NSArray *subbed = [self nx_appleFunctionsFor:fns swapped:&swapped error:err];
        if (!subbed)
            return nil;
        if (swapped) {
            id copy = [descriptor conformsToProtocol:@protocol(NSCopying)]
                ? [(id<NSCopying>)descriptor copyWithZone:NULL] : nil;
            if (!copy || ![copy respondsToSelector:@selector(setFunctions:)])
                return nx_fail(err, @"NativeXe: cannot copy stitched descriptor");
            ((void (*)(id, SEL, NSArray *))objc_msgSend)(copy, @selector(setFunctions:), subbed);
            sendDesc = copy;
        }
    }

    struct objc_super sup = { self, base };
    NSError *super_err = nil;
    id apple = ((id (*)(struct objc_super *, SEL, id, NSError **))objc_msgSendSuper)(
        &sup, @selector(newLibraryWithStitchedDescriptor:error:), sendDesc, &super_err);
    if (!apple) {
        if (err && super_err) {
            *err = super_err;
            return nil;
        }
        return nx_fail(err, super_err ? super_err.localizedDescription
                                      : @"NativeXe: Apple stitched library compiler failed");
    }
    SEL sel = sel_registerName("libraryDataContents");
    if (![apple respondsToSelector:sel])
        return nx_fail(err, @"NativeXe: stitched result has no libraryDataContents");
    NSData *mtlb = ((id (*)(id, SEL))objc_msgSend)(apple, sel);
    if (![mtlb isKindOfClass:[NSData class]] || mtlb.length < 4)
        return nx_fail(err, @"NativeXe: stitched result is not a metallib");
    static uint32_t s_stitch_logs = 0;
    if (__atomic_fetch_add(&s_stitch_logs, 1, __ATOMIC_RELAXED) < 16) {
        NSArray *graphs = [descriptor respondsToSelector:@selector(functionGraphs)]
            ? [descriptor functionGraphs] : nil;
        nx_oslog_msg("stitch ok: %lu graph(s), %lu fn(s) -> %lu B metallib",
                     (unsigned long)graphs.count, (unsigned long)fns.count,
                     (unsigned long)mtlb.length);
    }
    return [self nx_newLibraryWithData:mtlb sourcePath:nil error:err];
}

- (void)newLibraryWithStitchedDescriptor:(MTLStitchedLibraryDescriptor *)descriptor
                       completionHandler:(MTLNewLibraryCompletionHandler)completionHandler
{
    MTLStitchedLibraryDescriptor *descCopy = [descriptor copy];
    MTLNewLibraryCompletionHandler cb = [completionHandler copy];
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        NSError *e = nil;
        id<MTLLibrary> lib = [self newLibraryWithStitchedDescriptor:descCopy error:&e];
        if (cb)
            cb(lib, e);
    });
}

- (id<MTLLibrary>)newLibraryWithStitchedDescriptorSPI:(id)descriptor error:(NSError **)err
{
    return [self newLibraryWithStitchedDescriptor:(MTLStitchedLibraryDescriptor *)descriptor error:err];
}

- (id<MTLLibrary>)newLibraryWithStitchedDescriptor:(id)descriptor
                          destinationBinaryArchive:(id)archive
                                             error:(NSError **)err
{
    (void)archive;
    return [self newLibraryWithStitchedDescriptor:(MTLStitchedLibraryDescriptor *)descriptor error:err];
}

/* RenderBox（iconservicesagent / Spotlight）在 newDefaultLibraryWithBundle: 成功后会尝试加载
 * precompiled binary archive；落进 _MTLBinaryArchive 会触发
 * +[MTLLoader sliceIDForDevice:legacyDriverVersion:airntDriverVersion:] SIGABRT。 */
- (id<MTLBinaryArchive>)newBinaryArchiveWithDescriptor:(MTLBinaryArchiveDescriptor *)descriptor
                                                 error:(NSError **)err
{
    (void)descriptor;
    if (err) {
        *err = [NSError errorWithDomain:@"NXErrorDomain" code:1
                               userInfo:@{ NSLocalizedDescriptionKey:
                                   @"NativeXe: binary archives not supported" }];
    }
    return nil;
}

- (id<MTLComputePipelineState>)newComputePipelineStateWithFunction:(id<MTLFunction>)computeFunction
                                                              error:(NSError **)err
{
    if (![computeFunction isKindOfClass:[NXFunction class]])
        return nx_fail(err, @"NativeXe: function is not from this device");
    NXComputePipelineState *ps = [NXComputePipelineState new];
    ps->_function = (NXFunction *)computeFunction;
    ps->_device = self;
    const uint32_t default_ls[3] = { 64, 1, 1 };
    if ([ps nx_ensureCompiledForLocalSize:default_ls error:err] != 0)
        return nil;
    return ps;
}

- (id<MTLComputePipelineState>)newComputePipelineStateWithFunction:(id<MTLFunction>)computeFunction
                                                             options:(MTLPipelineOption)options
                                                          reflection:(MTLAutoreleasedComputePipelineReflection *)reflection
                                                               error:(NSError **)err
{
    (void)options;
    if (reflection)
        *reflection = nil;
    return [self newComputePipelineStateWithFunction:computeFunction error:err];
}

- (void)newComputePipelineStateWithFunction:(id<MTLFunction>)computeFunction
                          completionHandler:(MTLNewComputePipelineStateCompletionHandler)completionHandler
{
    MTLNewComputePipelineStateCompletionHandler cb = [completionHandler copy];
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        NSError *e = nil;
        id<MTLComputePipelineState> ps = [self newComputePipelineStateWithFunction:computeFunction error:&e];
        if (cb)
            cb(ps, e);
    });
}

- (void)newComputePipelineStateWithFunction:(id<MTLFunction>)computeFunction
                                    options:(MTLPipelineOption)options
                          completionHandler:(MTLNewComputePipelineStateWithReflectionCompletionHandler)completionHandler
{
    (void)options;
    MTLNewComputePipelineStateWithReflectionCompletionHandler cb = [completionHandler copy];
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        NSError *e = nil;
        id<MTLComputePipelineState> ps = [self newComputePipelineStateWithFunction:computeFunction error:&e];
        if (cb)
            cb(ps, nil, e);
    });
}

- (id<MTLComputePipelineState>)newComputePipelineStateWithDescriptor:(MTLComputePipelineDescriptor *)descriptor
                                                               error:(NSError **)err
{
    /* QuartzCore CA::OGL::MetalContext::get_compute_pipeline（compute_average_luma 等）
     * 直接调 2 参数版本；不实现会落进 _MTLDevice 父类实现静默返回 nil 且 *err=nil。 */
    return [self newComputePipelineStateWithDescriptor:descriptor
                                               options:MTLPipelineOptionNone
                                            reflection:NULL
                                                 error:err];
}

- (void)newComputePipelineStateWithDescriptor:(MTLComputePipelineDescriptor *)descriptor
                            completionHandler:(MTLNewComputePipelineStateCompletionHandler)completionHandler
{
    MTLComputePipelineDescriptor *descCopy = [descriptor copy];
    MTLNewComputePipelineStateCompletionHandler cb = [completionHandler copy];
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        NSError *e = nil;
        id<MTLComputePipelineState> ps = [self newComputePipelineStateWithDescriptor:descCopy error:&e];
        if (cb)
            cb(ps, e);
    });
}

- (id<MTLComputePipelineState>)newComputePipelineStateWithDescriptor:(MTLComputePipelineDescriptor *)descriptor
                                                              options:(MTLPipelineOption)options
                                                           reflection:(MTLAutoreleasedComputePipelineReflection *)reflection
                                                                error:(NSError **)err
{
    /* MPS (SkyLight desktop_window_effects_update) 走 descriptor 版本；不实现会落进
     * MTLIOAccelDevice 父类实现返回 nil 并在 MPS 断言崩溃。 */
    (void)options;
    if (reflection)
        *reflection = nil;
    if (!descriptor || !descriptor.computeFunction)
        return nx_fail(err, @"NativeXe: compute pipeline descriptor has no function");
    return [self newComputePipelineStateWithFunction:descriptor.computeFunction error:err];
}

- (void)newComputePipelineStateWithDescriptor:(MTLComputePipelineDescriptor *)descriptor
                                      options:(MTLPipelineOption)options
                            completionHandler:(MTLNewComputePipelineStateWithReflectionCompletionHandler)completionHandler
{
    MTLComputePipelineDescriptor *descCopy = [descriptor copy];
    MTLNewComputePipelineStateWithReflectionCompletionHandler cb = [completionHandler copy];
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        NSError *e = nil;
        id<MTLComputePipelineState> ps = [self newComputePipelineStateWithDescriptor:descCopy
                                                                              options:options
                                                                           reflection:NULL
                                                                                error:&e];
        if (cb)
            cb(ps, nil, e);
    });
}

// ---- MTLDevice 私有 SPI：系统 Metal 编译器（_MTLGetMTLCompilerLLVMVersionForDevice）
// 会查询这些选择器；值按 Arc 130T（Xe-LPG+）如实填写，M1 只用到编译必要的部分。 ----
- (NSUInteger)featureProfile { return 10002; }
- (NSUInteger)doubleFPConfig { return 0; }
- (NSUInteger)singleFPConfig { return 0; }
- (NSUInteger)halfFPConfig { return 0; }
- (NSUInteger)getTimestampFrequency { return 1000000000ULL; }
- (BOOL)metalAssertionsEnabled { return NO; }
- (void)setMetalAssertionsEnabled:(BOOL)enabled { (void)enabled; }
- (NSUInteger)minimumTextureBufferAlignmentForPixelFormat:(MTLPixelFormat)format { (void)format; return 256; }
- (MTLSize)tileSizeWithTextureType:(MTLTextureType)type pixelFormat:(MTLPixelFormat)format
                       sampleCount:(NSUInteger)samples
{
    (void)type; (void)format; (void)samples;
    return MTLSizeMake(32, 32, 1);
}
- (MTLSize)sparseTileSizeWithTextureType:(MTLTextureType)type pixelFormat:(MTLPixelFormat)format
                             sampleCount:(NSUInteger)samples
{
    (void)type; (void)format; (void)samples;
    return MTLSizeMake(32, 32, 1);
}
- (MTLSize)sparseTileSizeWithTextureType:(MTLTextureType)type pixelFormat:(MTLPixelFormat)format
                             sampleCount:(NSUInteger)samples sparsePageSize:(MTLSparsePageSize)pageSize
{
    (void)type; (void)format; (void)samples; (void)pageSize;
    return MTLSizeMake(32, 32, 1);
}
- (BOOL)areRasterOrderGroupsSupported { return NO; }
- (BOOL)supports32BitFloatFiltering { return YES; }
- (uint64_t)maxTransferRate { return 0; }
- (MTLDeviceLocation)location { return MTLDeviceLocationBuiltIn; }
- (NSUInteger)locationNumber { return 0; }
- (NSUInteger)resourcePatchingTypeForResourceType:(NSUInteger)type { (void)type; return 0; }
- (void)reserveResourceIndicesForResourceType:(NSUInteger)type indices:(NSUInteger *)indices
                                   indexCount:(NSUInteger)count
{
    (void)type; (void)indices; (void)count;
}
- (void)receive:(id)obj { (void)obj; }

- (id)newDefaultLibrary
{
    return [self newDefaultLibraryWithBundle:[NSBundle mainBundle] error:NULL];
}

- (id)newDefaultLibraryWithBundle:(NSBundle *)bundle error:(NSError **)err
{
    if (err)
        *err = nil;
    if (!bundle)
        return nx_fail(err, @"NativeXe: nil bundle for default library");
    NSURL *url = [bundle URLForResource:@"default" withExtension:@"metallib"];
    if (!url && bundle.resourceURL) {
        NSURL *fallback = [bundle.resourceURL URLByAppendingPathComponent:@"default.metallib"];
        if ([[NSFileManager defaultManager] fileExistsAtPath:fallback.path])
            url = fallback;
    }
    if (!url)
        return nx_fail(err, [NSString stringWithFormat:@"NativeXe: no default.metallib in %@", bundle.bundlePath ?: @"?"]);
    return [self newLibraryWithURL:url error:err];
}
- (id)newTextureWithDescriptor:(MTLTextureDescriptor *)descriptor
{
    NXTexture *t = [[NXTexture alloc] initWithDevice:self descriptor:descriptor];
    if (!t)
        nx_oslog_msg("newTextureWithDescriptor failed: fmt=%lu %lux%lu depth=%lu mip=%lu "
                     "type=%lu usage=0x%lx storage=%lu sample=%lu array=%lu",
                     (unsigned long)descriptor.pixelFormat,
                     (unsigned long)descriptor.width, (unsigned long)descriptor.height,
                     (unsigned long)descriptor.depth,
                     (unsigned long)descriptor.mipmapLevelCount,
                     (unsigned long)descriptor.textureType,
                     (unsigned long)descriptor.usage,
                     (unsigned long)descriptor.storageMode,
                     (unsigned long)descriptor.sampleCount,
                     (unsigned long)descriptor.arrayLength);
    return t;
}
- (id<MTLTexture>)newTextureWithDescriptor:(MTLTextureDescriptor *)descriptor
                                 iosurface:(IOSurfaceRef)surface
                                     plane:(NSUInteger)plane
{
    NXTexture *t = [[NXTexture alloc] initWithDevice:self descriptor:descriptor
                                           iosurface:surface plane:plane];
    if (!t)
        nx_oslog_msg("newTextureWithDescriptor:iosurface:plane: failed: fmt=%lu %lux%lu "
                     "mip=%lu type=%lu usage=0x%lx plane=%lu surface=%lux%lu bpr=%zu alloc=%zu",
                     (unsigned long)descriptor.pixelFormat,
                     (unsigned long)descriptor.width, (unsigned long)descriptor.height,
                     (unsigned long)descriptor.mipmapLevelCount,
                     (unsigned long)descriptor.textureType,
                     (unsigned long)descriptor.usage, (unsigned long)plane,
                     surface ? IOSurfaceGetWidth(surface) : (size_t)0,
                     surface ? IOSurfaceGetHeight(surface) : (size_t)0,
                     surface ? IOSurfaceGetBytesPerRow(surface) : (size_t)0,
                     surface ? IOSurfaceGetAllocSize(surface) : (size_t)0);
    return t;
}

- (MTLSizeAndAlign)heapTextureSizeAndAlignWithDescriptor:(MTLTextureDescriptor *)desc
{
    /* 简易线性估算：MPS/SkyLight 的窗口特效会先查询 heap 尺寸。 */
    NSUInteger bpp = nx_mtl_format_bpp(desc.pixelFormat);
    if (!bpp)
        bpp = 4;
    NSUInteger w = desc.width ? desc.width : 1, h = desc.height ? desc.height : 1;
    NSUInteger d = desc.depth ? desc.depth : 1;
    NSUInteger layers = desc.arrayLength ? desc.arrayLength : 1;
    NSUInteger levels = desc.mipmapLevelCount ? desc.mipmapLevelCount : 1;
    NSUInteger row = w * bpp;
    row = (row + 255) & ~(NSUInteger)255;
    NSUInteger size = row;
    if (__builtin_mul_overflow(size, h, &size) || __builtin_mul_overflow(size, d, &size) ||
        __builtin_mul_overflow(size, layers, &size))
        size = 64ull << 20;
    if (levels > 1) {
        /* 所有 mip 级近似 4/3 基础级大小。 */
        if (__builtin_mul_overflow(size, (NSUInteger)4, &size))
            size = 64ull << 20;
        else
            size = (size / 3 + 4095) & ~(NSUInteger)4095;
    }
    size = (size + 4095) & ~(NSUInteger)4095;
    MTLSizeAndAlign r = { size ? size : 4096, 4096 };
    return r;
}

- (MTLSizeAndAlign)heapBufferSizeAndAlignWithLength:(NSUInteger)length
                                            options:(MTLResourceOptions)options
{
    (void)options;
    NSUInteger sz = (length + 4095) & ~(NSUInteger)4095;
    MTLSizeAndAlign r = { sz ? sz : 4096, 4096 };
    return r;
}
- (id<MTLFence>)newFence
{
    NXFence *fence = [NXFence new];
    fence->_device = self;
    return fence;
}

- (id<MTLEvent>)newEvent
{
    NXSharedEvent *ev = [NXSharedEvent new];
    ev->_device = self;
    return ev;
}

- (id<MTLSharedEvent>)newSharedEvent
{
    NXSharedEvent *ev = [NXSharedEvent new];
    ev->_device = self;
    return ev;
}

- (id<MTLSharedEvent>)newSharedEventWithHandle:(MTLSharedEventHandle *)handle error:(NSError **)err
{
    (void)handle;
    return nx_fail(err, @"NativeXe: shared event handles are not supported");
}

- (id<MTLSamplerState>)newSamplerStateWithDescriptor:(MTLSamplerDescriptor *)descriptor
{
    if (!descriptor || descriptor.minFilter > MTLSamplerMinMagFilterLinear ||
        descriptor.magFilter > MTLSamplerMinMagFilterLinear ||
        descriptor.mipFilter > MTLSamplerMipFilterLinear ||
        descriptor.sAddressMode > MTLSamplerAddressModeClampToBorderColor ||
        descriptor.tAddressMode > MTLSamplerAddressModeClampToBorderColor ||
        descriptor.rAddressMode > MTLSamplerAddressModeClampToBorderColor ||
        descriptor.maxAnisotropy < 1 || descriptor.maxAnisotropy > 16 ||
        descriptor.borderColor > MTLSamplerBorderColorOpaqueWhite ||
        descriptor.compareFunction != MTLCompareFunctionNever ||
        descriptor.reductionMode != MTLSamplerReductionModeWeightedAverage ||
        descriptor.supportArgumentBuffers)
        return nil;
    const double lodMin = descriptor.lodMinClamp;
    const double lodMax = descriptor.lodMaxClamp;
    const double lodBias = descriptor.lodBias;
    if (!isfinite(lodMin) || !isfinite(lodMax) || !isfinite(lodBias) ||
        lodMin < 0 || lodMax < lodMin)
        return nil;
    auto clampd = [](double v, double lo, double hi) {
        return (float)(v < lo ? lo : v > hi ? hi : v);
    };
    NXSamplerState *sampler = [NXSamplerState new];
    sampler->_device = self;
    sampler->_label = [descriptor.label copy];
    sampler->_normalized = descriptor.normalizedCoordinates ? YES : NO;
    sampler->_minLinear = descriptor.minFilter == MTLSamplerMinMagFilterLinear;
    sampler->_magLinear = descriptor.magFilter == MTLSamplerMinMagFilterLinear;
    sampler->_mipFilter = (uint8_t)descriptor.mipFilter;
    sampler->_address[0] = (uint8_t)descriptor.sAddressMode;
    sampler->_address[1] = (uint8_t)descriptor.tAddressMode;
    sampler->_address[2] = (uint8_t)descriptor.rAddressMode;
    sampler->_borderColor = (uint8_t)descriptor.borderColor;
    sampler->_maxAnisotropy = (uint8_t)descriptor.maxAnisotropy;
    sampler->_lodMin = clampd(lodMin, 0.0, 14.0);
    sampler->_lodMax = std::max(sampler->_lodMin, clampd(lodMax, 0.0, 14.0));
    sampler->_lodBias = clampd(lodBias, -16.0, 15.996);
    return sampler;
}
static bool nx_blend_factor(MTLBlendFactor factor, bool source, nx_cmd_blend_factor *out)
{
    constexpr nx_cmd_blend_factor factors[] = {
        NX_BLEND_ZERO, NX_BLEND_ONE, NX_BLEND_SRC_COLOR, NX_BLEND_INV_SRC_COLOR,
        NX_BLEND_SRC_ALPHA, NX_BLEND_INV_SRC_ALPHA, NX_BLEND_DST_COLOR, NX_BLEND_INV_DST_COLOR,
        NX_BLEND_DST_ALPHA, NX_BLEND_INV_DST_ALPHA, NX_BLEND_SRC_ALPHA_SATURATE,
        NX_BLEND_CONST_COLOR, NX_BLEND_INV_CONST_COLOR, NX_BLEND_CONST_ALPHA, NX_BLEND_INV_CONST_ALPHA,
        NX_BLEND_SRC1_COLOR, NX_BLEND_INV_SRC1_COLOR, NX_BLEND_SRC1_ALPHA, NX_BLEND_INV_SRC1_ALPHA
    };
    static_assert(sizeof(factors) / sizeof(*factors) == MTLBlendFactorOneMinusSource1Alpha + 1);
    if (factor == MTLBlendFactorUnspecialized) {
        *out = source ? NX_BLEND_ONE : NX_BLEND_ZERO;
        return true;
    }
    if (factor >= sizeof(factors) / sizeof(*factors) ||
        (!source && factor == MTLBlendFactorSourceAlphaSaturated))
        return false;
    *out = factors[factor];
    return true;
}

static bool nx_blend_attachment(MTLRenderPipelineColorAttachmentDescriptor *ca, nx_cmd_blend *blend)
{
    const MTLColorWriteMask mask = ca.writeMask == MTLColorWriteMaskUnspecialized
        ? MTLColorWriteMaskAll : ca.writeMask;
    if (mask & ~MTLColorWriteMaskAll)
        return false;
    blend->disable_mask = (!(mask & MTLColorWriteMaskRed) << 0) |
                          (!(mask & MTLColorWriteMaskGreen) << 1) |
                          (!(mask & MTLColorWriteMaskBlue) << 2) |
                          (!(mask & MTLColorWriteMaskAlpha) << 3);
    blend->enabled = ca.blendingEnabled;
    if (!blend->enabled)
        return true;
    constexpr nx_cmd_blend_op ops[] = {
        NX_BLEND_ADD, NX_BLEND_SUBTRACT, NX_BLEND_REVERSE_SUBTRACT,
        NX_BLEND_MIN, NX_BLEND_MAX, NX_BLEND_ADD
    };
    static_assert(sizeof(ops) / sizeof(*ops) == MTLBlendOperationUnspecialized + 1);
    if (ca.rgbBlendOperation >= sizeof(ops) / sizeof(*ops) ||
        ca.alphaBlendOperation >= sizeof(ops) / sizeof(*ops))
        return false;
    blend->rgb_op = ops[ca.rgbBlendOperation];
    blend->alpha_op = ops[ca.alphaBlendOperation];
    return nx_blend_factor(ca.sourceRGBBlendFactor, true, &blend->src_rgb) &&
           nx_blend_factor(ca.destinationRGBBlendFactor, false, &blend->dst_rgb) &&
           nx_blend_factor(ca.sourceAlphaBlendFactor, true, &blend->src_alpha) &&
           nx_blend_factor(ca.destinationAlphaBlendFactor, false, &blend->dst_alpha);
}

- (id<MTLRenderPipelineState>)newRenderPipelineStateWithDescriptor:(MTLRenderPipelineDescriptor *)descriptor
                                                              error:(NSError **)err
{
    if (!descriptor)
        return nx_fail(err, @"NativeXe: nil render pipeline descriptor");
    id<MTLFunction> vf = descriptor.vertexFunction;
    id<MTLFunction> ff = descriptor.fragmentFunction;
    if (!ff && descriptor.rasterizationEnabled && [vf isKindOfClass:[NXFunction class]] && vf.device == self) {
        /* 仅写深度/模板的管线（如 RenderBox path_edges_vertex, sfmt=Stencil8, ca0.mask=0）：
         * 合成并缓存一个无副作用的空片元函数，让光栅化照常执行。 */
        static NSMutableDictionary<NSValue *, id<MTLFunction>> *s_empty_fs = nil;
        static os_unfair_lock s_empty_fs_lock = OS_UNFAIR_LOCK_INIT;
        os_unfair_lock_lock(&s_empty_fs_lock);
        if (!s_empty_fs)
            s_empty_fs = [NSMutableDictionary new];
        NSValue *devKey = [NSValue valueWithPointer:(__bridge const void *)self];
        id<MTLFunction> cached = s_empty_fs[devKey];
        os_unfair_lock_unlock(&s_empty_fs_lock);
        if (!cached) {
            NSError *ee = nil;
            NSString *src = @"#include <metal_stdlib>\nusing namespace metal;\n"
                             "fragment float4 nx_empty_fs() { return float4(0.0); }\n";
            id<MTLLibrary> elib = [self newLibraryWithSource:src options:nil error:&ee];
            cached = elib ? [elib newFunctionWithName:@"nx_empty_fs"] : nil;
            if (cached) {
                os_unfair_lock_lock(&s_empty_fs_lock);
                s_empty_fs[devKey] = cached;
                os_unfair_lock_unlock(&s_empty_fs_lock);
            }
        }
        ff = cached;
    }
    if (![vf isKindOfClass:[NXFunction class]] || ![ff isKindOfClass:[NXFunction class]] ||
        vf.device != self || ff.device != self) {
        static uint32_t s_flog = 0;
        if (__atomic_fetch_add(&s_flog, 1, __ATOMIC_RELAXED) < 16) {
            nx_oslog_msg("foreign-fn: vf=%s(%s dev=%p) ff=%s(%s dev=%p) self=%p",
                         vf ? (vf.name.UTF8String ?: "?") : "nil",
                         vf ? class_getName([vf class]) : "-",
                         vf ? (__bridge void *)vf.device : NULL,
                         ff ? (ff.name.UTF8String ?: "?") : "nil",
                         ff ? class_getName([ff class]) : "-",
                         ff ? (__bridge void *)ff.device : NULL,
                         (__bridge void *)self);
        }
        return nx_fail(err, @"NativeXe: vertex/fragment function is not from this device");
    }
    MTLRenderPipelineColorAttachmentDescriptor *ca = descriptor.colorAttachments[0];
    MTLPixelFormat fmt = ca ? ca.pixelFormat : MTLPixelFormatInvalid;
    if (!nx_mtl_format_renderable(fmt))
        return nx_fail(err, [NSString stringWithFormat:@"NativeXe: unsupported pipeline color format %lu",
                             (unsigned long)fmt]);
    if (descriptor.rasterSampleCount != 1 ||
        descriptor.alphaToCoverageEnabled || descriptor.alphaToOneEnabled ||
        !descriptor.rasterizationEnabled)
        return nx_fail(err, @"NativeXe: unsupported render pipeline configuration");
    const MTLPixelFormat depthFmt = descriptor.depthAttachmentPixelFormat;
    const MTLPixelFormat stencilFmt = descriptor.stencilAttachmentPixelFormat;
    const bool depthOk = depthFmt == MTLPixelFormatInvalid ||
                         depthFmt == MTLPixelFormatDepth32Float ||
                         depthFmt == MTLPixelFormatDepth16Unorm ||
                         depthFmt == MTLPixelFormatDepth32Float_Stencil8 ||
                         depthFmt == MTLPixelFormatDepth24Unorm_Stencil8;
    const bool stencilOk = stencilFmt == MTLPixelFormatInvalid ||
                           stencilFmt == MTLPixelFormatStencil8 ||
                           stencilFmt == MTLPixelFormatDepth32Float_Stencil8 ||
                           stencilFmt == MTLPixelFormatDepth24Unorm_Stencil8;
    const bool depthCombined = depthFmt == MTLPixelFormatDepth32Float_Stencil8 ||
                               depthFmt == MTLPixelFormatDepth24Unorm_Stencil8;
    const bool stencilCombined = stencilFmt == MTLPixelFormatDepth32Float_Stencil8 ||
                                 stencilFmt == MTLPixelFormatDepth24Unorm_Stencil8;
    if (!depthOk || !stencilOk ||
        (depthCombined && depthFmt != stencilFmt) ||
        (stencilCombined && depthFmt != stencilFmt))
        return nx_fail(err, @"NativeXe: unsupported or mismatched depth/stencil attachment format");
    MTLRenderPipelineColorAttachmentDescriptor *ca1 = descriptor.colorAttachments[1];
    const bool hasActiveCA1 = ca1 && ca1.pixelFormat != MTLPixelFormatInvalid &&
                              ca1.writeMask != MTLColorWriteMaskNone;
    if (hasActiveCA1 && !nx_mtl_format_renderable(ca1.pixelFormat))
        return nx_fail(err, [NSString stringWithFormat:@"NativeXe: unsupported pipeline color[1] format %lu",
                             (unsigned long)ca1.pixelFormat]);
    for (NSUInteger i = 2; i < 8; i++) {
        MTLRenderPipelineColorAttachmentDescriptor *extra = descriptor.colorAttachments[i];
        if (extra && extra.pixelFormat != MTLPixelFormatInvalid &&
            extra.writeMask != MTLColorWriteMaskNone)
            return nx_fail(err, @"NativeXe: only color attachments 0..1 are supported");
    }

    NXRenderPipelineState *ps = [NXRenderPipelineState new];
    if (!nx_blend_attachment(ca, &ps->_blend)) {
        static uint32_t s_blog = 0;
        if (__atomic_fetch_add(&s_blog, 1, __ATOMIC_RELAXED) < 16)
            nx_oslog_msg("bad-blend[0]: fmt=%lu mask=0x%lx en=%d op=%lu/%lu rgb=%lu,%lu a=%lu,%lu",
                         (unsigned long)fmt, (unsigned long)ca.writeMask, (int)ca.blendingEnabled,
                         (unsigned long)ca.rgbBlendOperation, (unsigned long)ca.alphaBlendOperation,
                         (unsigned long)ca.sourceRGBBlendFactor, (unsigned long)ca.destinationRGBBlendFactor,
                         (unsigned long)ca.sourceAlphaBlendFactor, (unsigned long)ca.destinationAlphaBlendFactor);
        return nx_fail(err, @"NativeXe: unsupported color write mask or blend configuration");
    }
    if (hasActiveCA1) {
        if (!nx_blend_attachment(ca1, &ps->_blend1)) {
            static uint32_t s_blog1 = 0;
            if (__atomic_fetch_add(&s_blog1, 1, __ATOMIC_RELAXED) < 16)
                nx_oslog_msg("bad-blend[1]: fmt=%lu mask=0x%lx en=%d op=%lu/%lu rgb=%lu,%lu a=%lu,%lu",
                             (unsigned long)ca1.pixelFormat, (unsigned long)ca1.writeMask, (int)ca1.blendingEnabled,
                             (unsigned long)ca1.rgbBlendOperation, (unsigned long)ca1.alphaBlendOperation,
                             (unsigned long)ca1.sourceRGBBlendFactor, (unsigned long)ca1.destinationRGBBlendFactor,
                             (unsigned long)ca1.sourceAlphaBlendFactor, (unsigned long)ca1.destinationAlphaBlendFactor);
            return nx_fail(err, @"NativeXe: unsupported color[1] write mask or blend configuration");
        }
        ps->_pixelFormat1 = ca1.pixelFormat;
    } else {
        ps->_blend1.disable_mask = 0xf;
        ps->_pixelFormat1 = MTLPixelFormatInvalid;
    }
    ps->_device = self;
    ps->_vertexFunction = (NXFunction *)vf;
    ps->_fragmentFunction = (NXFunction *)ff;
    {
        MTLLinkedFunctions *vl = descriptor.vertexLinkedFunctions;
        MTLLinkedFunctions *fl = descriptor.fragmentLinkedFunctions;
        NSMutableArray *va = [NSMutableArray array], *fa = [NSMutableArray array];
        for (id f in vl.functions) [va addObject:f];
        for (id f in vl.privateFunctions) [va addObject:f];
        for (NSArray *g in vl.groups.allValues)
            if ([g isKindOfClass:[NSArray class]]) [va addObjectsFromArray:g];
        for (id f in fl.functions) [fa addObject:f];
        for (id f in fl.privateFunctions) [fa addObject:f];
        for (NSArray *g in fl.groups.allValues)
            if ([g isKindOfClass:[NSArray class]]) [fa addObjectsFromArray:g];
        for (NSArray *arr in @[va, fa]) {
            for (id f in arr) {
                if (![f isKindOfClass:[NXFunction class]])
                    nx_oslog_msg("render pipeline: linked function '%s' is %s (not NXFunction)",
                                 [[f name] UTF8String] ?: "?", class_getName([f class]));
            }
        }
        ps->_vertexLinked = va.count ? [va copy] : nil;
        ps->_fragmentLinked = fa.count ? [fa copy] : nil;
    }
    ps->_pixelFormat = fmt;
    ps->_depthFormat = depthFmt;
    ps->_stencilFormat = stencilFmt;
    ps->_label = [descriptor.label copy];
    if ([ps nx_compileWithError:err] != 0)
        return nil;
    if ((ps->_fs_bin.ps.computed_depth_mode || ps->_fs_bin.ps.computed_stencil) &&
        ((ps->_fs_bin.ps.computed_depth_mode && depthFmt == MTLPixelFormatInvalid) ||
         (ps->_fs_bin.ps.computed_stencil && stencilFmt == MTLPixelFormatInvalid))) {
        return nx_fail(err, @"NativeXe: fragment shader writes depth/stencil without a matching attachment format");
    }
    const nx_vs_meta &vsm = ps->_vs_bin.vs;
    if (vsm.input_count) {
        MTLVertexDescriptor *vertex = descriptor.vertexDescriptor;
        if (!vertex || vsm.input_count > NX_CMD_MAX_VERTEX_ATTRIBUTES)
            return nx_fail(err, @"NativeXe: missing vertex descriptor or too many vertex inputs");
        ps->_vertexBufferCount = 0;
        for (unsigned slot = 0; slot < vsm.input_count; slot++) {
            const unsigned loc = vsm.input_metal_index[slot];
            MTLVertexAttributeDescriptor *attr = vertex.attributes[loc];
            if (!attr)
                return nx_fail(err, [NSString stringWithFormat:
                    @"NativeXe: missing vertex attribute descriptor at %u", loc]);
            const NSUInteger bufferIndex = attr.bufferIndex;
            if (bufferIndex >= NX_MAX_RENDER_BUFFERS)
                return nx_fail(err, [NSString stringWithFormat:
                    @"NativeXe: vertex input buffer index %lu out of range at attribute %u",
                    (unsigned long)bufferIndex, loc]);
            uint32_t vbSlot = UINT32_MAX;
            for (uint32_t bi = 0; bi < ps->_vertexBufferCount; bi++) {
                if (ps->_vertexBufferMetalIndices[bi] == bufferIndex) {
                    vbSlot = bi;
                    break;
                }
            }
            if (vbSlot == UINT32_MAX) {
                if (ps->_vertexBufferCount >= NX_CMD_MAX_VERTEX_BUFFERS)
                    return nx_fail(err, @"NativeXe: too many vertex buffers");
                MTLVertexBufferLayoutDescriptor *layout = vertex.layouts[bufferIndex];
                const BOOL perVertex = layout && layout.stepFunction == MTLVertexStepFunctionPerVertex &&
                                       layout.stepRate == 1;
                const BOOL perInstance = layout && layout.stepFunction == MTLVertexStepFunctionPerInstance &&
                                         layout.stepRate >= 1 && layout.stepRate <= 0x7fffffffu;
                if (!layout || (!perVertex && !perInstance) ||
                    layout.stride == 0 || layout.stride > 4095)
                    return nx_fail(err, [NSString stringWithFormat:
                        @"NativeXe: unsupported vertex layout at buffer(%lu): stride=%lu step=%lu rate=%lu (attr=%u fmt=%lu off=%lu)",
                        (unsigned long)bufferIndex, (unsigned long)layout.stride,
                        (unsigned long)layout.stepFunction, (unsigned long)layout.stepRate,
                        loc, (unsigned long)attr.format, (unsigned long)attr.offset]);
                vbSlot = ps->_vertexBufferCount++;
                ps->_vertexBufferMetalIndices[vbSlot] = bufferIndex;
                ps->_vertexBufferStrides[vbSlot] = (uint32_t)layout.stride;
                ps->_vertexBufferStepRates[vbSlot] = perInstance ? (uint32_t)layout.stepRate : 0u;
            }
            const nx_cmd_vertex_format format = nx_vertex_format(attr.format);
            const NSUInteger size = nx_cmd_vertex_format_size(format);
            const NSUInteger align = 1; /* the vertex fetcher reads any byte offset */
            if (!size) {
                return nx_fail(err, [NSString stringWithFormat:
                    @"NativeXe: unsupported vertex format %lu at attribute %u (buf=%lu off=%lu)",
                    (unsigned long)attr.format, loc, (unsigned long)bufferIndex, (unsigned long)attr.offset]);
            }
            const uint32_t stride = ps->_vertexBufferStrides[vbSlot];
            if (attr.offset > 2047 || attr.offset % align != 0 || attr.offset + size > stride)
                return nx_fail(err, [NSString stringWithFormat:
                    @"NativeXe: unsupported vertex attribute layout at %u: buf=%lu fmt=%lu off=%lu size=%lu align=%lu stride=%u",
                    loc, (unsigned long)bufferIndex, (unsigned long)attr.format,
                    (unsigned long)attr.offset, (unsigned long)size, (unsigned long)align, stride]);
            ps->_vertexAttributes[loc] = { (uint32_t)attr.offset, format, (uint8_t)vbSlot };
        }
    }
    return ps;
}

- (id<MTLRenderPipelineState>)newRenderPipelineStateWithDescriptor:(MTLRenderPipelineDescriptor *)descriptor
                                                           options:(MTLPipelineOption)options
                                                        reflection:(MTLAutoreleasedRenderPipelineReflection *)reflection
                                                             error:(NSError **)err
{
    /* RenderBox（iconservicesagent / System Settings / Spotlight）走 4 参数版本；
     * 不实现会落进 _MTLDevice 父类静默返回 nil 且 *err=nil，导致所有 RenderBox 绘制变成全透明。 */
    (void)options;
    if (reflection)
        *reflection = nil;
    return [self newRenderPipelineStateWithDescriptor:descriptor error:err];
}

- (void)newRenderPipelineStateWithDescriptor:(MTLRenderPipelineDescriptor *)descriptor
                           completionHandler:(MTLNewRenderPipelineStateCompletionHandler)completionHandler
{
    MTLRenderPipelineDescriptor *descCopy = [descriptor copy];
    MTLNewRenderPipelineStateCompletionHandler cb = [completionHandler copy];
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        NSError *e = nil;
        id<MTLRenderPipelineState> ps = [self newRenderPipelineStateWithDescriptor:descCopy error:&e];
        if (cb)
            cb(ps, e);
    });
}

- (void)newRenderPipelineStateWithDescriptor:(MTLRenderPipelineDescriptor *)descriptor
                                     options:(MTLPipelineOption)options
                           completionHandler:(MTLNewRenderPipelineStateWithReflectionCompletionHandler)completionHandler
{
    MTLRenderPipelineDescriptor *descCopy = [descriptor copy];
    MTLNewRenderPipelineStateWithReflectionCompletionHandler cb = [completionHandler copy];
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        NSError *e = nil;
        id<MTLRenderPipelineState> ps = [self newRenderPipelineStateWithDescriptor:descCopy
                                                                           options:options
                                                                        reflection:NULL
                                                                             error:&e];
        if (cb)
            cb(ps, nil, e);
    });
}

- (NXRenderPipelineState *)nx_clearPipelineWithColorFormat:(MTLPixelFormat)colorFormat
                                                writeColor:(BOOL)writeColor
                                                     color:(MTLClearColor)color
                                               depthFormat:(MTLPixelFormat)depthFormat
                                                writeDepth:(BOOL)writeDepth
                                                clearDepth:(float)depthValue
                                             stencilFormat:(MTLPixelFormat)stencilFormat
                                              writeStencil:(BOOL)writeStencil
                                            clearStencil:(uint8_t)stencilValue
                                                     error:(NSError **)err
{
    if (!nx_mtl_format_renderable(colorFormat))
        return nx_fail(err, @"NativeXe: unsupported clear format");
    if ((writeDepth && depthFormat == MTLPixelFormatInvalid) ||
        (writeStencil && stencilFormat == MTLPixelFormatInvalid))
        return nx_fail(err, @"NativeXe: clear writes an absent depth/stencil attachment");
    if (!_clearPipelineCache)
        _clearPipelineCache = [NSMutableDictionary new];

    const float c[4] = { (float)color.red, (float)color.green,
                         (float)color.blue, (float)color.alpha };
    uint32_t bits[4] = {};
    memcpy(bits, c, sizeof(bits));
    uint32_t dbits = 0;
    memcpy(&dbits, &depthValue, sizeof(dbits));
    struct ClearFastKey {
        uint64_t colorFmt, depthFmt, stencilFmt;
        uint32_t bits[4], dbits;
        uint8_t flags, stencilVal;
        bool operator==(const ClearFastKey &o) const {
            return colorFmt == o.colorFmt && depthFmt == o.depthFmt &&
                   stencilFmt == o.stencilFmt && dbits == o.dbits &&
                   flags == o.flags && stencilVal == o.stencilVal &&
                   bits[0] == o.bits[0] && bits[1] == o.bits[1] &&
                   bits[2] == o.bits[2] && bits[3] == o.bits[3];
        }
    };
    const ClearFastKey fkey = {
        (uint64_t)colorFormat, (uint64_t)depthFormat, (uint64_t)stencilFormat,
        { bits[0], bits[1], bits[2], bits[3] }, dbits,
        (uint8_t)((writeColor ? 1u : 0u) | (writeDepth ? 2u : 0u) | (writeStencil ? 4u : 0u)),
        stencilValue
    };
    static struct {
        NXDevice *dev;
        ClearFastKey key;
        __unsafe_unretained NXRenderPipelineState *ps;
    } fast[8] = {};
    for (unsigned i = 0; i < 8; i++) {
        if (fast[i].dev == self && fast[i].ps && fast[i].key == fkey)
            return fast[i].ps;
    }
    NSString *key = [NSString stringWithFormat:@"%lu:%d:%08x%08x%08x%08x:%lu:%d:%08x:%lu:%d:%u",
                     (unsigned long)colorFormat, writeColor ? 1 : 0,
                     bits[0], bits[1], bits[2], bits[3],
                     (unsigned long)depthFormat, writeDepth ? 1 : 0, dbits,
                     (unsigned long)stencilFormat, writeStencil ? 1 : 0,
                     (unsigned)stencilValue];
    NXRenderPipelineState *cached = _clearPipelineCache[key];
    if (cached) {
        static unsigned nextSlot = 0;
        fast[nextSlot++ & 7u] = { self, fkey, cached };
        return cached;
    }

    NSMutableString *src = [NSMutableString stringWithFormat:
        @"#include <metal_stdlib>\n"
         "using namespace metal;\n"
         "struct NxClearVsOut { float4 pos [[position]]; };\n"
         "vertex NxClearVsOut nx_clear_vs(uint vid [[vertex_id]]) {\n"
         "    float2 p = float2((vid == 1) ? 3.0 : -1.0, (vid == 2) ? 3.0 : -1.0);\n"
         "    NxClearVsOut o; o.pos = float4(p, 0.0, 1.0); return o;\n"
         "}\n"];
    if (!writeDepth && !writeStencil) {
        [src appendFormat:@"fragment float4 nx_clear_fs() {\n"
                          "    return float4(%.9g, %.9g, %.9g, %.9g);\n"
                          "}\n", c[0], c[1], c[2], c[3]];
    } else {
        [src appendString:@"struct NxClearOut { float4 color [[color(0)]];"];
        if (writeDepth)
            [src appendString:@" float depth [[depth(any)]];"];
        if (writeStencil)
            [src appendString:@" uint stencil [[stencil]];"];
        [src appendString:@" };\n"];
        [src appendFormat:@"fragment NxClearOut nx_clear_fs() {\n"
                          "    NxClearOut o; o.color = float4(%.9g, %.9g, %.9g, %.9g);",
         c[0], c[1], c[2], c[3]];
        if (writeDepth)
            [src appendFormat:@" o.depth = %.9g;", depthValue];
        if (writeStencil)
            [src appendFormat:@" o.stencil = %uu;", (unsigned)stencilValue];
        [src appendString:@" return o;\n}\n"];
    }

    NSError *e = nil;
    id<MTLLibrary> lib = [self newLibraryWithSource:src options:nil error:&e];
    if (!lib)
        return nx_fail(err, [NSString stringWithFormat:@"NativeXe: clear shader compile failed: %@",
                             e ? e.localizedDescription : @"?"]);
    id<MTLFunction> vf = [lib newFunctionWithName:@"nx_clear_vs"];
    id<MTLFunction> ff = [lib newFunctionWithName:@"nx_clear_fs"];
    if (![vf isKindOfClass:[NXFunction class]] || ![ff isKindOfClass:[NXFunction class]])
        return nx_fail(err, @"NativeXe: clear library missing entry points");

    MTLRenderPipelineDescriptor *desc = [MTLRenderPipelineDescriptor new];
    desc.vertexFunction = vf;
    desc.fragmentFunction = ff;
    desc.colorAttachments[0].pixelFormat = colorFormat;
    if (!writeColor)
        desc.colorAttachments[0].writeMask = 0;
    desc.depthAttachmentPixelFormat = depthFormat;
    desc.stencilAttachmentPixelFormat = stencilFormat;
    id<MTLRenderPipelineState> state = [self newRenderPipelineStateWithDescriptor:desc error:err];
    if (!state)
        return nil;
    NXRenderPipelineState *ps = (NXRenderPipelineState *)state;
    ps->_label = @"NativeXe clear";
    _clearPipelineCache[key] = ps;
    {
        static unsigned nextSlot = 0;
        fast[nextSlot++ & 7u] = { self, fkey, ps };
    }
    return ps;
}

- (id<MTLDepthStencilState>)newDepthStencilStateWithDescriptor:(MTLDepthStencilDescriptor *)descriptor
{
    if (!descriptor)
        return nil;
    auto map_stencil = [](MTLStencilDescriptor *src, nx_cmd_stencil_face *dst) {
        if (!src)
            return false;
        dst->compare = (uint8_t)src.stencilCompareFunction;
        dst->fail = (uint8_t)src.stencilFailureOperation;
        dst->depth_fail = (uint8_t)src.depthFailureOperation;
        dst->pass = (uint8_t)src.depthStencilPassOperation;
        dst->read_mask = (uint8_t)(src.readMask & 0xffu);
        dst->write_mask = (uint8_t)(src.writeMask & 0xffu);
        return dst->compare < NX_CMP_COUNT && dst->fail < NX_STENCIL_OP_COUNT &&
               dst->depth_fail < NX_STENCIL_OP_COUNT && dst->pass < NX_STENCIL_OP_COUNT;
    };
    NXDepthStencilState *ds = [NXDepthStencilState new];
    ds->_device = self;
    ds->_label = [descriptor.label copy];
    ds->_depth_compare = (uint8_t)descriptor.depthCompareFunction;
    ds->_depth_write = descriptor.depthWriteEnabled ? YES : NO;
    MTLStencilDescriptor *front = descriptor.frontFaceStencil;
    MTLStencilDescriptor *back = descriptor.backFaceStencil;
    nx_cmd_stencil_face f{}, b{};
    if (!map_stencil(front, &f) || !map_stencil(back, &b) ||
        ds->_depth_compare >= NX_CMP_COUNT)
        return nil;
    ds->_front = f;
    ds->_back = b;
    ds->_double_sided = !(front == back ||
        (f.compare == b.compare && f.fail == b.fail && f.depth_fail == b.depth_fail &&
         f.pass == b.pass && f.read_mask == b.read_mask && f.write_mask == b.write_mask));
    return ds;
}

@end

@implementation NXFence

+ (BOOL)resolveInstanceMethod:(SEL)sel
{
    if (nx_install_protocol_stub(self, @protocol(MTLFence), sel))
        return YES;
    if (nx_install_catchall_stub(self, sel))
        return YES;
    return [super resolveInstanceMethod:sel];
}

- (id<MTLDevice>)device { return _device; }
- (NSString *)label { return _label; }
- (void)setLabel:(NSString *)label { _label = [label copy]; }

@end

@implementation NXDepthStencilState

+ (BOOL)resolveInstanceMethod:(SEL)sel
{
    if (nx_install_protocol_stub(self, @protocol(MTLDepthStencilState), sel))
        return YES;
    if (nx_install_catchall_stub(self, sel))
        return YES;
    return [super resolveInstanceMethod:sel];
}

- (id<MTLDevice>)device { return _device; }
- (NSString *)label { return _label; }
- (void)setLabel:(NSString *)label { _label = [label copy]; }

@end

static bool nx_fc_type_info(NSUInteger dataType, uint32_t *outType, uint32_t *outSize)
{
    struct Family {
        NSUInteger base;
        uint32_t fc_base;
        uint32_t elem_bytes;
    };
    static const Family families[] = {
        { MTLDataTypeBool,   1, 1 },
        { MTLDataTypeChar,   2, 1 },
        { MTLDataTypeUChar,  3, 1 },
        { MTLDataTypeShort,  4, 2 },
        { MTLDataTypeUShort, 5, 2 },
        { MTLDataTypeInt,    6, 4 },
        { MTLDataTypeUInt,   7, 4 },
        { MTLDataTypeFloat,  8, 4 },
        { MTLDataTypeHalf,   9, 2 },
        { MTLDataTypeLong,  10, 8 },
        { MTLDataTypeULong, 11, 8 },
    };
    for (const Family &f : families) {
        if (dataType >= f.base && dataType <= f.base + 3) {
            const uint32_t comps = (uint32_t)(dataType - f.base) + 1;
            *outType = f.fc_base | (comps > 1 ? (comps << 8) : 0);
            *outSize = f.elem_bytes * comps;
            return true;
        }
    }
    return false;
}

static NSArray *nx_copy_private_constant_array(id cv, NSString *methodName)
{
    SEL sel = NSSelectorFromString(methodName);
    if (!cv || ![cv respondsToSelector:sel])
        return nil;
    id (*fn)(id, SEL) = (id (*)(id, SEL))(void *)[cv methodForSelector:sel];
    id result = fn(cv, sel);
    return (NSArray *)CFBridgingRelease((__bridge CFTypeRef)result);
}

static bool nx_fc_read_element(id v, uint32_t *index, uint32_t *type, uint32_t *size,
                               uint8_t *data, NSString **name)
{
    const uint8_t *base = (const uint8_t *)(__bridge void *)v;
    Ivar it = class_getInstanceVariable([v class], "_dataType");
    Ivar idata = class_getInstanceVariable([v class], "_data");
    if (!it || !idata) {
        nx_oslog_msg("function constant: class %s has no _dataType/_data ivars",
                     class_getName([v class]));
        return false;
    }
    const NSUInteger dataType = *(const NSUInteger *)(base + ivar_getOffset(it));
    const void *payload = *(const void *const *)(base + ivar_getOffset(idata));
    uint32_t fcType = 0, byteSize = 0;
    if (!payload || !nx_fc_type_info(dataType, &fcType, &byteSize) ||
        byteSize > 32) {
        nx_oslog_msg("function constant: unsupported element (dataType=%lu payload=%p)",
                     (unsigned long)dataType, payload);
        return false;
    }
    if (name) {
        Ivar ni = class_getInstanceVariable([v class], "_name");
        if (!ni)
            return false;
        id n = object_getIvar(v, ni);
        if (![n isKindOfClass:[NSString class]])
            return false;
        *name = (NSString *)n;
    } else {
        Ivar ii = class_getInstanceVariable([v class], "_index");
        if (!ii)
            return false;
        *index = (uint32_t)*(const NSUInteger *)(base + ivar_getOffset(ii));
    }
    *type = fcType;
    *size = byteSize;
    memcpy(data, payload, byteSize);
    return true;
}

static int nx_function_set_constants(NXFunction *fn, MTLFunctionConstantValues *cv,
                                     NSError **err)
{
    if (!cv)
        return 0;
    nx_air_module *mod = fn->_library ? fn->_library->_module : NULL;
    const size_t count = nx_air_function_constant_list(mod, fn->_index, NULL, 0);
    size_t alloc_count = count ? count : 64;
    std::vector<nx_air_func_constant_info> infos(alloc_count);
    const size_t got = nx_air_function_constant_list(mod, fn->_index, infos.data(), infos.size());
    infos.resize(got);

    nx_log_msg("function '%s': %zu declared constant(s), named=%lu indexed=%lu",
                 fn->_name.UTF8String ?: "?", count,
                 (unsigned long)[nx_copy_private_constant_array(cv, @"newNamedConstantArray") count],
                 (unsigned long)[nx_copy_private_constant_array(cv, @"newIndexedConstantArray") count]);
    fn->_constantValues = [cv copy];
    NSMutableDictionary<NSString *, NSNumber *> *names = [NSMutableDictionary dictionary];
    for (const nx_air_func_constant_info &info : infos) {
        if (info.name[0])
            names[[NSString stringWithUTF8String:info.name]] = @(info.index);
    }

    std::map<uint32_t, nx_air_func_constant> values;
    NSArray *named = nx_copy_private_constant_array(cv, @"newNamedConstantArray");
    for (id v in named) {
        uint32_t type = 0, size = 0;
        uint8_t data[32] = {};
        NSString *name = nil;
        if (!nx_fc_read_element(v, NULL, &type, &size, data, &name)) {
            nx_fail(err, @"NativeXe: unsupported named function constant type");
            return -EINVAL;
        }
        NSNumber *idx = names[name];
        if (!idx)
            continue;
        nx_air_func_constant fc{};
        fc.index = (uint32_t)idx.unsignedIntValue;
        fc.type = type;
        fc.size = size;
        memcpy(fc.data, data, size);
        values[fc.index] = fc;
    }
    NSArray *indexed = nx_copy_private_constant_array(cv, @"newIndexedConstantArray");
    for (id v in indexed) {
        uint32_t index = 0, type = 0, size = 0;
        uint8_t data[32] = {};
        if (!nx_fc_read_element(v, &index, &type, &size, data, NULL)) {
            nx_fail(err, @"NativeXe: unsupported indexed function constant type");
            return -EINVAL;
        }
        nx_air_func_constant fc{};
        fc.index = index;
        fc.type = type;
        fc.size = size;
        memcpy(fc.data, data, size);
        values[index] = fc;
    }

    if (!values.empty()) {
        NSMutableData *blob = [NSMutableData dataWithLength:values.size() * sizeof(nx_air_func_constant)];
        nx_air_func_constant *dst = (nx_air_func_constant *)blob.mutableBytes;
        size_t n = 0;
        for (const auto &entry : values)
            dst[n++] = entry.second;
        fn->_funcConstants = [blob copy];
        fn->_funcConstantCount = (uint32_t)values.size();
        nx_log_msg("function '%s': %u function constant(s)", fn->_name.UTF8String,
                   fn->_funcConstantCount);
    }
    return 0;
}

@implementation NXLibrary

+ (BOOL)resolveInstanceMethod:(SEL)sel
{
    if (nx_install_protocol_stub(self, @protocol(MTLLibrary), sel))
        return YES;
    if (nx_install_catchall_stub(self, sel))
        return YES;
    return [super resolveInstanceMethod:sel];
}

- (void)dealloc
{
    if (_module)
        nx_air_module_destroy(_module);
    _module = NULL;
}

- (NSString *)label { return _label; }
- (void)setLabel:(NSString *)label { _label = [label copy]; }
- (id<MTLDevice>)device { return _device; }
- (MTLLibraryType)type { return MTLLibraryTypeExecutable; }
- (MTLLanguageVersion)languageVersion { return MTLLanguageVersion2_4; }

- (NSArray<NSString *> *)functionNames
{
    size_t n = nx_air_function_count(_module);
    NSMutableArray<NSString *> *a = [NSMutableArray arrayWithCapacity:n];
    for (size_t i = 0; i < n; i++) {
        const char *s = nx_air_function_name(_module, i);
        if (s)
            [a addObject:[NSString stringWithUTF8String:s]];
    }
    return a;
}

- (NSArray<NSString *> *)externFunctionNames
{
    return @[];
}

- (id<MTLFunction>)newFunctionWithName:(NSString *)functionName
{
    if (!functionName)
        return nil;
    size_t n = nx_air_function_count(_module);
    for (size_t i = 0; i < n; i++) {
        const char *s = nx_air_function_name(_module, i);
        if (!s || strcmp(s, functionName.UTF8String) != 0)
            continue;
        NXFunction *fn = [NXFunction new];
        fn->_library = self;
        fn->_index = i;
        fn->_name = [functionName copy];
        nx_air_stage st = nx_air_function_stage(_module, i);
        fn->_type = (st == NX_AIR_STAGE_VERTEX) ? MTLFunctionTypeVertex
                 : (st == NX_AIR_STAGE_FRAGMENT) ? MTLFunctionTypeFragment
                                                 : MTLFunctionTypeKernel;
        return fn;
    }
    return nil;
}

- (id<MTLFunction>)newFunctionWithName:(NSString *)name constantValues:(MTLFunctionConstantValues *)constantValues
                                 error:(NSError **)err
{
    if (err)
        *err = nil;
    id<MTLFunction> fn = [self newFunctionWithName:name];
    if (!fn) {
        nx_log_msg("newFunctionWithName:constantValues: '%s' not found in library",
                   name.UTF8String ?: "?");
        if (err) {
            *err = [NSError errorWithDomain:@"NXErrorDomain" code:1
                                   userInfo:@{ NSLocalizedDescriptionKey:
                                       [NSString stringWithFormat:@"function not found: %@", name] }];
        }
        return nil;
    }
    if (nx_function_set_constants((NXFunction *)fn, constantValues, err) != 0) {
        nx_oslog_msg("newFunctionWithName:constantValues: '%s' constant extraction failed",
                     name.UTF8String ?: "?");
        return nil;
    }
    nx_log_msg("newFunctionWithName:constantValues: '%s' -> %u constant(s)",
               name.UTF8String ?: "?", ((NXFunction *)fn)->_funcConstantCount);
    return fn;
}

- (id<MTLFunction>)newFunctionWithDescriptor:(id)descriptor error:(NSError **)err
{
    if (err)
        *err = nil;
    if (!descriptor)
        return nx_fail(err, @"NativeXe: nil function descriptor");
    NSString *name = [descriptor respondsToSelector:@selector(name)] ? [descriptor name] : nil;
    id cv = [descriptor respondsToSelector:@selector(constantValues)] ? [descriptor constantValues] : nil;
    NSString *specialized = [descriptor respondsToSelector:@selector(specializedName)]
        ? [descriptor specializedName] : nil;
    nx_log_msg("newFunctionWithDescriptor: class=%s name=%s specialized=%s constants=%d",
               class_getName([descriptor class]), name.UTF8String ?: "?",
               specialized.UTF8String ?: "-", cv != nil);
    if (![name isKindOfClass:[NSString class]] || !name.length)
        return nx_fail(err, @"NativeXe: function descriptor has no name");
    id<MTLFunction> fn = nil;
    if (cv)
        fn = [self newFunctionWithName:name constantValues:(MTLFunctionConstantValues *)cv error:err];
    else {
        fn = [self newFunctionWithName:name];
        if (!fn)
            return nx_fail(err, [NSString stringWithFormat:@"function not found: %@", name]);
    }
    if (fn && [specialized isKindOfClass:[NSString class]] && specialized.length)
        ((NXFunction *)fn)->_specializedName = [specialized copy];
    return fn;
}

- (void)newFunctionWithDescriptor:(id)descriptor
                completionHandler:(void (^)(id<MTLFunction> function, NSError *error))completionHandler
{
    NSError *e = nil;
    id<MTLFunction> fn = [self newFunctionWithDescriptor:descriptor error:&e];
    if (completionHandler) {
        dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
            completionHandler(fn, e);
        });
    }
}

- (void)newFunctionWithName:(NSString *)name constantValues:(MTLFunctionConstantValues *)constantValues
          completionHandler:(void (^)(id<MTLFunction> function, NSError *error))completionHandler
{
    NSError *e = nil;
    id<MTLFunction> fn = [self newFunctionWithName:name constantValues:constantValues error:&e];
    if (completionHandler) {
        dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
            completionHandler(fn, e);
        });
    }
}

@end

@implementation NXFunction

+ (BOOL)resolveInstanceMethod:(SEL)sel
{
    if (nx_install_protocol_stub(self, @protocol(MTLFunction), sel))
        return YES;
    if (nx_install_catchall_stub(self, sel))
        return YES;
    return [super resolveInstanceMethod:sel];
}

- (NSString *)name { return _name; }
- (MTLFunctionType)functionType { return _type; }
- (NSString *)label { return _label ?: _name; }
- (void)setLabel:(NSString *)label { _label = [label copy]; }
- (NSString *)specializedName { return _specializedName; }
- (MTLFunctionOptions)options { return MTLFunctionOptionNone; }
- (id<MTLDevice>)device { return _library->_device; }
- (NSArray *)functionConstants { return @[]; }
- (NSUInteger)functionConstantCount { return 0; }
- (const void *)bitCodeHash
{
    @synchronized (self) {
        if (!_bcHashed) {
            NSMutableData *d = [NSMutableData data];
            [d appendData:[(_name ?: @"") dataUsingEncoding:NSUTF8StringEncoding]];
            if (_library && _library->_data.length)
                [d appendData:_library->_data];
            if (_funcConstants.length)
                [d appendData:_funcConstants];
            CC_SHA256(d.bytes, (CC_LONG)d.length, _bcHash);
            _bcHashed = YES;
        }
    }
    return _bcHash;
}

@end

@interface NXEventNotification : NSObject {
@public
    MTLSharedEventListener *_listener;
    uint64_t _value;
    MTLSharedEventNotificationBlock _block;
    BOOL _fired;
}
@end
@implementation NXEventNotification
@end

@implementation NXSharedEvent

- (instancetype)init
{
    self = [super init];
    if (self) {
        _cond = [NSCondition new];
        _notifications = [NSMutableArray new];
    }
    return self;
}

- (id<MTLDevice>)device { return _device; }
- (NSString *)label { return _label; }
- (void)setLabel:(NSString *)label { _label = [label copy]; }

- (uint64_t)signaledValue
{
    [_cond lock];
    uint64_t v = _signaledValue;
    [_cond unlock];
    return v;
}

- (void)setSignaledValue:(uint64_t)value
{
    [self nx_setSignaledValue:value];
}

- (void)nx_setSignaledValue:(uint64_t)value
{
    NSMutableArray *fire = nil;
    uint64_t sigVal = 0;
    [_cond lock];
    if (value > _signaledValue)
        _signaledValue = value;
    sigVal = _signaledValue;
    for (NXEventNotification *n in _notifications) {
        if (!n->_fired && _signaledValue >= n->_value) {
            n->_fired = YES;
            if (!fire)
                fire = [NSMutableArray array];
            [fire addObject:n];
        }
    }
    [_cond broadcast];
    [_cond unlock];
    for (NXEventNotification *n in fire) {
        MTLSharedEventListener *listener = n->_listener;
        dispatch_queue_t q = listener ? listener.dispatchQueue : dispatch_get_main_queue();
        MTLSharedEventNotificationBlock blk = n->_block;
        dispatch_async(q, ^{
            blk(self, sigVal);
        });
    }
}

- (void)notifyListener:(MTLSharedEventListener *)listener atValue:(uint64_t)value
                 block:(MTLSharedEventNotificationBlock)block
{
    if (!block)
        return;
    NXEventNotification *n = [NXEventNotification new];
    n->_listener = listener;
    n->_value = value;
    n->_block = [block copy];
    BOOL fire_now = NO;
    [_cond lock];
    if (_signaledValue >= value) {
        n->_fired = YES;
        fire_now = YES;
    } else {
        [_notifications addObject:n];
    }
    [_cond unlock];
    if (fire_now) {
        dispatch_queue_t q = listener ? listener.dispatchQueue : dispatch_get_main_queue();
        dispatch_async(q, ^{
            block(self, value);
        });
    }
}

- (BOOL)waitUntilSignaledValue:(uint64_t)value timeoutMS:(uint64_t)milliseconds
{
    [_cond lock];
    if (milliseconds == 0) {
        while (_signaledValue < value)
            [_cond wait];
        [_cond unlock];
        return YES;
    }
    NSDate *deadline = [NSDate dateWithTimeIntervalSinceNow:(NSTimeInterval)milliseconds / 1000.0];
    while (_signaledValue < value) {
        if (![_cond waitUntilDate:deadline])
            break;
    }
    BOOL ok = _signaledValue >= value;
    [_cond unlock];
    return ok;
}

- (MTLSharedEventHandle *)newSharedEventHandle
{
    return nil;
}

@end

@implementation NXComputePipelineState

+ (BOOL)resolveInstanceMethod:(SEL)sel
{
    if (nx_install_protocol_stub(self, @protocol(MTLComputePipelineState), sel))
        return YES;
    if (nx_install_catchall_stub(self, sel))
        return YES;
    return [super resolveInstanceMethod:sel];
}

- (void)dealloc
{
    if (_compiled) {
        if (_code_bo && _device && _device->_dev)
            nx_bo_free(_device->_dev, _code_bo);
        _code_bo = NULL;
        _compiled = NO;
    }
    nx_shader_bin_destroy(&_bin);
}

- (int)nx_ensureCompiledForLocalSize:(const uint32_t *)ls error:(NSError **)err
{
    if (_compiled && _local_size[0] == ls[0] && _local_size[1] == ls[1] && _local_size[2] == ls[2])
        return 0;
    if (!_function || !_function->_library || !_function->_library->_module || !_device || !_device->_dev) {
        nx_fail(err, @"NativeXe: pipeline has no function/device");
        return -EINVAL;
    }

    nx_air_options o{};
    NmAirInlineSamplerInfo inlineInfo[NX_AIR_MAX_INLINE_SAMPLERS] = {};
    o.inline_samplers = inlineInfo;
    for (int d = 0; d < 3; d++)
        o.local_size[d] = ls[d] ? ls[d] : 1u;
    if (_function->_funcConstantCount && _function->_funcConstants) {
        o.func_constants = (const nx_air_func_constant *)_function->_funcConstants.bytes;
        o.func_constant_count = _function->_funcConstantCount;
    }

    const struct nir_shader_compiler_options *nir_opts = nx_compile_nir_options(NX_AIR_STAGE_KERNEL);
    if (!nir_opts) {
        nx_fail(err, @"NativeXe: nx_compile_nir_options failed");
        return -ENODEV;
    }
    char e[512] = {};
    struct nir_shader *nir = nx_air_to_nir_ex(_function->_library->_module, _function->_index,
                                              nir_opts, &o, e, sizeof(e));
    if (!nir) {
        nx_oslog_msg("compile '%s' (compute) AIR->NIR failed: %s",
                     _function->_name.UTF8String ?: "?", e);
        nx_fail(err, [NSString stringWithFormat:@"NativeXe: AIR->NIR: %s", e]);
        return -EINVAL;
    }

    nx_shader_bin newbin{};
    int ret = nx_compile(NX_AIR_STAGE_KERNEL, &_device->_devinfo, nir, &newbin, e, sizeof(e));
    nx_nir_destroy(nir);
    if (ret != 0) {
        nx_oslog_msg("compile '%s' (compute) NIR->Xe failed: %s",
                     _function->_name.UTF8String ?: "?", e);
        nx_fail(err, [NSString stringWithFormat:@"NativeXe: NIR->Xe: %s", e]);
        return ret;
    }

    nx_cmd_sampler newInline[NX_MAX_RENDER_SAMPLERS] = {};
    for (unsigned i = 0; i < NX_AIR_MAX_INLINE_SAMPLERS; i++) {
        const unsigned slot = newbin.inline_sampler_slots[i];
        if (slot == 0xff)
            continue;
        if (slot >= NX_MAX_RENDER_SAMPLERS || !nx_inline_sampler(inlineInfo[i], &newInline[slot])) {
            nx_shader_bin_destroy(&newbin);
            nx_fail(err, [NSString stringWithFormat:@"NativeXe: unsupported compute inline sampler %u", i]);
            return -ENOTSUP;
        }
    }

    nx_bo *newbo = nx_bo_alloc(_device->_dev, newbin.size, e, sizeof(e));
    if (!newbo) {
        nx_shader_bin_destroy(&newbin);
        nx_fail(err, [NSString stringWithFormat:@"NativeXe: code BO alloc: %s", e]);
        return -ENOMEM;
    }
    void *p = nx_bo_map(newbo);
    if (!p) {
        nx_bo_free(_device->_dev, newbo);
        nx_shader_bin_destroy(&newbin);
        nx_fail(err, @"NativeXe: code BO map failed");
        return -EIO;
    }
    memcpy(p, newbin.code, newbin.size);
    __sync_synchronize();

    if (_compiled) {
        nx_shader_bin_destroy(&_bin);
        if (_code_bo)
            nx_bo_free(_device->_dev, _code_bo);
    }
    _bin = newbin;
    _code_bo = newbo;
    memcpy(_inlineSamplers, newInline, sizeof(newInline));
    for (int d = 0; d < 3; d++)
        _local_size[d] = ls[d];
    _compiled = YES;
    nx_log_msg("pipeline '%s': %zu bytes, simd=%u threads=%u grf=%u slm=%u ls=%ux%ux%u code_va=0x%llx",
               _function->_name.UTF8String, _bin.size, _bin.simd, _bin.threads, _bin.reg_count,
               _bin.slm_size, _local_size[0], _local_size[1], _local_size[2],
               (unsigned long long)nx_bo_gpu_addr(_code_bo));
    return 0;
}

- (NSString *)label { return _label; }
- (void)setLabel:(NSString *)label { _label = [label copy]; }
- (id<MTLDevice>)device { return _device; }
- (NSUInteger)maxTotalThreadsPerThreadgroup { return _compiled && _bin.max_threads ? _bin.max_threads : 1024; }
- (NSUInteger)threadExecutionWidth { return _compiled && _bin.simd ? _bin.simd : 16; }
- (NSUInteger)staticThreadgroupMemoryLength { return _compiled ? _bin.slm_size : 0; }
- (NSUInteger)imageblockMemoryLengthForDimensions:(MTLSize)dim { (void)dim; return 0; }
- (BOOL)isGuarded { return NO; }

@end
