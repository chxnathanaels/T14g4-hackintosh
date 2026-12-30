// SPDX-License-Identifier: BSD-2-Clause
// NativeXe M4 — standalone single-process stress test for Bug 2:
// DRM_IOCTL_SYNCOBJ_CREATE -> _idr_preload preemption_level 1 panic.
//
// Builds standalone against backend/xnu-i915 UAPI headers + nx_xnu_ioctl.cpp.
// WARNING: Only run after installing the fixed XeGfx.kext; on unpatched 0.0.48
// this test intentionally exercises the _idr_preload bug.

#include "nx_xnu_ioctl.h"
#include "uapi/drm.h"
#include "uapi/i915_drm.h"

#include <atomic>
#include <chrono>
#include <errno.h>
#include <fcntl.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <thread>
#include <unistd.h>
#include <vector>

static std::atomic<uint64_t> g_ops{0};
static std::atomic<uint64_t> g_errs{0};

static void worker_fn(int tid, int shared_fd, int iters, int burst)
{
    int fd = shared_fd >= 0 ? shared_fd : nx_xnu_open("/dev/dri/renderD128", O_RDWR | O_CLOEXEC);
    if (fd < 0) {
        fprintf(stderr, "[t%d] open /dev/dri/renderD128 failed: %s\n", tid, strerror(errno));
        g_errs.fetch_add(1);
        return;
    }

    std::vector<uint32_t> handles((size_t)burst, 0);
    for (int it = 0; it < iters; it++) {
        int created = 0;
        for (int b = 0; b < burst; b++) {
            drm_syncobj_create sc{};
            sc.flags = 0;
            if (nx_xnu_ioctl(fd, DRM_IOCTL_SYNCOBJ_CREATE, &sc) != 0 || sc.handle == 0) {
                fprintf(stderr, "[t%d] it=%d b=%d SYNCOBJ_CREATE failed: %s\n",
                        tid, it, b, strerror(errno));
                g_errs.fetch_add(1);
                break;
            }
            handles[(size_t)created++] = sc.handle;
        }

        for (int b = 0; b < created; b++) {
            uint32_t h = handles[(size_t)b];
            uint64_t pt = (uint64_t)(it + 1);
            drm_syncobj_timeline_array sig{};
            sig.handles = (uint64_t)(uintptr_t)&h;
            sig.points = (uint64_t)(uintptr_t)&pt;
            sig.count_handles = 1;
            if (nx_xnu_ioctl(fd, DRM_IOCTL_SYNCOBJ_TIMELINE_SIGNAL, &sig) != 0) {
                fprintf(stderr, "[t%d] it=%d SYNCOBJ_TIMELINE_SIGNAL failed: %s\n",
                        tid, it, strerror(errno));
                g_errs.fetch_add(1);
            }

            drm_syncobj_timeline_wait tw{};
            tw.handles = (uint64_t)(uintptr_t)&h;
            tw.points = (uint64_t)(uintptr_t)&pt;
            tw.timeout_nsec = 0;
            tw.count_handles = 1;
            tw.flags = DRM_SYNCOBJ_WAIT_FLAGS_WAIT_ALL;
            if (nx_xnu_ioctl(fd, DRM_IOCTL_SYNCOBJ_TIMELINE_WAIT, &tw) != 0) {
                fprintf(stderr, "[t%d] it=%d SYNCOBJ_TIMELINE_WAIT failed: %s\n",
                        tid, it, strerror(errno));
                g_errs.fetch_add(1);
            }
        }

        for (int b = 0; b < created; b++) {
            drm_syncobj_destroy sd{};
            sd.handle = handles[(size_t)b];
            if (nx_xnu_ioctl(fd, DRM_IOCTL_SYNCOBJ_DESTROY, &sd) != 0) {
                fprintf(stderr, "[t%d] it=%d SYNCOBJ_DESTROY failed: %s\n",
                        tid, it, strerror(errno));
                g_errs.fetch_add(1);
            }
        }
        g_ops.fetch_add((uint64_t)created);
    }

    if (shared_fd < 0)
        close(fd);
}

int main(int argc, char **argv)
{
    int threads = 8;
    int iters = 1500;
    int burst = 32;
    bool shared = false;

    for (int i = 1; i < argc; i++) {
        if (strcmp(argv[i], "--threads") == 0 && i + 1 < argc)
            threads = atoi(argv[++i]);
        else if (strcmp(argv[i], "--iters") == 0 && i + 1 < argc)
            iters = atoi(argv[++i]);
        else if (strcmp(argv[i], "--burst") == 0 && i + 1 < argc)
            burst = atoi(argv[++i]);
        else if (strcmp(argv[i], "--shared-fd") == 0)
            shared = true;
    }

    int shared_fd = -1;
    if (shared) {
        shared_fd = nx_xnu_open("/dev/dri/renderD128", O_RDWR | O_CLOEXEC);
        if (shared_fd < 0) {
            fprintf(stderr, "m4_ktest_syncobj: open failed: %s\n", strerror(errno));
            return 1;
        }
    }

    printf("m4_ktest_syncobj: threads=%d iters=%d burst=%d shared_fd=%d (total %lld syncobjs)\n",
           threads, iters, burst, shared ? 1 : 0, (long long)threads * iters * burst);
    auto t0 = std::chrono::steady_clock::now();

    std::vector<std::thread> pool;
    pool.reserve((size_t)threads);
    for (int t = 0; t < threads; t++)
        pool.emplace_back(worker_fn, t, shared_fd, iters, burst);
    for (auto &th : pool)
        th.join();

    if (shared_fd >= 0)
        close(shared_fd);

    auto ms = std::chrono::duration_cast<std::chrono::milliseconds>(
        std::chrono::steady_clock::now() - t0).count();
    printf("m4_ktest_syncobj: ops=%llu errs=%llu elapsed=%lld ms -> %s\n",
           (unsigned long long)g_ops.load(),
           (unsigned long long)g_errs.load(),
           (long long)ms,
           g_errs.load() == 0 ? "PASS" : "FAIL");
    return g_errs.load() == 0 ? 0 : 1;
}
