/* The four functions of macOS 14.4 that the Mesa driver of XeGfx waits with, for macOS 13. They are built there on __ulock_wait and __ulock_wake,
 * which libSystem has exported since 10.12 (used by libc++ and libdispatch). Same meaning and same return values as the public ones, for what Mesa
 * asks: 4-byte values, process-private, timeouts in nanoseconds against the mach clock. */
#include <errno.h>
#include <mach/mach_time.h>
#include <stddef.h>
#include <stdint.h>
extern int __ulock_wait(uint32_t op, void *addr, uint64_t value, uint32_t timeout_us);   /* 0 = no timeout */
extern int __ulock_wake(uint32_t op, void *addr, uint64_t wake_value);
#define UL_COMPARE_AND_WAIT 1
#define ULF_WAKE_ALL 0x100
#define PUB __attribute__((visibility("default")))
static uint64_t now_ns(void) {
    static mach_timebase_info_data_t t; if (!t.denom) mach_timebase_info(&t);
    return (uint64_t)((__uint128_t)mach_absolute_time() * t.numer / t.denom);
}
PUB int os_sync_wait_on_address(void *addr, uint64_t value, size_t size, uint32_t flags) {
    if (!addr || size != 4 || flags) { errno = EINVAL; return -1; }
    return __ulock_wait(UL_COMPARE_AND_WAIT, addr, (uint32_t)value, 0);
}
PUB int os_sync_wait_on_address_with_timeout(void *addr, uint64_t value, size_t size, uint32_t flags, uint32_t clock, uint64_t ns) {
    (void)clock; if (!addr || size != 4 || flags || !ns) { errno = EINVAL; return -1; }
    const uint64_t end = now_ns() + ns;
    for (;;) {                                  /* the kernel takes 32-bit microseconds, about 71 minutes: longer waits go in slices */
        uint64_t us = (ns + 999) / 1000; int part = us > UINT32_MAX, r = __ulock_wait(UL_COMPARE_AND_WAIT, addr, (uint32_t)value, part ? UINT32_MAX : (uint32_t)us);
        if (r >= 0 || errno != ETIMEDOUT || !part) return r;
        const uint64_t n = now_ns(); if (n >= end) { errno = ETIMEDOUT; return -1; }
        ns = end - n;
    }
}
static int wake(void *addr, size_t size, uint32_t flags, uint32_t all) {
    if (!addr || size != 4 || flags) { errno = EINVAL; return -1; }
    int r; while ((r = __ulock_wake(UL_COMPARE_AND_WAIT | all, addr, 0)) < 0 && errno == EINTR) { }
    return r;                                   /* ENOENT when nobody waits, as the public ones answer */
}
PUB int os_sync_wake_by_address_any(void *addr, size_t size, uint32_t flags) { return wake(addr, size, flags, 0); }
PUB int os_sync_wake_by_address_all(void *addr, size_t size, uint32_t flags) { return wake(addr, size, flags, ULF_WAKE_ALL); }
