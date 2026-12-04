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
//  Fan: on AC in performance mode the fan goes to level 7 (HKEY.MHAT bit 18, what YogaSMC's fan toggle uses) when the CPU
//  package reaches tpfan ON (default 70 C) and back to EC automatic at OFF (default 55 C). Boot-arg tpfan=ON,OFF, tpfan=0
//  off; sysctl debug.tp_fan="70,55" or "0". Package temperature from MSR 0x1B1 / TjMax from MSR 0x1A2.
//  Status: sysctl debug.tp_stat, ioreg properties of ThinkPerf. Boot-arg -tpoff disables it.
#include <IOKit/IOService.h>
#include <IOKit/IOLib.h>
#include <IOKit/acpi/IOACPIPlatformDevice.h>
#include <IOKit/pci/IOPCIDevice.h>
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
static volatile int gFanOn = 70, gFanOff = 55;   // 0 = fan control off
static int gTjMax = 100, gTemp = 0;
static bool gFanMax = false;
static uint32_t gFanSwitches = 0, gTicks = 0;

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

static inline uint64_t rdmsr(uint32_t msr) {
	uint32_t lo, hi;
	asm volatile("rdmsr" : "=a"(lo), "=d"(hi) : "c"(msr));
	return ((uint64_t)hi << 32) | lo;
}
static int pkgTemp() {   // IA32_PACKAGE_THERM_STATUS digital readout (bits 22:16, valid bit 31 not used on package)
	const uint64_t v = rdmsr(0x1B1);
	const int dts = (int)((v >> 16) & 0x7F);
	return gTjMax - dts;
}
static bool fanMax(bool on) {
	if (!gHkey) return false;
	OSNumber *n = OSNumber::withNumber(on ? (1u << 18) : 0u, 32);
	if (!n) return false;
	OSObject *params[1] = {n};
	UInt32 res = 0;
	IOReturn r = gHkey->evaluateInteger("MHAT", &res, params, 1);
	n->release();
	if (r != kIOReturnSuccess || !res) { tpLog("fan %s: MHAT failed (0x%x, %u)", on ? "max" : "auto", r, res); return false; }
	gFanMax = on; gFanSwitches++;
	tpLog("fan %s at %d C", on ? "level 7" : "auto", gTemp);
	return true;
}
static void fanTick(bool perfOnAC) {
	gTemp = pkgTemp();
	if (gFanOn <= 0 || !perfOnAC) { if (gFanMax) fanMax(false); return; }
	if (!gFanMax && gTemp >= gFanOn) fanMax(true);
	else if (gFanMax && gTemp <= gFanOff) fanMax(false);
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
	gTicks++;
	int ac = gLastAC;
	if (gPwrSrc) {
		if (auto c = OSDynamicCast(OSBoolean, gPwrSrc->getProperty("ExternalConnected"))) ac = c->isTrue() ? 1 : 0;
	} else ac = 1;   // no battery service yet: treat as AC
	if (gAuto && gPsc) {
		const int want = ac ? gAcMode : gBatMode;
		if (ac != gLastAC) {
			gLastAC = ac; gFailed = false;
			if (want > 0) { tpLog("power %s", ac ? "AC" : "battery"); setMode(want); }
		} else if (want > 0 && !gFailed && gTicks % 3 == 0) {
			// firmware may reset the mode (sleep/wake, sensors): check, re-apply if it changed
			uint32_t g = 0;
			if (dytc(2, g)) {
				gGet = g;
				const uint32_t fn = (g >> 8) & 0xF, md = (g >> 12) & 0xF;
				if (!modeIs(g, want)) { gReapply++; tpLog("mode changed to function 0x%x mode %u, re-applying %d", fn, md, want); setMode(want); }
			}
		}
	}
	fanTick(ac == 1 && gApplied == 2);
	uint64_t dl; clock_interval_to_deadline(2, kSecondScale, &dl);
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
	char s[320];
	snprintf(s, sizeof(s), "query 0x%x%s caps 0x%x%s mmc %d%s | get 0x%x (fn 0x%x mode %u) | auto %s ac %d bat %d | applied %d sets %u reapply %u last-result 0x%x | temp %d C fan %s (on %d off %d, switches %u)",
	         gQuery, gQueryOk ? "" : "(fail)", gCaps, gCapsOk ? "" : "(fail)", gPsc, gFailed ? " REJECTED" : "", gGet, (gGet >> 8) & 0xF, (gGet >> 12) & 0xF,
	         gAuto ? "on" : "off", gAcMode, gBatMode, gApplied, gSetCount, gReapply, gSetRes,
	         gTemp, gFanMax ? "level 7" : "auto", gFanOn, gFanOff, gFanSwitches);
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
static int fanSysctl SYSCTL_HANDLER_ARGS {
	char buf[16];
	snprintf(buf, sizeof(buf), gFanOn > 0 ? "%d,%d" : "0", gFanOn, gFanOff);
	const int e = sysctl_handle_string(oidp, buf, sizeof(buf), req);
	if (!e && req->newptr) {
		int a = 0, b = 0;
		if (buf[0] == '0' && (buf[1] == 0 || buf[1] == '\n')) { gFanOn = 0; tpLog("fan control off"); }
		else if (sscanf(buf, "%d,%d", &a, &b) == 2 && a > b && b >= 30 && a <= 100) { gFanOn = a; gFanOff = b; tpLog("fan on %d off %d", a, b); }
		else return EINVAL;
	}
	return e;
}
SYSCTL_PROC(_debug, OID_AUTO, tp_fan, CTLTYPE_STRING | CTLFLAG_RW | CTLFLAG_LOCKED, nullptr, 0, fanSysctl, "A", "");

// ---- idle diagnostic (debug.tp_idle): package C-state limit + PCIe ASPM/LTR/L1SS/D-state per device. Read-only.
static int idleSysctl SYSCTL_HANDLER_ARGS {
	const size_t cap = 12288;
	char *s = (char *)IOMalloc(cap);
	if (!s) return ENOMEM;
	size_t n = 0;
#define APP(...) do { if (n < cap) n += snprintf(s + n, cap - n, __VA_ARGS__); } while (0)
	const uint64_t e2 = rdmsr(0xE2);
	APP("MSR 0xE2 = 0x%llx: pkg C-state limit %llu%s\n", e2, e2 & 0xF, (e2 >> 15) & 1 ? " (locked)" : "");
	{	// Measured residency over 2 s, straight from the hardware counters (independent of powermetrics).
		static const uint32_t ms[] = {0x60D, 0x3F8, 0x3F9, 0x3FA, 0x630, 0x631, 0x632, 0x3FD, 0x3FE};
		static const char *nm[] = {"PC2", "PC3", "PC6", "PC7", "PC8", "PC9", "PC10", "CC6", "CC7"};
		uint64_t a[9], b[9];
		const uint64_t t0 = __builtin_ia32_rdtsc();
		for (int i = 0; i < 9; i++) a[i] = rdmsr(ms[i]);
		IOSleep(2000);
		const uint64_t t1 = __builtin_ia32_rdtsc();
		for (int i = 0; i < 9; i++) b[i] = rdmsr(ms[i]);
		const uint64_t dt = t1 - t0;
		APP("residency over 2 s (package from MSRs; CC* = core of the reading CPU):\n ");
		for (int i = 0; i < 9; i++) {
			const uint64_t d = b[i] - a[i];
			APP(" %s %llu.%llu%%", nm[i], dt ? d * 100 / dt : 0, dt ? (d * 1000 / dt) % 10 : 0);
		}
		APP("\n");
	}
	APP("dev       ven:dev  name           ASPMcap ASPMon  LTRcap LTRon L1SScap L1SSon D\n");
	OSDictionary *m = IOService::serviceMatching("IOPCIDevice");
	OSIterator *it = m ? IOService::getMatchingServices(m) : nullptr;
	if (m) m->release();
	if (it) {
		while (OSObject *o = it->getNextObject()) {
			IOPCIDevice *d = OSDynamicCast(IOPCIDevice, o);
			if (!d) continue;
			const uint16_t ven = d->configRead16(0), dev = d->configRead16(2);
			if (ven == 0xFFFF) { APP("%02x:%02x.%x  (no response / D3cold) %s\n", d->getBusNumber(), d->getDeviceNumber(), d->getFunctionNumber(), d->getName()); continue; }
			UInt8 pe = 0, pm = 0; IOByteCount l1 = 0;
			const char *aspm[] = {"-", "L0s", "L1", "L0s+L1"};
			int capA = -1, onA = -1, ltrC = -1, ltrE = -1, l1c = -1, l1e = -1, dst = -1;
			if (d->findPCICapability(0x10, &pe) && pe) {
				capA = (d->configRead32(pe + 0x0C) >> 10) & 3;
				onA = d->configRead16(pe + 0x10) & 3;
				ltrC = (d->configRead32(pe + 0x24) >> 11) & 1;
				ltrE = (d->configRead16(pe + 0x28) >> 10) & 1;
			}
			if (d->extendedFindPCICapability(0x1E, &l1) && l1) {
				l1c = d->configRead32((UInt32)l1 + 4) & 0xF;
				l1e = d->configRead32((UInt32)l1 + 8) & 0xF;
			}
			if (d->findPCICapability(0x01, &pm) && pm) dst = d->configRead16(pm + 4) & 3;
			APP("%02x:%02x.%x   %04x:%04x %-14.14s %-7s %-7s %-6s %-5s 0x%-5x 0x%-5x %d\n",
			    d->getBusNumber(), d->getDeviceNumber(), d->getFunctionNumber(), ven, dev, d->getName(),
			    capA < 0 ? "n/a" : aspm[capA], onA < 0 ? "n/a" : aspm[onA],
			    ltrC < 0 ? "n/a" : (ltrC ? "yes" : "no"), ltrE < 0 ? "n/a" : (ltrE ? "yes" : "no"),
			    l1c < 0 ? 0 : l1c, l1e < 0 ? 0 : l1e, dst);
		}
		it->release();
	}
#undef APP
	const int e = sysctl_handle_string(oidp, s, 0, req);
	IOFree(s, cap);
	return e;
}
SYSCTL_PROC(_debug, OID_AUTO, tp_idle, CTLTYPE_STRING | CTLFLAG_RD | CTLFLAG_ANYBODY | CTLFLAG_LOCKED, nullptr, 0, idleSysctl, "A", "");

// ---- display hotplug diagnostic (debug.tp_hpd): read-only dump of the iGPU interrupt/hotplug registers.
static int hpdSysctl SYSCTL_HANDLER_ARGS {
	char s[1400]; size_t n = 0;
#define APP(...) do { if (n < sizeof(s)) n += snprintf(s + n, sizeof(s) - n, __VA_ARGS__); } while (0)
	IOPCIDevice *gpu = nullptr;
	OSDictionary *m = IOService::serviceMatching("IOPCIDevice");
	OSIterator *it = m ? IOService::getMatchingServices(m) : nullptr;
	if (m) m->release();
	if (it) {
		while (OSObject *o = it->getNextObject()) {
			IOPCIDevice *d = OSDynamicCast(IOPCIDevice, o);
			if (d && d->configRead16(0) == 0x8086 && (d->configRead32(8) >> 24) == 0x03) { gpu = d; gpu->retain(); break; }
		}
		it->release();
	}
	if (!gpu) { APP("no Intel GPU found\n"); return sysctl_handle_string(oidp, s, 0, req); }
	IODeviceMemory *mem = gpu->getDeviceMemoryWithRegister(kIOPCIConfigBaseAddress0);
	IOMemoryMap *map = mem ? mem->map() : nullptr;
	if (!map) { APP("BAR0 map failed\n"); gpu->release(); return sysctl_handle_string(oidp, s, 0, req); }
	volatile uint32_t *r = (volatile uint32_t *)map->getVirtualAddress();
	const size_t len = (size_t)map->getLength();
	struct Reg { uint32_t off; const char *name; } regs[] = {
		{0x44200, "DISPLAY_INT_CTL"},
		{0x44440, "DE_MISC_ISR"}, {0x44444, "DE_MISC_IMR"}, {0x44448, "DE_MISC_IIR"}, {0x4444C, "DE_MISC_IER"},
		{0x44460, "DE_PORT_ISR"}, {0x44464, "DE_PORT_IMR"}, {0x44468, "DE_PORT_IIR"}, {0x4446C, "DE_PORT_IER"},
		{0x44470, "DE_HPD_ISR"}, {0x44474, "DE_HPD_IMR"}, {0x44478, "DE_HPD_IIR"}, {0x4447C, "DE_HPD_IER"},
		{0xC4000, "SDE_ISR"}, {0xC4004, "SDE_IMR"}, {0xC4008, "SDE_IIR"}, {0xC400C, "SDE_IER"},
		{0xC4030, "SHOTPLUG_CTL_DDI"}, {0xC4034, "SHOTPLUG_CTL_TC"}, {0xC4038, "SHPD_FILTER_CNT"},
		{0x64000, "DDI_BUF_CTL_A"}, {0x64100, "DDI_BUF_CTL_B"},
		{0x60400, "TRANS_DDI_FUNC_A"}, {0x61400, "TRANS_DDI_FUNC_B"},
		{0x70008, "PIPE_CONF_A"}, {0x71008, "PIPE_CONF_B"},
		{0x45400, "PWR_WELL_CTL2"},
	};
	for (auto &g : regs) {
		if (g.off + 4 <= len) APP("%-17s 0x%05x = 0x%08x\n", g.name, g.off, r[g.off / 4]);
	}
	map->release(); gpu->release();
#undef APP
	return sysctl_handle_string(oidp, s, 0, req);
}
SYSCTL_PROC(_debug, OID_AUTO, tp_hpd, CTLTYPE_STRING | CTLFLAG_RD | CTLFLAG_LOCKED, nullptr, 0, hpdSysctl, "A", "");

bool ThinkPerf::start(IOService *provider) {
	if (!IOService::start(provider)) return false;
	if (PE_parse_boot_argn("-tpoff", nullptr, 0)) { IOLog("ThinkPerf: disabled (-tpoff)\n"); return false; }
	gHkey = OSDynamicCast(IOACPIPlatformDevice, provider);
	if (!gHkey) return false;
	gHkey->retain(); gSelf = this;
	sysctl_register_oid(&sysctl__debug_tp_stat); sysctl_register_oid(&sysctl__debug_tp_log); sysctl_register_oid(&sysctl__debug_tp_mode); sysctl_register_oid(&sysctl__debug_tp_fan); sysctl_register_oid(&sysctl__debug_tp_idle); sysctl_register_oid(&sysctl__debug_tp_hpd);

	char m[16] {};
	if (PE_parse_boot_argn("tpmode", m, sizeof(m))) {
		int a, b;
		if (sscanf(m, "%d,%d", &a, &b) == 2 && (a == 0 || validMode(a)) && (b == 0 || validMode(b))) { gAcMode = a; gBatMode = b; }
		else if (m[0] == '0') gAuto = false;
	}
	char f[16] {};
	if (PE_parse_boot_argn("tpfan", f, sizeof(f))) {
		int a, b;
		if (f[0] == '0' && f[1] == 0) gFanOn = 0;
		else if (sscanf(f, "%d,%d", &a, &b) == 2 && a > b && b >= 30 && a <= 100) { gFanOn = a; gFanOff = b; }
	}
	{ const int tj = (int)((rdmsr(0x1A2) >> 16) & 0xFF); if (tj >= 80 && tj <= 115) gTjMax = tj; }
	gTemp = pkgTemp();
	tpLog("TjMax %d C, package %d C, fan control %s", gTjMax, gTemp, gFanOn > 0 ? "on" : "off");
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
	setProperty("Version", "0.2.3");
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
	if (gFanMax) fanMax(false);
	if (gPwrNotifier) { gPwrNotifier->remove(); gPwrNotifier = nullptr; }
	OSSafeReleaseNULL(gPwrSrc);
	sysctl_unregister_oid(&sysctl__debug_tp_stat); sysctl_unregister_oid(&sysctl__debug_tp_log); sysctl_unregister_oid(&sysctl__debug_tp_mode); sysctl_unregister_oid(&sysctl__debug_tp_fan); sysctl_unregister_oid(&sysctl__debug_tp_idle); sysctl_unregister_oid(&sysctl__debug_tp_hpd);
	OSSafeReleaseNULL(gHkey); gSelf = nullptr;
	IOService::stop(provider);
}
