// SPDX-License-Identifier: BSD-2-Clause
// NativeXe M4 — standalone single-process VM/userptr stress test for Bug 1:
// pmap_recycle_page: page 0x1800xxxxx is referenced @pmap.c:1511.
//
// Subtests:
//   1. mmap   : multi-threaded GEM_CREATE (4 KiB..16 MiB) + WC/WB 'N' 0x40 mmap
//               + full-page CPU write/verify + concurrent fork()/_exit() & vmmap(1)
//               + 'N' 0x41 munmap + GEM_CLOSE.
//   2. close  : concurrent NX_DRM_IOCTL_MMAP racing against close(clone_fd).
//   3. userptr: high-frequency mmap() + IOSurface GEM_USERPTR + softpin GPU
//               MI_STORE_DWORD_IMM + GEM_WAIT + GEM_CLOSE + immediate munmap/CFRelease,
//               plus dual-fd overlapping IOSurface GEM_USERPTR cross-close.

#include "nx_xnu_ioctl.h"
#include "uapi/drm.h"
#include "uapi/i915_drm.h"

#include <CoreFoundation/CoreFoundation.h>
#include <IOSurface/IOSurface.h>

#include <atomic>
#include <chrono>
#include <errno.h>
#include <fcntl.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/mman.h>
#include <sys/wait.h>
#include <thread>
#include <unistd.h>
#include <vector>

static constexpr uint32_t kMiStoreDwordImm = 0x10000002u; /* PPGTT MI_STORE_DWORD_IMM: 4 DW */
static constexpr uint32_t kMiBatchBufEnd   = 0x05000000u; /* MI_BATCH_BUFFER_END */

static int gem_create(int fd, uint64_t size, uint32_t *handle)
{
    drm_i915_gem_create c{};
    c.size = size;
    if (nx_xnu_ioctl(fd, DRM_IOCTL_I915_GEM_CREATE, &c) != 0)
        return -errno;
    *handle = c.handle;
    return 0;
}

static void gem_close(int fd, uint32_t handle)
{
    drm_gem_close c{};
    c.handle = handle;
    (void)nx_xnu_ioctl(fd, DRM_IOCTL_GEM_CLOSE, &c);
}

static int gem_mmap_xnu(int fd, uint32_t handle, uint64_t size, uint64_t flags, void **out_ptr)
{
    drm_i915_gem_mmap_offset mo{};
    mo.handle = handle;
    mo.flags = flags;
    if (nx_xnu_ioctl(fd, DRM_IOCTL_I915_GEM_MMAP_OFFSET, &mo) != 0)
        return -errno;
    nx_drm_mmap mm{};
    mm.offset = mo.offset;
    mm.size = size;
    mm.prot = PROT_READ | PROT_WRITE;
    if (nx_xnu_ioctl(fd, NX_DRM_IOCTL_MMAP, &mm) != 0)
        return -errno;
    *out_ptr = (void *)(uintptr_t)mm.addr;
    return 0;
}

static int gem_munmap_xnu(int fd, void *ptr, uint64_t size)
{
    nx_drm_munmap um{};
    um.addr = (uint64_t)(uintptr_t)ptr;
    um.size = size;
    return nx_xnu_ioctl(fd, NX_DRM_IOCTL_MUNMAP, &um) == 0 ? 0 : -errno;
}

static int gem_wait(int fd, uint32_t handle, int64_t timeout_ns)
{
    drm_i915_gem_wait w{};
    w.bo_handle = handle;
    w.timeout_ns = timeout_ns;
    return nx_xnu_ioctl(fd, DRM_IOCTL_I915_GEM_WAIT, &w) == 0 ? 0 : -errno;
}

static int ctx_create(int fd, uint32_t *ctx_id)
{
    drm_i915_gem_context_create cc{};
    if (nx_xnu_ioctl(fd, DRM_IOCTL_I915_GEM_CONTEXT_CREATE, &cc) != 0)
        return -errno;
    *ctx_id = cc.ctx_id;
    return 0;
}

static void ctx_destroy(int fd, uint32_t ctx_id)
{
    drm_i915_gem_context_destroy cd{};
    cd.ctx_id = ctx_id;
    (void)nx_xnu_ioctl(fd, DRM_IOCTL_I915_GEM_CONTEXT_DESTROY, &cd);
}

