// gerak: plays the desktop's own animations with a few windows of its own and measures how evenly the pictures reach the screen.
// Reads XeGfx's counter of shown pictures (debug.xeaccel_iop_ok) every 0.5 ms. Changes nothing. gerak <name of the round>
#import <Cocoa/Cocoa.h>
#include <sys/sysctl.h>
#include <pthread.h>
#include <mach/mach_time.h>
static double now(void) { static mach_timebase_info_data_t b; if (!b.denom) mach_timebase_info(&b); return mach_absolute_time() * (double)b.numer / b.denom / 1e6; }
static long shown(void) { unsigned char v[8] = {0}; size_t n = sizeof v; if (sysctlbyname("debug.xeaccel_iop_ok", v, &n, 0, 0)) return -1; return n == 4 ? *(unsigned *)v : *(long *)v; }
static double T[200000]; static volatile int N; static volatile int stopIt;
static void *watch(void *x) { long a = shown(), b; while (!stopIt) { b = shown(); if (b != a && N < 200000) { T[N] = now(); N = N + 1; a = b; } usleep(500); } return 0; }
static void spin(double ms) { [[NSRunLoop currentRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:ms / 1000]]; }
static void report(const char *round, const char *what, double from, double to) {     // what the eye sees: pauses inside the movement
  int n = 0, late = 0, bad = 0; double worst = 0, last = 0, first = 0;
  for (int i = 0; i < N; i++) if (T[i] >= from && T[i] <= to) { if (n) { double d = T[i] - last; if (d > 25) late++; if (d > 50) bad++; if (d > worst && d < 400) worst = d; } else first = T[i]; last = T[i]; n++; }
  printf("%-12s %-16s gambar %3d dalam %4.0f ms (%4.1f/dtk) | jeda >25 ms %2d | >50 ms %2d | terpanjang %3.0f ms\n", round, what, n, last - first, last > first ? (n - 1) * 1000 / (last - first) : 0, late, bad, worst); fflush(stdout);
}
@interface V : NSView @end
@implementation V
- (void)drawRect:(NSRect)r { NSGradient *g = [[NSGradient alloc] initWithStartingColor:[NSColor systemTealColor] endingColor:[NSColor systemIndigoColor]]; [g drawInRect:self.bounds angle:35];
  for (int i = 0; i < 24; i++) [@"Contoh isi jendela, supaya mirip jendela biasa dengan tulisan di dalamnya." drawAtPoint:NSMakePoint(24, 18 + i * 22) withAttributes:@{NSFontAttributeName: [NSFont systemFontOfSize:14], NSForegroundColorAttributeName: NSColor.whiteColor}]; }
