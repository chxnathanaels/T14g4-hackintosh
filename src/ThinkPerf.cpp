//  ThinkPerf: Lenovo ThinkPad power mode (DYTC) for macOS. T14 Gen 4 (Raptor Lake-U) first.
//
//  On Windows, Lenovo software selects a power mode through \_SB.PC00.LPCB.EC.HKEY.DYTC and Intel DTT moves the CPU
//  power limits. macOS runs neither, so the CPU stays at the firmware's boot PL1 (about 15 W on the T14 Gen 4).
//  The firmware has a fallback for an OS without DTT: DYTC "set mode" calls HKEY.SCPF, which, when \_SB.IETM.DPTE is 0,
//  writes PL1 itself (PPL1 = CPL1, PL1S). That is the path Linux's platform_profile uses. This kext only calls DYTC:
//  the firmware picks the actual limits.
//
//  DYTC encoding (as in Linux thinkpad_acpi): cmd | function << 12 | mode << 16 | valid << 20.
//    cmd 0 query, 1 set, 2 get, 3 function capabilities. Function 0x0B = MMC: mode 2 performance, 3 low power, 15 balanced
//    (balanced = MMC off). MMC is one of the functions DYTC accepts without Intel DTT (\_SB.IETM.DPTE = 0); PSC (0x0D)
//    returns 6 without DTT. Set returns bit 0 = 1 on success (2, 6, 8, 0x0A are errors).
//  Mode per power source: boot-arg tpmode=AC,BAT (default 2,15), sysctl debug.tp_mode="2,15" at runtime, "0" = leave alone.
//  Function 0x0E is checked before MMC when DYTC applies a policy, so it is switched off for performance and restored to
//  its boot state for balanced (-tpkeep0e leaves it alone).
//  Status: sysctl debug.tp_stat, ioreg properties of ThinkPerf. Boot-arg -tpoff disables it.
#include <IOKit/IOService.h>
#include <IOKit/IOLib.h>
#include <IOKit/acpi/IOACPIPlatformDevice.h>
#include <kern/thread_call.h>
#include <sys/sysctl.h>
#include <libkern/OSAtomic.h>

extern "C" {
#include <pexpert/pexpert.h>
}

class ThinkPerf : public IOService {
	OSDeclareDefaultStructors(ThinkPerf)
public:
	bool start(IOService *provider) override;
	void stop(IOService *provider) override;
};
OSDefineMetaClassAndStructors(ThinkPerf, IOService)

static IOACPIPlatformDevice *gHkey = nullptr;
static ThinkPerf *gSelf = nullptr;
static IOService *gPwrSrc = nullptr;
static IONotifier *gPwrNotifier = nullptr;
static thread_call_t gTick = nullptr;
static volatile int gAcMode = 2, gBatMode = 15;
static volatile bool gAuto = true;
static volatile int gLastAC = -1, gApplied = -1;
static uint32_t gQuery = 0, gCaps = 0, gGet = 0, gSetRes = 0, gSetCount = 0, gReapply = 0;
static bool gQueryOk = false, gCapsOk = false, gPsc = false;   // gPsc: MMC supported (name kept)
static volatile bool gFailed = false;
static bool gF0eBoot = false, gF0eSupported = false, gKeepF0e = false;   // function 0x0E: on at boot? (checked before MMC in SCPF)   // last set rejected: no retries until the power source or mode setting changes
static char gLog[1024];

static void tpLog(const char *fmt, ...) __attribute__((format(printf, 1, 2)));
static void tpLog(const char *fmt, ...) {
	char line[160];
	va_list ap; va_start(ap, fmt); vsnprintf(line, sizeof(line), fmt, ap); va_end(ap);
	IOLog("ThinkPerf: %s\n", line);
	size_t used = strlen(gLog), add = strlen(line) + 1;
	if (used + add >= sizeof(gLog)) { gLog[0] = 0; }
	strlcat(gLog, line, sizeof(gLog)); strlcat(gLog, "\n", sizeof(gLog));
}

static bool dytc(uint32_t arg, uint32_t &out) {
	if (!gHkey) return false;
	OSNumber *n = OSNumber::withNumber(arg, 32);
	if (!n) return false;
	OSObject *params[1] = {n};
	UInt32 res = 0;
	IOReturn r = gHkey->evaluateInteger("DYTC", &res, params, 1);
	n->release();
	if (r != kIOReturnSuccess) { tpLog("DYTC(0x%x) failed: 0x%x", arg, r); return false; }
	out = res;
	return true;
}

static void publish() {
	if (!gSelf) return;
	gSelf->setProperty("DYTC-query", gQuery, 32);
	gSelf->setProperty("DYTC-capabilities", gCaps, 32);
	gSelf->setProperty("DYTC-get", gGet, 32);
	gSelf->setProperty("DYTC-last-set-result", gSetRes, 32);
	gSelf->setProperty("Mode-applied", (unsigned long long)(gApplied < 0 ? 0 : gApplied), 32);
}