static int submit_store_dword(int fd, uint32_t ctx_id, uint32_t batch_h, uint64_t batch_va,
                              uint32_t *batch_cpu, uint32_t dst_h, uint64_t dst_va, uint32_t val)
{
    batch_cpu[0] = kMiStoreDwordImm;
    batch_cpu[1] = (uint32_t)(dst_va & 0xffffffffu);
    batch_cpu[2] = (uint32_t)(dst_va >> 32);
    batch_cpu[3] = val;
    batch_cpu[4] = kMiBatchBufEnd;
    batch_cpu[5] = 0;
    __sync_synchronize();

    drm_i915_gem_exec_object2 objs[2]{};
    objs[0].handle = dst_h;
    objs[0].offset = dst_va;
    objs[0].flags = EXEC_OBJECT_PINNED | EXEC_OBJECT_SUPPORTS_48B_ADDRESS | EXEC_OBJECT_WRITE;
    objs[1].handle = batch_h;
    objs[1].offset = batch_va;
    objs[1].flags = EXEC_OBJECT_PINNED | EXEC_OBJECT_SUPPORTS_48B_ADDRESS;

    drm_i915_gem_execbuffer2 eb{};
    eb.buffers_ptr = (uint64_t)(uintptr_t)objs;
    eb.buffer_count = 2;
    eb.batch_len = 6 * sizeof(uint32_t);
    eb.flags = I915_EXEC_RENDER | I915_EXEC_NO_RELOC;
    eb.rsvd1 = ctx_id;

    if (nx_xnu_ioctl(fd, DRM_IOCTL_I915_GEM_EXECBUFFER2, &eb) != 0)
        return -errno;
    return gem_wait(fd, dst_h, 5000000000LL);
}

/* ---- Subtest 1: GEM mmap/munmap (WC & WB, 4 KiB..16 MiB) + concurrent fork/vmmap ---- */
static int run_subtest_mmap(int seconds, bool run_vmmap)
{
    static const uint64_t kSizes[] = {
        4096ull,
        64ull * 1024ull,
        1024ull * 1024ull,
        4ull * 1024ull * 1024ull,
        16ull * 1024ull * 1024ull,
    };
    std::atomic<bool> stop{false};
    std::atomic<uint64_t> ops{0}, errs{0};
    const int nthreads = 4;

    auto worker = [&](int tid) {
        int fd = nx_xnu_open("/dev/dri/renderD128", O_RDWR | O_CLOEXEC);
        if (fd < 0) {
            fprintf(stderr, "[mmap t%d] open failed: %s\n", tid, strerror(errno));
            errs.fetch_add(1);
            return;
        }
        uint64_t iter = 0;
        while (!stop.load(std::memory_order_relaxed)) {
            uint64_t sz = kSizes[(iter + (uint64_t)tid) % (sizeof(kSizes) / sizeof(kSizes[0]))];
            uint64_t mode = (iter & 1) ? I915_MMAP_OFFSET_WC : I915_MMAP_OFFSET_WB;
            uint32_t h = 0;
            void *p = nullptr;

            if (gem_create(fd, sz, &h) != 0) {
                fprintf(stderr, "[mmap t%d] GEM_CREATE(%llu) failed\n", tid, (unsigned long long)sz);
                errs.fetch_add(1);
                break;
            }
            int mr = gem_mmap_xnu(fd, h, sz, mode, &p);
            if (mr != 0 || p == nullptr) {
                fprintf(stderr, "[mmap t%d] MMAP(%llu, mode=%llu) failed: %d\n",
                        tid, (unsigned long long)sz, (unsigned long long)mode, mr);
                gem_close(fd, h);
                errs.fetch_add(1);
                break;
            }
            /* Touch every 4 KiB page to guarantee user_pmap PTE + pv_head_table entry. */
            uint32_t magic = 0x58470000u ^ (uint32_t)(tid << 12) ^ (uint32_t)iter;
            uint64_t npages = sz >> 12;
            uint8_t *base = (uint8_t *)p;
            for (uint64_t pg = 0; pg < npages; pg++) {
                *(volatile uint32_t *)(base + (pg << 12)) = magic ^ (uint32_t)pg;
            }
            for (uint64_t pg = 0; pg < npages; pg++) {
                uint32_t got = *(volatile uint32_t *)(base + (pg << 12));
                if (got != (magic ^ (uint32_t)pg)) {
                    fprintf(stderr, "[mmap t%d] MISMATCH sz=%llu pg=%llu want=0x%x got=0x%x\n",
                            tid, (unsigned long long)sz, (unsigned long long)pg,
                            magic ^ (uint32_t)pg, got);
                    errs.fetch_add(1);
                    break;
                }
            }
            int ur = gem_munmap_xnu(fd, p, sz);
            if (ur != 0) {
                fprintf(stderr, "[mmap t%d] MUNMAP(%llu) failed: %d\n", tid, (unsigned long long)sz, ur);
                errs.fetch_add(1);
            }
            gem_close(fd, h);
            ops.fetch_add(1);
            iter++;
        }
        close(fd);
    };

    std::vector<std::thread> pool;
    for (int t = 0; t < nthreads; t++)
        pool.emplace_back(worker, t);

    auto deadline = std::chrono::steady_clock::now() + std::chrono::seconds(seconds);
    uint64_t forks = 0, vmmaps = 0;
    pid_t self = getpid();
    while (std::chrono::steady_clock::now() < deadline && errs.load() == 0) {
        pid_t c = fork();
        if (c == 0) {
            _exit(0);
        } else if (c > 0) {
            int st = 0;
            (void)waitpid(c, &st, 0);
            forks++;
        }
        if (run_vmmap && (forks % 10 == 0)) {
            char cmd[128];
            snprintf(cmd, sizeof(cmd), "/usr/bin/vmmap -summary %d >/dev/null 2>&1", (int)self);
            (void)system(cmd);
            vmmaps++;
        }
        usleep(20000);
    }

    stop.store(true);
    for (auto &th : pool)
        th.join();

    printf("[subtest:mmap] ops=%llu forks=%llu vmmaps=%llu errs=%llu -> %s\n",
           (unsigned long long)ops.load(), (unsigned long long)forks, (unsigned long long)vmmaps,
           (unsigned long long)errs.load(), errs.load() == 0 ? "PASS" : "FAIL");
    return errs.load() == 0 ? 0 : 1;
}

