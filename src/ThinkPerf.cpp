//  ThinkPerf: Lenovo ThinkPad power mode (DYTC) for macOS. T14 Gen 4 (Raptor Lake-U) first.
//
//  On Windows, Lenovo software selects a power mode through \_SB.PC00.LPCB.EC.HKEY.DYTC and Intel DTT moves the CPU
//  power limits. macOS runs neither, so the CPU stays at the firmware's boot PL1 (about 15 W on the T14 Gen 4).
//  The firmware has a fallback for an OS without DTT: DYTC "set mode" calls HKEY.SCPF, which, when \_SB.IETM.DPTE is 0,
//  writes PL1 itself (PPL1 = CPL1, PL1S). That is the path Linux's platform_profile uses. This kext only calls DYTC:
//  the firmware picks the actual limits.
//
//  DYTC encoding (as in Linux thinkpad_acpi): cmd | function << 12 | mode << 16 | valid << 20.
//    cmd 0 query, 1 set, 2 get, 3 function capabilities. Function 0x0D = PSC; modes 3 low power, 5 balanced, 7 performance.
//  Mode per power source: boot-arg tpmode=AC,BAT (default 7,5), sysctl debug.tp_mode="7,5" at runtime, "0" = leave alone.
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
static volatile int gAcMode = 7, gBatMode = 5;
static volatile bool gAuto = true;
static volatile int gLastAC = -1, gApplied = -1;
static uint32_t gQuery = 0, gCaps = 0, gGet = 0, gSetRes = 0, gSetCount = 0, gReapply = 0;
static bool gQueryOk = false, gCapsOk = false, gPsc = false;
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

static bool setMode(int mode) {
	if (!gPsc || mode < 1 || mode > 8) return false;
	const uint32_t cmd = 1u | (0x0Du << 12) | ((uint32_t)mode << 16) | (1u << 20);
	uint32_t out = 0;
	if (!dytc(cmd, out)) return false;
	gSetRes = out; gSetCount++;
	uint32_t g = 0;
	if (dytc(2, g)) gGet = g;
	const uint32_t fn = (gGet >> 8) & 0xF, md = (gGet >> 12) & 0xF;
	tpLog("set PSC mode %d -> result 0x%x, get 0x%x (function 0x%x mode %u)", mode, out, gGet, fn, md);
	gApplied = mode;
	publish();
	return true;
}

static void tick(thread_call_param_t, thread_call_param_t) {
	if (gAuto && gPsc) {
		int ac = gLastAC;
		if (gPwrSrc) {
			if (auto c = OSDynamicCast(OSBoolean, gPwrSrc->getProperty("ExternalConnected"))) ac = c->isTrue() ? 1 : 0;
		} else ac = 1;   // no battery service yet: treat as AC
		const int want = ac ? gAcMode : gBatMode;
		if (ac != gLastAC) {
			gLastAC = ac;
			if (want > 0) { tpLog("power %s", ac ? "AC" : "battery"); setMode(want); }
		} else if (want > 0) {
			// firmware may reset the mode (sleep/wake, Fn shortcuts): check every tick, re-apply if it changed
			uint32_t g = 0;
			if (dytc(2, g)) {
				gGet = g;
				const uint32_t fn = (g >> 8) & 0xF, md = (g >> 12) & 0xF;
				if (fn != 0xD || (int)md != want) { gReapply++; tpLog("mode changed to function 0x%x mode %u, re-applying %d", fn, md, want); setMode(want); }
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
	snprintf(s, sizeof(s), "query 0x%x%s caps 0x%x%s psc %d | get 0x%x (fn 0x%x mode %u) | auto %s ac %d bat %d | applied %d sets %u reapply %u last-result 0x%x",
	         gQuery, gQueryOk ? "" : "(fail)", gCaps, gCapsOk ? "" : "(fail)", gPsc, gGet, (gGet >> 8) & 0xF, (gGet >> 12) & 0xF,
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
		else if (sscanf(buf, "%d,%d", &a, &b) == 2 && a >= 0 && a <= 8 && b >= 0 && b <= 8) {
			gAcMode = a; gBatMode = b; gAuto = true; gLastAC = -1; tpLog("modes AC %d battery %d", a, b);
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
		if (sscanf(m, "%d,%d", &a, &b) == 2 && a >= 0 && a <= 8 && b >= 0 && b <= 8) { gAcMode = a; gBatMode = b; }
		else if (m[0] == '0') gAuto = false;
	}
	gQueryOk = dytc(0, gQuery);
	gCapsOk = dytc(3, gCaps);
	dytc(2, gGet);
	// query: bit 8 = DYTC enabled. Capabilities (cmd 3): FCAP in bits 16..31, bit (16 + function) per function.
	const bool enabled = gQueryOk && (gQuery & 0x100);
	gPsc = enabled && gCapsOk && ((gCaps >> (16 + 0x0D)) & 1);
	tpLog("query 0x%x (%s), capabilities 0x%x, PSC %s, get 0x%x", gQuery, enabled ? "enabled" : "NOT enabled (WNTF/TATC?)",
	      gCaps, gPsc ? "yes" : "no", gGet);
	publish();
	setProperty("Version", "0.1.0");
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