static bool validMode(int m) { return m == 2 || m == 3 || m == 15; }
// get: bit0 ok, function (CICF) in 8..11, mode (CICM) in 12..15, enabled-function flags in 16..31 (bit 16+f).
static bool modeIs(uint32_t get, int want) {
	const bool mmc = (get >> (16 + 0x0B)) & 1, f0e = (get >> (16 + 0x0E)) & 1;
	const uint32_t fn = (get >> 8) & 0xF, md = (get >> 12) & 0xF;
	if (want == 15) return !mmc;
	return mmc && fn == 0xB && (int)md == want && (gKeepF0e || !f0e);
}
static bool f0e(bool on) {   // DYTC function 0x0E only takes mode 0xF; valid bit = on/off
	const uint32_t cmd = 1u | (0x0Eu << 12) | (0xFu << 16) | ((on ? 1u : 0u) << 20);
	uint32_t out = 0;
	if (!dytc(cmd, out)) return false;
	tpLog("function 0x0E %s (cmd 0x%x) -> 0x%x", on ? "on" : "off", cmd, out);
	return out & 1;
}

static bool setMode(int mode) {
	if (!gPsc || !validMode(mode)) return false;
	const uint32_t valid = mode == 15 ? 0 : 1;
	// 0x0E wins over MMC in SCPF: off for performance/low power, back to its boot state for balanced
	if (gF0eSupported && !gKeepF0e) f0e(mode == 15 ? gF0eBoot : false);
	const uint32_t cmd = 1u | (0x0Bu << 12) | ((uint32_t)mode << 16) | (valid << 20);
	uint32_t out = 0;
	if (!dytc(cmd, out)) { gFailed = true; return false; }
	gSetRes = out; gSetCount++;
	uint32_t g = 0;
	if (dytc(2, g)) gGet = g;
	const uint32_t fn = (gGet >> 8) & 0xF, md = (gGet >> 12) & 0xF;
	gFailed = !(out & 1);
	tpLog("set MMC mode %d (cmd 0x%x) -> result 0x%x%s, get 0x%x (function 0x%x mode %u)", mode, cmd, out,
	      gFailed ? " REJECTED" : "", gGet, fn, md);
	gApplied = gFailed ? -1 : mode;
	publish();
	return !gFailed;
}

static void tick(thread_call_param_t, thread_call_param_t) {
	if (gAuto && gPsc) {
		int ac = gLastAC;
		if (gPwrSrc) {
			if (auto c = OSDynamicCast(OSBoolean, gPwrSrc->getProperty("ExternalConnected"))) ac = c->isTrue() ? 1 : 0;
		} else ac = 1;   // no battery service yet: treat as AC
		const int want = ac ? gAcMode : gBatMode;
		if (ac != gLastAC) {
			gLastAC = ac; gFailed = false;
			if (want > 0) { tpLog("power %s", ac ? "AC" : "battery"); setMode(want); }
		} else if (want > 0 && !gFailed) {
			// firmware may reset the mode (sleep/wake, Fn shortcuts): check every tick, re-apply if it changed
			uint32_t g = 0;
			if (dytc(2, g)) {
				gGet = g;
				const uint32_t fn = (g >> 8) & 0xF, md = (g >> 12) & 0xF;
				if (!modeIs(g, want)) { gReapply++; tpLog("mode changed to function 0x%x mode %u, re-applying %d", fn, md, want); setMode(want); }
			}
		}
	}
	uint64_t dl; clock_interval_to_deadline(5, kSecondScale, &dl);
	if (gTick) thread_call_enter_delayed(gTick, dl);
}

static bool pwrPublished(void *, void *, IOService *svc, IONotifier *) {
	if (!svc || gPwrSrc) return true;
	svc->retain(); gPwrSrc = svc; gLastAC = -1;
	tpLog("watching %s", svc->getName());
	return true;
}