/* ---- Subtest 2: close(fd) racing with concurrent NX_DRM_IOCTL_MMAP ---- */
static int run_subtest_close_race(int iters)
{
    uint64_t races = 0;
    for (int i = 0; i < iters; i++) {
        int fd = nx_xnu_open("/dev/dri/renderD128", O_RDWR | O_CLOEXEC);
        if (fd < 0) {
            fprintf(stderr, "[close] open failed: %s\n", strerror(errno));
            return 1;
        }
        uint32_t h = 0;
        if (gem_create(fd, 65536, &h) != 0) {
            close(fd);
            return 1;
        }
        std::atomic<bool> go{false};
        std::thread t([&]() {
            while (!go.load(std::memory_order_acquire)) {}
            for (int k = 0; k < 16; k++) {
                void *p = nullptr;
                if (gem_mmap_xnu(fd, h, 65536, I915_MMAP_OFFSET_WC, &p) == 0 && p != nullptr) {
                    /* Do not dereference p here: close(fd) on the main thread
                     * legitimately unmaps p via xg_fd_map_close() -> map->unmap(). */
                    (void)gem_munmap_xnu(fd, p, 65536);
                } else {
                    break;
                }
            }
        });
        go.store(true, std::memory_order_release);
        usleep((useconds_t)((i % 7) * 50));
        close(fd);
        t.join();
        races++;
    }
    printf("[subtest:close] races=%llu -> PASS\n", (unsigned long long)races);
    return 0;
}

static IOSurfaceRef make_test_surface(int w, int h)
{
    int bpe = 4;
    int bpr = w * bpe;
    int alloc_sz = bpr * h;
    CFMutableDictionaryRef d = CFDictionaryCreateMutable(
        kCFAllocatorDefault, 0, &kCFTypeDictionaryKeyCallBacks, &kCFTypeDictionaryValueCallBacks);
    auto set_i32 = [&](CFStringRef k, int v) {
        CFNumberRef n = CFNumberCreate(kCFAllocatorDefault, kCFNumberIntType, &v);
        CFDictionarySetValue(d, k, n);
        CFRelease(n);
    };
    set_i32(kIOSurfaceWidth, w);
    set_i32(kIOSurfaceHeight, h);
    set_i32(kIOSurfaceBytesPerElement, bpe);
    set_i32(kIOSurfaceBytesPerRow, bpr);
    set_i32(kIOSurfaceAllocSize, alloc_sz);
    set_i32(kIOSurfacePixelFormat, 'BGRA');
    IOSurfaceRef surf = IOSurfaceCreate(d);
    CFRelease(d);
    return surf;
}

