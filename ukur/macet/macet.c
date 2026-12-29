// Where is a process spinning? For one pid: every thread's name and CPU, then the call stack of the busiest ones, read a
// few dozen times. Each read stops only that one thread for some microseconds, the way a debugger does. No stackshot, no
// spindump, nothing written into the process, nothing left behind. Addresses are named here for system libraries (the
// shared cache sits at the same place in every process) and as image + offset for everything else.
#include <dlfcn.h>
#include <libproc.h>
#include <mach/mach.h>
#include <mach/mach_vm.h>
#include <mach-o/dyld_images.h>
#include <mach-o/loader.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>
#include <stddef.h>
extern kern_return_t task_read_for_pid(mach_port_name_t, int, mach_port_name_t *);
#define NI 2048
static struct { uint64_t lo, hi; char path[512], uuid[33]; } im[NI]; static int ni;
static task_t T;
static int rd(uint64_t a, void *p, size_t n) { mach_vm_size_t g = 0; return mach_vm_read_overwrite(T, a, n, (mach_vm_address_t)p, &g) == KERN_SUCCESS && g == n; }
static void images(void) {
    struct task_dyld_info d; mach_msg_type_number_t c = TASK_DYLD_INFO_COUNT; struct dyld_all_image_infos a;
    if (task_info(T, TASK_DYLD_INFO, (task_info_t)&d, &c) || !rd(d.all_image_info_addr, &a, offsetof(struct dyld_all_image_infos, processDetachedFromSharedRegion))) return;
    for (uint32_t i = 0; i < a.infoArrayCount && ni < NI; i++) {
        struct dyld_image_info x; struct mach_header_64 h; if (!rd((uint64_t)(a.infoArray + i), &x, sizeof x) || !rd((uint64_t)x.imageLoadAddress, &h, sizeof h)) continue;
        im[ni].lo = im[ni].hi = (uint64_t)x.imageLoadAddress; im[ni].path[0] = 0;
        for (size_t k = 0; k < sizeof im[ni].path - 1; k += 16) if (!rd((uint64_t)x.imageFilePath + k, im[ni].path + k, 16)) break; else if (memchr(im[ni].path + k, 0, 16)) break;
        im[ni].path[sizeof im[ni].path - 1] = 0;
        char *lc = h.sizeofcmds < 1 << 20 ? malloc(h.sizeofcmds) : NULL;
        if (lc && rd(im[ni].lo + sizeof h, lc, h.sizeofcmds)) for (uint32_t o = 0, k = 0; k < h.ncmds && o + 8 <= h.sizeofcmds; k++) {
            struct load_command *l = (void *)(lc + o); if (l->cmdsize < 8) break;
            if (l->cmd == LC_SEGMENT_64 && !strcmp(((struct segment_command_64 *)l)->segname, "__TEXT")) im[ni].hi = im[ni].lo + ((struct segment_command_64 *)l)->vmsize;
            if (l->cmd == LC_UUID) for (int b = 0; b < 16; b++) snprintf(im[ni].uuid + 2 * b, 3, "%02X", ((struct uuid_command *)l)->uuid[b]);
            o += l->cmdsize; }
        free(lc); ni++;
    }
}
static int of(uint64_t pc) { for (int i = 0; i < ni; i++) if (pc >= im[i].lo && pc < im[i].hi) return i; return -1; }
static void name(uint64_t pc, char *o, size_t n) {
    const int i = of(pc); Dl_info d;
    if (dladdr((void *)pc, &d) && d.dli_sname && (i < 0 || (uint64_t)d.dli_fbase == im[i].lo)) { const char *b = strrchr(d.dli_fname, '/'); snprintf(o, n, "%s`%s+%llu", b ? b + 1 : d.dli_fname, d.dli_sname, pc - (uint64_t)d.dli_saddr); return; }
    if (i >= 0) { const char *b = strrchr(im[i].path, '/'); snprintf(o, n, "%s+0x%llx", b ? b + 1 : im[i].path, pc - im[i].lo); return; }
    snprintf(o, n, "0x%llx (no image: code made while running)", pc);
}
struct s { char *t; int n; }; static int cmp(const void *a, const void *b) { return ((struct s *)b)->n - ((struct s *)a)->n; }
int main(int c, char **v) {
    const int pid = c > 1 ? atoi(v[1]) : 0, rounds = c > 2 ? atoi(v[2]) : 60; if (pid <= 0) return 2;
    char p[PROC_PIDPATHINFO_MAXSIZE] = ""; proc_pidpath(pid, p, sizeof p); printf("pid %d %s\n", pid, p);
    // the big system libraries of the graphics process, so that dladdr() knows their names
    for (const char **l = (const char *[]){ "/System/Library/Frameworks/WebKit.framework/WebKit", "/System/Library/Frameworks/Metal.framework/Metal", "/System/Library/Frameworks/QuartzCore.framework/QuartzCore", "/System/Library/Frameworks/CoreMedia.framework/CoreMedia", "/System/Library/Frameworks/AVFoundation.framework/AVFoundation", "/System/Library/Frameworks/CoreImage.framework/CoreImage", "/System/Library/Frameworks/IOSurface.framework/IOSurface", 0 }; *l; l++) dlopen(*l, RTLD_LAZY);
    kern_return_t k = task_read_for_pid(mach_task_self(), pid, &T); if (k) k = task_for_pid(mach_task_self(), pid, &T); if (k) { printf("no access to the process (%d %s)\n", k, mach_error_string(k)); return 1; }
    images(); printf("%d images\n", ni);
    thread_act_array_t th; mach_msg_type_number_t n = 0; if ((k = task_threads(T, &th, &n))) { printf("no threads (%d)\n", k); return 1; }
    uint64_t *cpu = calloc(n, 8), *was = calloc(n, 8); char (*nm)[64] = calloc(n, 64);
    for (int r = 0; r < 2; r++) { for (unsigned i = 0; i < n; i++) { struct thread_extended_info e; mach_msg_type_number_t ec = THREAD_EXTENDED_INFO_COUNT;
            if (!thread_info(th[i], THREAD_EXTENDED_INFO, (thread_info_t)&e, &ec)) { const uint64_t t = e.pth_user_time + e.pth_system_time; if (r) cpu[i] = t - was[i]; else was[i] = t; strlcpy(nm[i], e.pth_name, 64); } } if (!r) sleep(1); }
    for (int turn = 0; turn < 3; turn++) {
        int b = -1; for (unsigned i = 0; i < n; i++) if (cpu[i] > 10000000 && (b < 0 || cpu[i] > cpu[b])) b = i;     // more than 1% of a core
        if (b < 0) { if (!turn) printf("no busy thread\n"); break; }
        printf("\n== thread %d \"%s\": %.1f%% of a core, %.0f s since it began\n", b, nm[b], cpu[b] / 1e7, was[b] / 1e9);
        struct s st[256]; int ns = 0;
        for (int r = 0; r < rounds; r++) {
            x86_thread_state64_t s; mach_msg_type_number_t sc = x86_THREAD_STATE64_COUNT; char out[8192]; size_t o = 0; out[0] = 0;
            if (thread_get_state(th[b], x86_THREAD_STATE64, (thread_state_t)&s, &sc)) break;
            uint64_t pc = s.__rip, fp = s.__rbp;
            for (int d = 0; d < 40 && pc; d++) { char q[256]; name(d ? pc - 1 : pc, q, sizeof q); o += snprintf(out + o, sizeof out - o, "  %2d %s\n", d, q); if (o >= sizeof out - 300) break;
                uint64_t f[2]; if (!fp || (fp & 7) || !rd(fp, f, 16) || f[0] <= fp) { if (d == 0 && rd(s.__rsp, f, 8) && of(f[0]) >= 0) { name(f[0] - 1, q, sizeof q); o += snprintf(out + o, sizeof out - o, "   ? %s\n", q); } break; } fp = f[0]; pc = f[1]; }
            int i = 0; for (; i < ns; i++) if (!strcmp(st[i].t, out)) break;
            if (i < ns) st[i].n++; else if (ns < 256) { st[ns].t = strdup(out); st[ns++].n = 1; }
            usleep(7000 + r % 13 * 500);
        }
        qsort(st, ns, sizeof *st, cmp); for (int i = 0; i < ns && i < 14; i++) printf("-- %d of %d\n%s", st[i].n, rounds, st[i].t);
        cpu[b] = 0;
    }
    printf("\n== images not from macOS\n"); for (int i = 0; i < ni; i++) if (strncmp(im[i].path, "/System/", 8) && strncmp(im[i].path, "/usr/lib/", 9)) printf("%s %llx %s\n", im[i].uuid, im[i].lo, im[i].path);
    return 0;
}
