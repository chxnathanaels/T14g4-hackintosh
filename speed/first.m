// first: what an app does with Metal before its first picture, and the milliseconds it took. Prints nothing without a GPU.
#import <Foundation/Foundation.h>
#import <Metal/Metal.h>
#include <sys/sysctl.h>
#include <sys/time.h>
int main(void) { @autoreleasepool {
    struct kinfo_proc p; size_t n = sizeof p; int q[4] = {CTL_KERN, KERN_PROC, KERN_PROC_PID, getpid()}; if (sysctl(q, 4, &p, &n, 0, 0)) return 1;
    id<MTLDevice> d = MTLCreateSystemDefaultDevice(); if (!d) return 1;
    NSString *f = @"/System/Library/Frameworks/QuartzCore.framework/Resources/default.metallib";
    id<MTLLibrary> l = [d newLibraryWithURL:[NSURL fileURLWithPath:f] error:nil]; (void)l.functionNames.count;
    id<MTLCommandQueue> c = [d newCommandQueue]; id<MTLBuffer> b = [d newBufferWithLength:65536 options:MTLResourceStorageModeShared];
    id<MTLCommandBuffer> k = [c commandBuffer]; id<MTLBlitCommandEncoder> e = [k blitCommandEncoder]; [e fillBuffer:b range:NSMakeRange(0, 65536) value:7]; [e endEncoding]; [k commit]; [k waitUntilCompleted];
    if (k.error || ((uint8_t *)b.contents)[9] != 7) return 2;
    struct timeval t; gettimeofday(&t, 0); struct timeval s = p.kp_proc.p_starttime;
    printf("%.1f\n", (t.tv_sec - s.tv_sec) * 1e3 + (t.tv_usec - s.tv_usec) / 1e3); return 0;
} }
