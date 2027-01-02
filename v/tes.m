// tes <plugin> <translator> <metallib>...: reads each library as the Metal layer does and translates every function in it. Prints what is refused.
#import <Foundation/Foundation.h>
#include <dlfcn.h>
int main(int c, char **v) { @autoreleasepool {
    void *h = dlopen(v[1], RTLD_NOW), *t = dlopen(v[2], RTLD_NOW); if (!h || !t) { printf("dlopen: %s\n", dlerror()); return 2; }
    NSDictionary *(*rd)(NSData *, NSDictionary **, NSDictionary **) = dlsym(h, "nvmtl_translate_metallib");
    int (*tr)(const char *, const char *, uint8_t **, size_t *, char *, size_t) = dlsym(t, "nvmtl_translate"); if (!rd || !tr) { puts("symbol missing"); return 2; }
    int all = 0, good = 0; const char *show = getenv("SHOW"); NSCountedSet *why = [NSCountedSet new];
    for (int i = 3; i < c; i++) @autoreleasepool {
        NSDictionary *st = nil, *air = nil; NSDictionary *f = rd([NSData dataWithContentsOfFile:@(v[i])], &st, &air); int ok = 0, no = 0;
        for (NSString *n in st) { NSString *ll = air[n]; uint8_t *o = NULL; size_t l = 0; char e[2048] = "";
            if (ll && !tr(ll.UTF8String, [st[n] UTF8String], &o, &l, e, sizeof e) && l) { ok++; continue; }
            no++; NSString *m = [[NSString stringWithFormat:@"%.170s", ll ? e : "no text"] stringByReplacingOccurrencesOfString:@"\n" withString:@" "]; [why addObject:m.length > 90 ? [m substringToIndex:90] : m];
            if (show && strstr(v[i], show)) { printf("   %s (%s): %s\n", n.UTF8String, [st[n] UTF8String], m.UTF8String);
                if (strstr(e, "global init")) for (NSString *g in [ll componentsSeparatedByString:@"\n"]) if ([g hasPrefix:@"@"] || [g containsString:@"sampler_state"] || [g containsString:@"%\"struct.metal::sampler"] || [g containsString:@"= type"]) printf("      | %.300s\n", g.UTF8String); } }
        all += ok + no; good += ok; printf("%-60s read %4lu  translated %4d  refused %d\n", strstr(v[i], "/System/") ?: v[i], (unsigned long)f.count, ok, no); fflush(stdout);
    }
    printf("TOTAL %d of %d\n", good, all); for (NSString *m in why) printf("%5lu x %s\n", (unsigned long)[why countForObject:m], m.UTF8String);
    return 0; } }