/* ---- Subtest 3: high-frequency GEM_USERPTR (mmap + IOSurface + dual-fd cross-close) ---- */
static int run_subtest_userptr(int seconds)
{
    int fd = nx_xnu_open("/dev/dri/renderD128", O_RDWR | O_CLOEXEC);
    if (fd < 0) {
        fprintf(stderr, "[userptr] open failed: %s\n", strerror(errno));
        return 1;
    }
    uint32_t ctx = 0, batch_h = 0;
    void *batch_p = nullptr;
    if (ctx_create(fd, &ctx) != 0 || gem_create(fd, 4096, &batch_h) != 0 ||
        gem_mmap_xnu(fd, batch_h, 4096, I915_MMAP_OFFSET_WC, &batch_p) != 0) {
        fprintf(stderr, "[userptr] setup failed\n");
        close(fd);
        return 1;
    }

    auto deadline = std::chrono::steady_clock::now() + std::chrono::seconds(seconds);
    uint64_t mmap_ops = 0, surf_ops = 0, dual_ops = 0, errs = 0;
    const uint64_t kBatchVa = 0x10000000ull;
    const uint64_t kDstVa   = 0x20000000ull;

    while (std::chrono::steady_clock::now() < deadline && errs == 0) {
        /* 3a: anonymous mmap -> GEM_USERPTR -> GPU write -> GEM_CLOSE -> immediate munmap */
        {
            size_t sz = ((mmap_ops & 3) == 0) ? (1024u * 1024u) : 65536u;
            void *buf = mmap(nullptr, sz, PROT_READ | PROT_WRITE, MAP_ANON | MAP_PRIVATE, -1, 0);
            if (buf == MAP_FAILED) {
                errs++;
                break;
            }
            memset(buf, 0x11, 4096);
            drm_i915_gem_userptr up{};
            up.user_ptr = (uint64_t)(uintptr_t)buf;
            up.user_size = sz;
            if (nx_xnu_ioctl(fd, DRM_IOCTL_I915_GEM_USERPTR, &up) != 0) {
                fprintf(stderr, "[userptr] anon GEM_USERPTR failed: %s\n", strerror(errno));
                munmap(buf, sz);
                errs++;
                break;
            }
            uint32_t want = 0x4e580000u | (uint32_t)(mmap_ops & 0xffffu);
            int sr = submit_store_dword(fd, ctx, batch_h, kBatchVa, (uint32_t *)batch_p,
                                        up.handle, kDstVa, want);
            if (sr != 0) {
                fprintf(stderr, "[userptr] anon submit_store_dword failed: %d\n", sr);
                gem_close(fd, up.handle);
                munmap(buf, sz);
                errs++;
                break;
            }
            uint32_t got = *(volatile uint32_t *)buf;
            gem_close(fd, up.handle);
            /* Immediately unmap: kernel must already have completed the UPL synchronously. */
            munmap(buf, sz);
            if (got != want) {
                fprintf(stderr, "[userptr] anon readback mismatch want=0x%x got=0x%x\n", want, got);
                errs++;
                break;
            }
            mmap_ops++;
        }

        /* 3b: IOSurface -> GEM_USERPTR -> GPU write -> GEM_CLOSE -> immediate CFRelease */
        {
            IOSurfaceRef surf = make_test_surface(256, 256);
            if (!surf) {
                errs++;
                break;
            }
            IOSurfaceLock(surf, 0, nullptr);
            void *base = IOSurfaceGetBaseAddress(surf);
            size_t sz = (IOSurfaceGetAllocSize(surf) + 4095u) & ~size_t(4095u);
            *(volatile uint32_t *)base = 0;

            drm_i915_gem_userptr up{};
            up.user_ptr = (uint64_t)(uintptr_t)base;
            up.user_size = sz;
            if (nx_xnu_ioctl(fd, DRM_IOCTL_I915_GEM_USERPTR, &up) != 0) {
                fprintf(stderr, "[userptr] IOSurface GEM_USERPTR failed: %s\n", strerror(errno));
                IOSurfaceUnlock(surf, 0, nullptr);
                CFRelease(surf);
                errs++;
                break;
            }
            uint32_t want = 0x53550000u | (uint32_t)(surf_ops & 0xffffu);
            int sr = submit_store_dword(fd, ctx, batch_h, kBatchVa, (uint32_t *)batch_p,
                                        up.handle, kDstVa, want);
            uint32_t got = *(volatile uint32_t *)base;
            gem_close(fd, up.handle);
            IOSurfaceUnlock(surf, 0, nullptr);
            CFRelease(surf);
            if (sr != 0 || got != want) {
                fprintf(stderr, "[userptr] IOSurface sr=%d want=0x%x got=0x%x\n", sr, want, got);
                errs++;
                break;
            }
            surf_ops++;
        }

        /* 3c: Dual-fd overlapping GEM_USERPTR on same IOSurface (cross-close hold lifetime test) */
        if ((surf_ops % 4) == 0) {
            IOSurfaceRef surf = make_test_surface(128, 128);
            int fd2 = nx_xnu_open("/dev/dri/renderD128", O_RDWR | O_CLOEXEC);
            uint32_t ctx2 = 0, bh2 = 0;
            void *bp2 = nullptr;
            if (!surf || fd2 < 0 || ctx_create(fd2, &ctx2) != 0 || gem_create(fd2, 4096, &bh2) != 0 ||
                gem_mmap_xnu(fd2, bh2, 4096, I915_MMAP_OFFSET_WC, &bp2) != 0) {
                if (fd2 >= 0) close(fd2);
                if (surf) CFRelease(surf);
                errs++;
                break;
            }
            IOSurfaceLock(surf, 0, nullptr);
            void *base = IOSurfaceGetBaseAddress(surf);
            size_t sz = (IOSurfaceGetAllocSize(surf) + 4095u) & ~size_t(4095u);

            drm_i915_gem_userptr up1{}, up2{};
            up1.user_ptr = up2.user_ptr = (uint64_t)(uintptr_t)base;
            up1.user_size = up2.user_size = sz;
            if (nx_xnu_ioctl(fd, DRM_IOCTL_I915_GEM_USERPTR, &up1) != 0 ||
                nx_xnu_ioctl(fd2, DRM_IOCTL_I915_GEM_USERPTR, &up2) != 0) {
                errs++;
            } else {
                uint32_t w1 = 0xaa000000u | (uint32_t)(dual_ops & 0xffffu);
                uint32_t w2 = 0xbb000000u | (uint32_t)(dual_ops & 0xffffu);
                if (submit_store_dword(fd, ctx, batch_h, kBatchVa, (uint32_t *)batch_p,
                                       up1.handle, kDstVa, w1) != 0)
                    errs++;
                if (submit_store_dword(fd2, ctx2, bh2, kBatchVa, (uint32_t *)bp2,
                                       up2.handle, kDstVa, w2) != 0)
                    errs++;
                /* Close first holder while second holder still pins the same physical pages. */
                gem_close(fd, up1.handle);
                /* Second holder must still work cleanly after first holder is gone. */
                uint32_t w3 = 0xcc000000u | (uint32_t)(dual_ops & 0xffffu);
                if (submit_store_dword(fd2, ctx2, bh2, kBatchVa, (uint32_t *)bp2,
                                       up2.handle, kDstVa, w3) != 0 ||
                    *(volatile uint32_t *)base != w3)
                    errs++;
                gem_close(fd2, up2.handle);
            }
            (void)gem_munmap_xnu(fd2, bp2, 4096);
            gem_close(fd2, bh2);
            ctx_destroy(fd2, ctx2);
            close(fd2);
            IOSurfaceUnlock(surf, 0, nullptr);
            CFRelease(surf);
            dual_ops++;
        }

        /* 3d: Child process with live GEM_USERPTR (no GEM_CLOSE, no munmap) calls _exit(0)
         * immediately after GPU submit -> exercises xg_fd_dev_close -> xg_fd_map_post_close
         * synchronous flush before XNU exit1() tears down vm_map. */
        if ((surf_ops % 32) == 0) {
            pid_t c = fork();
            if (c == 0) {
                int cfd = nx_xnu_open("/dev/dri/renderD128", O_RDWR | O_CLOEXEC);
                if (cfd >= 0) {
                    uint32_t cctx = 0, cbh = 0;
                    void *cbp = nullptr;
                    void *cbuf = mmap(nullptr, 262144, PROT_READ | PROT_WRITE,
                                      MAP_ANON | MAP_PRIVATE, -1, 0);
                    if (cbuf != MAP_FAILED &&
                        ctx_create(cfd, &cctx) == 0 &&
                        gem_create(cfd, 4096, &cbh) == 0 &&
                        gem_mmap_xnu(cfd, cbh, 4096, I915_MMAP_OFFSET_WC, &cbp) == 0) {
                        memset(cbuf, 0x5a, 262144);
                        drm_i915_gem_userptr cup{};
                        cup.user_ptr = (uint64_t)(uintptr_t)cbuf;
                        cup.user_size = 262144;
                        if (nx_xnu_ioctl(cfd, DRM_IOCTL_I915_GEM_USERPTR, &cup) == 0) {
                            /* Submit without waiting or closing; exit immediately. */
                            uint32_t *bc = (uint32_t *)cbp;
                            bc[0] = kMiStoreDwordImm;
                            bc[1] = (uint32_t)(kDstVa & 0xffffffffu);
                            bc[2] = (uint32_t)(kDstVa >> 32);
                            bc[3] = 0xdead0001u;
                            bc[4] = kMiBatchBufEnd;
                            bc[5] = 0;
                            __sync_synchronize();
                            drm_i915_gem_exec_object2 objs[2]{};
                            objs[0].handle = cup.handle;
                            objs[0].offset = kDstVa;
                            objs[0].flags = EXEC_OBJECT_PINNED | EXEC_OBJECT_SUPPORTS_48B_ADDRESS | EXEC_OBJECT_WRITE;
                            objs[1].handle = cbh;
                            objs[1].offset = kBatchVa;
                            objs[1].flags = EXEC_OBJECT_PINNED | EXEC_OBJECT_SUPPORTS_48B_ADDRESS;
                            drm_i915_gem_execbuffer2 eb{};
                            eb.buffers_ptr = (uint64_t)(uintptr_t)objs;
                            eb.buffer_count = 2;
                            eb.batch_len = 6 * sizeof(uint32_t);
                            eb.flags = I915_EXEC_RENDER | I915_EXEC_NO_RELOC;
                            eb.rsvd1 = cctx;
                            (void)nx_xnu_ioctl(cfd, DRM_IOCTL_I915_GEM_EXECBUFFER2, &eb);
                        }
                    }
                }
                _exit(0);
            } else if (c > 0) {
                int st = 0;
                (void)waitpid(c, &st, 0);
            }
        }
    }

    (void)gem_munmap_xnu(fd, batch_p, 4096);
    gem_close(fd, batch_h);
    ctx_destroy(fd, ctx);
    close(fd);

    printf("[subtest:userptr] mmap_ops=%llu surf_ops=%llu dual_ops=%llu errs=%llu -> %s\n",
           (unsigned long long)mmap_ops, (unsigned long long)surf_ops,
           (unsigned long long)dual_ops, (unsigned long long)errs,
           errs == 0 ? "PASS" : "FAIL");
    return errs == 0 ? 0 : 1;
}