// ---- sysctl
static int statSysctl SYSCTL_HANDLER_ARGS {
	char s[256];
	snprintf(s, sizeof(s), "query 0x%x%s caps 0x%x%s mmc %d%s | get 0x%x (fn 0x%x mode %u) | auto %s ac %d bat %d | applied %d sets %u reapply %u last-result 0x%x",
	         gQuery, gQueryOk ? "" : "(fail)", gCaps, gCapsOk ? "" : "(fail)", gPsc, gFailed ? " REJECTED" : "", gGet, (gGet >> 8) & 0xF, (gGet >> 12) & 0xF,
	         gAuto ? "on" : "off", gAcMode, gBatMode, gApplied, gSetCount, gReapply, gSetRes);
	return sysctl_handle_string(oidp, s, 0, req);
}
SYSCTL_PROC(_debug, OID_AUTO, tp_stat, CTLTYPE_STRING | CTLFLAG_RD | CTLFLAG_ANYBODY | CTLFLAG_LOCKED, nullptr, 0, statSysctl, "A", "");
static int logSysctl SYSCTL_HANDLER_ARGS { return sysctl_handle_string(oidp, gLog, 0, req); }
SYSCTL_PROC(_debug, OID_AUTO, tp_log, CTLTYPE_STRING | CTLFLAG_RD | CTLFLAG_ANYBODY | CTLFLAG_LOCKED, nullptr, 0, logSysctl, "A", "");
static int modeSysctl SYSCTL_HANDLER_ARGS {
	char buf[16];
	snprintf(buf, sizeof(buf), gAuto ? "%d,%d" : "0", gAcMode, gBatMode);
	const int e = sysctl_handle_string(oidp, buf, sizeof(buf), req);
	if (!e && req->newptr) {
		int a = 0, b = 0;
		if (buf[0] == '0' && (buf[1] == 0 || buf[1] == '\n')) { gAuto = false; tpLog("auto off"); }
		else if (sscanf(buf, "%d,%d", &a, &b) == 2 && (a == 0 || validMode(a)) && (b == 0 || validMode(b))) {
			gAcMode = a; gBatMode = b; gAuto = true; gLastAC = -1; gFailed = false; tpLog("modes AC %d battery %d", a, b);
		} else return EINVAL;
	}
	return e;
}
SYSCTL_PROC(_debug, OID_AUTO, tp_mode, CTLTYPE_STRING | CTLFLAG_RW | CTLFLAG_LOCKED, nullptr, 0, modeSysctl, "A", "");

bool ThinkPerf::start(IOService *provider) {
	if (!IOService::start(provider)) return false;
	if (PE_parse_boot_argn("-tpoff", nullptr, 0)) { IOLog("ThinkPerf: disabled (-tpoff)\n"); return false; }
	gHkey = OSDynamicCast(IOACPIPlatformDevice, provider);
	if (!gHkey) return false;
	gHkey->retain(); gSelf = this;
	sysctl_register_oid(&sysctl__debug_tp_stat); sysctl_register_oid(&sysctl__debug_tp_log); sysctl_register_oid(&sysctl__debug_tp_mode);

	char m[16] {};
	if (PE_parse_boot_argn("tpmode", m, sizeof(m))) {
		int a, b;
		if (sscanf(m, "%d,%d", &a, &b) == 2 && (a == 0 || validMode(a)) && (b == 0 || validMode(b))) { gAcMode = a; gBatMode = b; }
		else if (m[0] == '0') gAuto = false;
	}
	gQueryOk = dytc(0, gQuery);
	gCapsOk = dytc(3, gCaps);
	dytc(2, gGet);
	// query: bit 8 = DYTC enabled. Capabilities (cmd 3): FCAP in bits 16..31, bit (16 + function) per function.
	const bool enabled = gQueryOk && (gQuery & 0x100);
	gPsc = enabled && gCapsOk && ((gCaps >> (16 + 0x0B)) & 1);
	gF0eSupported = gCapsOk && ((gCaps >> (16 + 0x0E)) & 1);
	gF0eBoot = (gGet >> (16 + 0x0E)) & 1;
	gKeepF0e = PE_parse_boot_argn("-tpkeep0e", nullptr, 0);
	tpLog("query 0x%x (%s), capabilities 0x%x, MMC %s, get 0x%x, 0x0E %s at boot%s", gQuery, enabled ? "enabled" : "NOT enabled (WNTF/TATC?)",
	      gCaps, gPsc ? "yes" : "no", gGet, gF0eBoot ? "on" : "off", gKeepF0e ? " (kept, -tpkeep0e)" : "");
	publish();
	setProperty("Version", "0.1.2");
	if (gPsc) {
		if (auto dict = IOService::serviceMatching("IOPMPowerSource")) {
			gPwrNotifier = IOService::addMatchingNotification(gIOPublishNotification, dict, pwrPublished, nullptr);
			dict->release();
		}
		gTick = thread_call_allocate(tick, nullptr);
		if (gTick) { uint64_t dl; clock_interval_to_deadline(3, kSecondScale, &dl); thread_call_enter_delayed(gTick, dl); }
	}
	registerService();
	return true;
}

void ThinkPerf::stop(IOService *provider) {
	if (gTick) { thread_call_cancel_wait(gTick); thread_call_free(gTick); gTick = nullptr; }
	if (gPwrNotifier) { gPwrNotifier->remove(); gPwrNotifier = nullptr; }
	OSSafeReleaseNULL(gPwrSrc);
	sysctl_unregister_oid(&sysctl__debug_tp_stat); sysctl_unregister_oid(&sysctl__debug_tp_log); sysctl_unregister_oid(&sysctl__debug_tp_mode);
	OSSafeReleaseNULL(gHkey); gSelf = nullptr;
	IOService::stop(provider);
}
