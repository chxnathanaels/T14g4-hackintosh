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
                NSMutableSet *k = [NSMutableSet new]; NSArray *L = [ll componentsSeparatedByString:@"\n"];
                for (NSString *g in L) if ([g hasPrefix:@"@"] && [g containsString:@"constant %\"struct.metal::sampler\""]) { [k addObject:[g componentsSeparatedByString:@" = "][0]]; printf("      | %.200s\n", g.UTF8String); }
                NSCharacterSet *id1 = [NSCharacterSet characterSetWithCharactersInString:@"abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_.$-"]; NSMutableIndexSet *said = [NSMutableIndexSet new];
                for (int round = 0; k.count && round < 5; round++) for (NSUInteger q = 0; q < L.count; q++) { NSString *g = L[q]; if ([g hasPrefix:@"@"]) continue;
                    for (NSString *w in k.allObjects) { NSRange r = [g rangeOfString:w]; if (r.location == NSNotFound) continue; NSUInteger z = NSMaxRange(r); if (z < g.length && [id1 characterIsMember:[g characterAtIndex:z]]) continue;
                        NSArray *h = [g componentsSeparatedByString:@" = "]; NSString *lhs = [h[0] stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceCharacterSet];
                        if (h.count > 1 && [lhs hasPrefix:@"%"] && ([h[1] hasPrefix:@"select"] || [h[1] hasPrefix:@"getelementptr"] || [h[1] hasPrefix:@"load"] || [h[1] hasPrefix:@"phi"])) [k addObject:lhs];
                        if (![said containsIndex:q]) { [said addIndex:q]; printf("      | %lu %.260s\n", (unsigned long)q, g.UTF8String); } break; } }
                if (strstr(e, "bool stage")) for (NSString *g in L) if ([g containsString:@"fragment_input"] || [g hasPrefix:@"define"] || [g containsString:@"vertex_output"] || [g containsString:@"i1 %"] ) printf("      | %.400s\n", g.UTF8String); } }
        all += ok + no; good += ok; printf("%-60s read %4lu  translated %4d  refused %d\n", strstr(v[i], "/System/") ?: v[i], (unsigned long)f.count, ok, no); fflush(stdout);
    }
    printf("TOTAL %d of %d\n", good, all); for (NSString *m in why) printf("%5lu x %s\n", (unsigned long)[why countForObject:m], m.UTF8String);
    return 0; } }