int main(int argc, char **argv)
{
    const char *mode = "all";
    int seconds = 15;
    int close_iters = 200;
    bool run_vmmap = true;

    for (int i = 1; i < argc; i++) {
        if (strcmp(argv[i], "--mode") == 0 && i + 1 < argc)
            mode = argv[++i];
        else if (strcmp(argv[i], "--seconds") == 0 && i + 1 < argc)
            seconds = atoi(argv[++i]);
        else if (strcmp(argv[i], "--close-iters") == 0 && i + 1 < argc)
            close_iters = atoi(argv[++i]);
        else if (strcmp(argv[i], "--no-vmmap") == 0)
            run_vmmap = false;
    }

    printf("m4_ktest_vm_stress: mode=%s seconds=%d close_iters=%d vmmap=%d\n",
           mode, seconds, close_iters, run_vmmap ? 1 : 0);

    int fail = 0;
    if (strcmp(mode, "all") == 0 || strcmp(mode, "mmap") == 0)
        fail |= run_subtest_mmap(seconds, run_vmmap);
    if (strcmp(mode, "all") == 0 || strcmp(mode, "close") == 0)
        fail |= run_subtest_close_race(close_iters);
    if (strcmp(mode, "all") == 0 || strcmp(mode, "userptr") == 0)
        fail |= run_subtest_userptr(seconds);

    printf("m4_ktest_vm_stress: %s\n", fail == 0 ? "PASS" : "FAIL");
    return fail;
}
