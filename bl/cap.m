// Saves the source of every Metal library an app builds, and answers the GPU questions Blender asks the way XeGfx does.
#import <Metal/Metal.h>
#import <objc/runtime.h>
#import <objc/message.h>
#import <CommonCrypto/CommonDigest.h>
static NSString *dir; static BOOL dry;
static void dump(NSString *s, MTLCompileOptions *o) {
    if (!s.length) return;
    NSString *h = [NSString stringWithFormat:@"// CAP lang=%lu.%lu fast=%d macros=%@\n", (unsigned long)(o.languageVersion >> 16),
                   (unsigned long)(o.languageVersion & 0xffff), (int)o.fastMathEnabled, [[o.preprocessorMacros description] stringByReplacingOccurrencesOfString:@"\n" withString:@" "]];
    NSString *all = [h stringByAppendingString:s];
    NSData *d = [all dataUsingEncoding:NSUTF8StringEncoding]; unsigned char m[20]; CC_SHA1(d.bytes, (CC_LONG)d.length, m);
    char x[41]; for (int i = 0; i < 20; i++) snprintf(x + 2 * i, 3, "%02x", m[i]);
    NSString *p = [dir stringByAppendingPathComponent:[NSString stringWithFormat:@"%s.metal", x]];
    if (![[NSFileManager defaultManager] fileExistsAtPath:p]) [d writeToFile:p atomically:YES];
}
static id (*o1)(id, SEL, NSString *, MTLCompileOptions *, NSError **);
static id my1(id self, SEL c, NSString *s, MTLCompileOptions *o, NSError **e) {
    dump(s, o);
    if (dry) { if (e) *e = [NSError errorWithDomain:@"CAP" code:1 userInfo:@{NSLocalizedDescriptionKey: @"dry run"}]; return nil; }
    return o1(self, c, s, o, e);
}
static void (*o2)(id, SEL, NSString *, MTLCompileOptions *, MTLNewLibraryCompletionHandler);
static void my2(id self, SEL c, NSString *s, MTLCompileOptions *o, MTLNewLibraryCompletionHandler h) { dump(s, o); o2(self, c, s, o, h); }
static NSString *nm(id self, SEL c) { return @"Intel Iris Xe Graphics"; }
static BOOL no(id self, SEL c) { return NO; }
static BOOL yes(id self, SEL c) { return YES; }
static NSUInteger tier2(id self, SEL c) { return 1; }
static BOOL fam(id self, SEL c, NSInteger f) { return f == 2001 || f == 2002 || (f >= 3001 && f <= 3003) || f == 5001; }
__attribute__((constructor)) static void start(void) {
    const char *d = getenv("CAP_DIR"); if (!d) return;
    dir = @(d); dry = getenv("CAP_DRY") != NULL;
    id<MTLDevice> dev = MTLCreateSystemDefaultDevice(); if (!dev) { fprintf(stderr, "CAP no Metal device\n"); return; }
    fprintf(stderr, "CAP device %s class %s unified %d tier %lu\n", dev.name.UTF8String, object_getClassName(dev), dev.hasUnifiedMemory, (unsigned long)dev.argumentBuffersSupport);
    Class k = object_getClass(dev); SEL a = @selector(newLibraryWithSource:options:error:), b = @selector(newLibraryWithSource:options:completionHandler:);
    Method ma = class_getInstanceMethod(k, a), mb = class_getInstanceMethod(k, b);
    o1 = (void *)method_getImplementation(ma); class_replaceMethod(k, a, (IMP)my1, method_getTypeEncoding(ma));
    o2 = (void *)method_getImplementation(mb); class_replaceMethod(k, b, (IMP)my2, method_getTypeEncoding(mb));
    if (getenv("CAP_SPOOF")) {
        class_replaceMethod(k, @selector(name), (IMP)nm, "@@:"); class_replaceMethod(k, @selector(hasUnifiedMemory), (IMP)no, "B@:");
        class_replaceMethod(k, @selector(supportsFamily:), (IMP)fam, "B@:q"); class_replaceMethod(k, @selector(argumentBuffersSupport), (IMP)tier2, "Q@:");
        class_replaceMethod(k, @selector(supportsShaderBarycentricCoordinates), (IMP)yes, "B@:");
    }
}