@end
int main(int argc, char **argv) { @autoreleasepool {
  const char *round = argc > 1 ? argv[1] : "tes"; [NSApplication sharedApplication];
  if (argc > 1 && !strcmp(argv[1], "motion")) { puts(NSWorkspace.sharedWorkspace.accessibilityDisplayShouldReduceMotion ? "off" : "on"); return 0; }     // are animations on?
  [NSApp setActivationPolicy:NSApplicationActivationPolicyRegular]; [NSApp finishLaunching];
  if (!strcmp(round, "pasangan")) {     // the other app: one window on the desktop, until the first app is gone
    NSRect r = NSScreen.mainScreen.visibleFrame; NSWindow *p = [[NSWindow alloc] initWithContentRect:NSMakeRect(r.origin.x + 120, r.origin.y + 90, r.size.width * .6, r.size.height * .7) styleMask:NSWindowStyleMaskTitled backing:NSBackingStoreBuffered defer:NO];
    p.title = @"Pasangan, jangan disentuh"; p.contentView = [V new]; [p makeKeyAndOrderFront:nil]; pid_t first = argc > 2 ? atoi(argv[2]) : 0; double b = now(); while (first > 1 && !kill(first, 0) && now() - b < 120000) spin(200); return 0; }
  if (shown() < 0 && !getenv("GERAK_TES")) { puts("XeGfx tidak jalan"); return 2; }
  NSRect s = NSScreen.mainScreen.visibleFrame; NSMutableArray *w = [NSMutableArray array];
  for (int i = 0; i < 4; i++) { NSWindow *x = [[NSWindow alloc] initWithContentRect:NSMakeRect(s.origin.x + 60 + i * 110, s.origin.y + 60 + i * 50, s.size.width * .5, s.size.height * .6) styleMask:NSWindowStyleMaskTitled | NSWindowStyleMaskClosable | NSWindowStyleMaskMiniaturizable | NSWindowStyleMaskResizable backing:NSBackingStoreBuffered defer:NO];
    x.releasedWhenClosed = NO; x.title = @"Jangan disentuh"; x.contentView = [V new]; x.collectionBehavior = NSWindowCollectionBehaviorFullScreenPrimary; [x makeKeyAndOrderFront:nil]; [w addObject:x]; }
  [NSApp activateIgnoringOtherApps:YES]; spin(1500); pthread_t t; pthread_create(&t, 0, watch, 0);
  if (!strncmp(round, "r-", 2)) {     // one kind of movement at a fixed pace, the same number of times whatever the setting: gerak r-kecil 24
    stopIt = 1; pthread_join(t, 0); double secs = argc > 2 ? atof(argv[2]) : 24, step = 1250; NSWindow *x = w.lastObject; __block int spaces = 0; const char *k = round + 2; int acts = 0;
    [NSWorkspace.sharedWorkspace.notificationCenter addObserverForName:NSWorkspaceActiveSpaceDidChangeNotification object:nil queue:nil usingBlock:^(NSNotification *n) { spaces++; }];
    NSTextField *l = [NSTextField labelWithString:@"0"]; l.frame = NSMakeRect(400, 6, 90, 18); [x.contentView addSubview:l];
    NSURL *m = [NSURL fileURLWithPath:@"/System/Applications/Mission Control.app"]; NSWorkspaceOpenConfiguration *o = [NSWorkspaceOpenConfiguration configuration];
    BOOL sp = !strcmp(k, "space"), mi = !strcmp(k, "mission"), ke = !strcmp(k, "kecil"); if (!sp && !mi && !ke && strcmp(k, "diam")) return 3;
    NSURL *me = NSBundle.mainBundle.bundleURL, *you = [[me URLByDeletingLastPathComponent] URLByAppendingPathComponent:@"Pasangan.app"];
    if (sp) { for (int i = 0; i < 3; i++) [w[i] orderOut:nil]; spin(500); __block int full = 0; [NSNotificationCenter.defaultCenter addObserverForName:NSWindowDidEnterFullScreenNotification object:x queue:nil usingBlock:^(NSNotification *n) { full = 1; }];
      for (int k = 0; k < 2 && !full; k++) { if (!(x.styleMask & NSWindowStyleMaskFullScreen)) [x toggleFullScreen:nil]; for (int i = 0; i < 40 && !full; i++) spin(200); } printf("PENUH %d\n", full); spin(1000); NSWorkspaceOpenConfiguration *p = [NSWorkspaceOpenConfiguration configuration]; p.arguments = @[@"pasangan", [NSString stringWithFormat:@"%d", getpid()]];
      [NSWorkspace.sharedWorkspace openApplicationAtURL:you configuration:p completionHandler:nil]; spin(3000); } else spin(2000);
    spaces = 0; puts("MULAI"); fflush(stdout); long f = shown(); double b = now();
    while (now() - b < secs * 1000 || (acts & 1)) {
      if (ke) { if (acts & 1) [x deminiaturize:nil]; else [x miniaturize:nil]; }
      if (mi) [NSWorkspace.sharedWorkspace openApplicationAtURL:m configuration:o completionHandler:nil];
      if (sp) [NSWorkspace.sharedWorkspace openApplicationAtURL:(acts & 1 ? you : me) configuration:o completionHandler:nil];
      if (!sp && !mi && !ke) l.stringValue = [NSString stringWithFormat:@"%d", acts];
      acts++; spin(b + acts * step - now()); }
    double d = (now() - b) / 1000; f = shown() - f; printf("GERAK %d gambar %.1f space %d\n", acts, f / d, spaces); fflush(stdout);
    if (sp) { [NSWorkspace.sharedWorkspace openApplicationAtURL:me configuration:o completionHandler:nil]; spin(1500); [x toggleFullScreen:nil]; spin(2500); }
    for (NSWindow *y in w) [y close]; spin(200); return 0; }
  NSWindow *x = w.lastObject; double a; NSURL *mc = [NSURL fileURLWithPath:@"/System/Applications/Mission Control.app"]; NSWorkspaceOpenConfiguration *c = [NSWorkspaceOpenConfiguration configuration];
  if (!strcmp(round, "penuh")) { x.contentView.wantsLayer = YES;
    for (int k = 0; k < 6; k++) { a = now(); [x toggleFullScreen:nil]; spin(2600); report(round, k & 1 ? "keluar-penuh" : "layar-penuh", a, now()); }
    stopIt = 1; pthread_join(t, 0); return 0; }
  for (int k = 0; k < 3; k++) {
    a = now(); [x miniaturize:nil]; spin(900); report(round, "kecilkan", a, now()); spin(300);
    a = now(); [x deminiaturize:nil]; spin(900); report(round, "besarkan", a, now()); spin(300);
    a = now(); [NSWorkspace.sharedWorkspace openApplicationAtURL:mc configuration:c completionHandler:nil]; spin(1100); report(round, "mission-buka", a, now()); spin(500);
    a = now(); [NSWorkspace.sharedWorkspace openApplicationAtURL:mc configuration:c completionHandler:nil]; spin(1100); report(round, "mission-tutup", a, now()); spin(400);
  }
  [NSApp activateIgnoringOtherApps:YES]; spin(300);
  a = now(); [x toggleFullScreen:nil]; spin(1500); report(round, "layar-penuh", a, now()); spin(500);
  a = now(); [x toggleFullScreen:nil]; spin(1500); report(round, "keluar-penuh", a, now()); spin(300);
  stopIt = 1; pthread_join(t, 0); for (NSWindow *y in w) [y close]; spin(200);
} return 0; }
