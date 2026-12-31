// The real ItlIwxBye.inc against a small model of the chip. No hardware, no kernel.
#include <cerrno>
#include <cstdio>
#include <cstdint>
#include <cstdlib>
#include <cstring>
#include <map>
#include <string>
#include <vector>
static uint64_t now_ms; static std::vector<std::string> ev; static uint32_t chipCause; static int answerAfter, ivers; static bool gone, swerr, nolock; static long bell; static uint32_t ictTable[1024], intMask, chick; static bool viaIct;
#define __SYS_SYSCTL_H__
#define SYSCTL_DECL(x)
#define SYSCTL_INT(p,o,n,f,v,d,s) static int sysctl_##p##_##n
#define SYSCTL_STRING(p,o,n,f,v,l,s) static int sysctl_##p##_##n
static int regs; static void sysctl_register_oid(int *) { regs++; } static void sysctl_unregister_oid(int *) { regs--; }
static void PE_parse_boot_argn(const char *, void *, size_t) {}
static void clock_get_uptime(uint64_t *t) { *t = now_ms * 1000000; } static void absolutetime_to_nanoseconds(uint64_t t, uint64_t *n) { *n = t; }
static void IOSleep(int ms) { now_ms += ms; if (bell >= 0 && answerAfter >= 0 && (long)now_ms - bell >= answerAfter) { uint32_t b = swerr ? 1u << 25 : 4; if (!viaIct) chipCause |= b; else if (intMask & b || swerr) ictTable[5] = swerr ? 1u << 9 << 0 : 4; } }
enum { IFF_UP = 1, IWX_FLAG_RFKILL = 128, IFF_RUNNING = 64, IWX_FLAG_HW_ERR = 1, IWX_FLAG_SHUTDOWN = 2, IWX_FLAG_SCANNING = 4, IWX_FLAG_BGSCAN = 8, IEEE80211_M_STA = 1 };
enum { IEEE80211_S_INIT, IEEE80211_S_SCAN, IEEE80211_S_AUTH, IEEE80211_S_ASSOC, IEEE80211_S_RUN };
enum { IWX_DEVICE_FAMILY_22000 = 1, IWX_DEVICE_FAMILY_AX210, IWX_DEVICE_FAMILY_BZ };
#define IWX_UCODE_TLV_CAPA_FW_RESET_HANDSHAKE 57
#define isset(a,i) ((a)[(i)/8] & (1 << ((i)%8)))
#define IWX_CSR_MSIX_HW_INT_CAUSES_AD 0x808
#define IWX_CSR_INT 8
#define IWX_CSR_INT_MASK 12
#define IWX_ICT_COUNT 1024
#define IWX_FLAG_USE_ICT 64
#define le32toh(x) (x)

#define IWX_MSIX_HW_INT_CAUSES_REG_RESET_DONE 4u
#define IWX_MSIX_HW_INT_CAUSES_REG_SW_ERR (1u<<25)
#define IWX_MSIX_HW_INT_CAUSES_REG_SW_ERR_V2 (1u<<5)
#define IWX_UREG_DOORBELL_TO_ISR6 0xA05C04
#define iWX_UREG_DOORBELL_TO_ISR6_RESET_HANDSHAKE 3
struct ieee80211com { struct { int if_flags; } ic_if; int ic_opmode, ic_state; void *ic_bss; };
struct iwx_softc { int sc_device_family, sc_msix, ict_cur; uint32_t sc_intmask; struct { void *vaddr; } ict_dma; struct { int uc_ok; } sc_uc; int sc_init_complete; ieee80211com sc_ic; int sc_flags, ns_nstate, sc_generation; uint8_t sc_enabled_capa[16]; int ba_task, mac_ctxt_task, chan_ctxt_task; };
static int systq;
static void wr(int r, uint32_t v) { if (r == 12) intMask = v; else if (r == IWX_CSR_MSIX_HW_INT_CAUSES_AD || r == 8) chipCause &= ~v; }
#define IWX_WRITE(sc,r,v) wr(r, v)
static bool wrongPlace; static uint32_t rd(int r, int msix) { if (r != (msix ? IWX_CSR_MSIX_HW_INT_CAUSES_AD : 8)) wrongPlace = true; return gone ? 0xffffffffu : chipCause; }
#define IWX_READ(sc,r) rd(r, (sc)->sc_msix)
struct WL { bool in = false; bool inGate() { return in; } };
static int baseWaits, woken; static void *replyTo; static uint64_t replyAt;
struct ItlHalService { int tsleep_nsec(void *, int, const char *, int) { baseWaits++; return 0; } void wakeupOn(void *) { woken++; } };
struct ItlIwx : ItlHalService { void * volatile fT14Wait = nullptr; int tsleep_nsec(void *, int, const char *, int); void wakeupOn(void *);
  iwx_softc com{}; static int iwx_intr_msix(ItlIwx *, void *, int) { wrongPlace = true; return 1; }
  uint32_t iwx_read_prph(iwx_softc *, uint32_t) { return chick; } void iwx_write_prph(iwx_softc *, uint32_t a, uint32_t v) { if (a == 0xd05c00) chick = v; }
  static int iwx_intr(ItlIwx *x, void *, int) { if (replyTo && now_ms >= replyAt) { void *w = replyTo; replyTo = nullptr; if (x->early) { void *e = x->early; x->early = nullptr; x->wakeupOn(e); } x->wakeupOn(w); } return 1; }
  int cmd(int answer) { static int desc; replyTo = answer < 0 ? nullptr : &desc; replyAt = now_ms + (answer < 0 ? 0 : answer); return tsleep_nsec(&desc, 0, "", 0); }
  int answer = 5; WL wl; WL *getMainWorkLoop() { return &wl; } bool fT14Leaving = false; int runStop = 0, deauth = 0; bool resetInBetween = false; int slow = 3;
  int iwx_nic_lock(iwx_softc *) { ev.push_back("lock"); return !nolock; } void iwx_nic_unlock(iwx_softc *) { ev.push_back("unlock"); }
  void iwx_write_umac_prph(iwx_softc *, uint32_t a, uint32_t v) { char b[40]; snprintf(b, 40, "%x=%x", a, v); ev.push_back(b); bell = now_ms; }
  void iwx_del_task(iwx_softc *, int, int *) {}
  int iwx_run_stop(iwx_softc *sc) { ev.push_back("run_stop"); if (int e = cmd(answer)) return e; if (resetInBetween) sc->sc_generation++; return runStop; }
  int iwx_deauth(iwx_softc *) { ev.push_back("deauth"); if (int e = cmd(answer)) return e; return deauth; }
  bool fT14Fresh = false, fT14Asleep = false; void * volatile fT14Early = nullptr; uint64_t fT14Until = 0; uint32_t fPc1Fault = 0; int startErr = 0, answerUc = 5, answerInit = 5; bool together = false; int stops = 0; bool leavingAtStop = false; void t14FreshStop(iwx_softc *);
  // the order of waits in iwx_init_hw: alive, a command, init complete, a command
  int iwx_init_hw(iwx_softc *sc) { ev.push_back("init"); if (startErr) return startErr; auto w = [&](void *id, int a) { replyTo = a < 0 ? nullptr : id; replyAt = now_ms + (a < 0 ? 0 : a); return tsleep_nsec(id, 0, "", 0); };
    if (int e = w(&com.sc_uc, answerUc)) return e; sc->sc_uc.uc_ok = 1; if (together) { static int d; fT14Wait = nullptr; replyTo = &d; replyAt = now_ms + 3; struct Hook { ItlIwx *x; } h{this}; (void)h; early = &com.sc_init_complete; if (int e = tsleep_nsec(&d, 0, "", 0)) return e; replyTo = nullptr; } else if (int e = cmd(answer)) return e;
    if (int e = together ? tsleep_nsec(&com.sc_init_complete, 0, "", 0) : w(&com.sc_init_complete, answerInit)) return e; return cmd(answer); }
  void *early = nullptr;
  void iwx_stop_device(iwx_softc *sc, int) { stops++; leavingAtStop = fT14Leaving; t14FirmwareBye(sc); ev.push_back("stop"); }
  void t14FirmwareBye(iwx_softc *); void t14LeaveNetwork(iwx_softc *); bool t14KeepsNic(iwx_softc *); uint32_t t14Causes(iwx_softc *); };
#include INC
static iwx_softc fresh() { iwx_softc s{}; s.sc_device_family = IWX_DEVICE_FAMILY_AX210; s.sc_uc.uc_ok = 1; s.sc_ic.ic_if.if_flags = IFF_RUNNING; s.sc_ic.ic_opmode = IEEE80211_M_STA; s.sc_ic.ic_state = s.ns_nstate = IEEE80211_S_RUN; s.sc_ic.ic_bss = &systq; s.sc_enabled_capa[7] = 2; ev.clear(); chipCause = 0; answerAfter = 12; bell = -1; gone = swerr = nolock = false; t14Bye = 7; t14ByeLog[0] = 0; s.ict_dma.vaddr = ictTable; s.ict_cur = 5; s.sc_intmask = 0x80; memset(ictTable, 0, sizeof ictTable); chick = 1; intMask = 0; viaIct = false; return s; }
static int bad; static void ok(bool b, const char *w) { printf("%s %s\n", b ? "ok  " : "FAIL", w); bad += !b; }
static bool has(const char *s) { return strstr(t14ByeLog, s); }
int main() {
  ItlIwx x; iwx_softc s = fresh(); uint64_t t;
  x.t14LeaveNetwork(&s); x.wl.in = true; x.t14FirmwareBye(&s);
  ok(ev == std::vector<std::string>{"run_stop", "deauth", "lock", "a05c04=3", "unlock"}, "asleep while connected: leave, then the firmware's goodbye"); ok(has("leave=0") && has("firmware=1 1"), "both are in the log");
  ev.clear(); x.t14FirmwareBye(&s); ok(ev.empty(), "a second stop does not ask again"); x.wl.in = false;
  s = fresh(); chipCause = 4; answerAfter = -1; t = now_ms; x.t14FirmwareBye(&s); ok(now_ms - t == 200 && has("firmware=0"), "no answer: 200 ms, and an old mark is not taken for one");
  s = fresh(); swerr = true; t = now_ms; x.t14FirmwareBye(&s); ok(now_ms - t < 20 && has("firmware=-3"), "the firmware fails: no waiting");
  s = fresh(); viaIct = true; s.sc_flags = IWX_FLAG_USE_ICT; x.t14FirmwareBye(&s); ok(has("firmware=1 1") && (intMask & 4) && ictTable[5] == 4, "MSI with the ICT table: the answer is found there");
  s = fresh(); viaIct = swerr = true; s.sc_flags = IWX_FLAG_USE_ICT; x.t14FirmwareBye(&s); ok(has("firmware=-3"), "a firmware error in the ICT table");
  s = fresh(); t14Bye = 15; x.t14FirmwareBye(&s); ok(chick == 0x80000001u, "8: the processor is halted afterwards"); s = fresh(); x.t14FirmwareBye(&s); ok(chick == 1, "7: it is not");
  ok(!wrongPlace, "never looks at the MSI-X registers in MSI mode");
  s = fresh(); gone = true; t = now_ms; x.t14FirmwareBye(&s); ok(now_ms == t && has("firmware=-2"), "the chip is gone: no waiting");
  s = fresh(); nolock = true; x.t14FirmwareBye(&s); ok(has("firmware=-1") && bell == -1, "no access: nothing is written");
  s = fresh(); x.runStop = 5; x.t14LeaveNetwork(&s); ok(ev.size() == 1 && has("leave=5") && !x.fT14Leaving, "a failed command ends the leaving"); x.runStop = 0;
  s = fresh(); x.resetInBetween = true; x.t14LeaveNetwork(&s); ok(ev.size() == 1 && has("leave=-1"), "a reset in between: no further command"); x.resetInBetween = false;
  s = fresh(); x.wl.in = true; baseWaits = woken = 0; t = now_ms; x.t14LeaveNetwork(&s); ok(ev.size() == 2 && has("leave=0") && !baseWaits && woken == 2 && now_ms - t < 20, "inside the gate: the answers are fetched, msleep is not used");
  s = fresh(); x.answer = -1; t = now_ms; x.t14LeaveNetwork(&s); ok(ev.size() == 1 && now_ms - t == 1000 && has(("leave=" + std::to_string(EWOULDBLOCK) + " ").c_str()) && !x.fT14Wait && !x.fT14Leaving, "inside the gate, no answer: one second, then on"); x.answer = 5; x.wl.in = false;
  s = fresh(); baseWaits = 0; x.t14LeaveNetwork(&s); ok(baseWaits == 2 && has("leave=0"), "outside the gate: the ordinary wait");
  s = fresh(); baseWaits = 0; x.wl.in = true; x.cmd(1); ok(baseWaits == 1, "not leaving: the ordinary wait, also in the gate"); x.wl.in = false;
  struct { const char *n; void (*f)(iwx_softc &); bool bye; } none[] = {
    {"not connected", [](iwx_softc &s) { s.sc_ic.ic_state = IEEE80211_S_SCAN; }, true}, {"about to change", [](iwx_softc &s) { s.ns_nstate = IEEE80211_S_AUTH; }, true}, 
    {"already off", [](iwx_softc &s) { s.sc_ic.ic_if.if_flags = 0; }, false}, {"broken", [](iwx_softc &s) { s.sc_flags = IWX_FLAG_HW_ERR; }, false}, {"firmware not up", [](iwx_softc &s) { s.sc_uc.uc_ok = 0; }, false},
    {"another chip", [](iwx_softc &s) { s.sc_device_family = IWX_DEVICE_FAMILY_BZ; }, false}, {"older chip", [](iwx_softc &s) { s.sc_device_family = IWX_DEVICE_FAMILY_22000; }, false}, {"switched off", [](iwx_softc &) { t14Bye = 0; }, false}};
  for (auto &n : none) { s = fresh(); n.f(s); x.t14LeaveNetwork(&s); bool l = ev.empty(); x.t14FirmwareBye(&s); ok(l && (bell != -1) == n.bye, n.n); }
  s = fresh(); ok(x.t14KeepsNic(&s), "7: the engine is not told"); t14Bye = 3; ok(!x.t14KeepsNic(&s), "3: as before"); s.sc_device_family = IWX_DEVICE_FAMILY_22000; t14Bye = 7; ok(!x.t14KeepsNic(&s), "another chip: as before");
  s = fresh(); s.sc_enabled_capa[7] = 0; x.t14FirmwareBye(&s); ok(ev.empty(), "firmware without it: not asked");
  s = fresh(); for (int i = 0; i < 200; i++) { s.sc_uc.uc_ok = 1; bell = -1; chipCause = 0; x.t14FirmwareBye(&s); if (strlen(t14ByeLog) >= sizeof t14ByeLog || t14ByeLog[strlen(t14ByeLog) - 1] != ' ' || strncmp(t14ByeLog, "firmware=", 9)) { ok(false, "log"); break; } } ok(strlen(t14ByeLog) > 300, "the log keeps the newest and stays whole");
  { // 16: started once more, then stopped
    auto off = [&] { s = fresh(); t14Bye = 31; s.sc_ic.ic_if.if_flags = 0; s.sc_uc.uc_ok = 0; s.sc_ic.ic_state = IEEE80211_S_INIT; x.stops = 0; x.wl.in = true; x.startErr = 0; x.answerUc = x.answerInit = x.answer = 5; x.together = false; x.fPc1Fault = 0; x.fT14Asleep = false; baseWaits = 0; t = now_ms; };
    auto idle = [&] { return !x.fT14Leaving && !x.fT14Fresh && !x.fT14Wait; };
    off(); x.t14FreshStop(&s); ok(ev == std::vector<std::string>{"init", "lock", "a05c04=3", "unlock", "lock", "unlock", "stop"} && has("firmware=1") && has("fresh=0") && idle() && !baseWaits && !x.leavingAtStop && now_ms - t >= 300 && now_ms - t < 400, "16: start, 300 ms, goodbye, stop");
    off(); t14ByeMs = 0; x.t14FreshStop(&s); ok(x.stops == 1 && now_ms - t < 60, "0 ms: at once"); off(); t14ByeMs = 999999; x.t14FreshStop(&s); ok(now_ms - t < 2100, "never longer than 2 s"); off(); t14ByeMs = -5; x.t14FreshStop(&s); ok(now_ms - t < 60, "a negative time is none"); t14ByeMs = 300;
    off(); x.together = true; x.t14FreshStop(&s); ok(has("fresh=0"), "two answers at once: neither is lost");
    off(); x.answerUc = -1; x.t14FreshStop(&s); ok(x.stops == 1 && now_ms - t <= 1100 && idle() && !has("fresh=0"), "the chip does not start: stopped, one second");
    off(); x.startErr = 5; x.t14FreshStop(&s); ok(x.stops == 1 && has("fresh=5") && now_ms == t && idle(), "hardware not ready: stopped at once");
    off(); x.fT14Until = 0; x.fT14Fresh = x.fT14Leaving = true; x.fT14Until = now_ms + 200; x.cmd(-1); ok(now_ms - t <= 201, "the waiting ends at the limit"); x.fT14Fresh = x.fT14Leaving = false;
    struct { const char *n; void (*f)(iwx_softc &, ItlIwx &); } no[] = {{"15", [](iwx_softc &, ItlIwx &) { t14Bye = 15; }}, {"turned on again", [](iwx_softc &s, ItlIwx &) { s.sc_ic.ic_if.if_flags = IFF_UP; }}, {"still running", [](iwx_softc &s, ItlIwx &) { s.sc_ic.ic_if.if_flags = IFF_RUNNING; }}, {"radio switch off", [](iwx_softc &s, ItlIwx &) { s.sc_flags = IWX_FLAG_RFKILL; }}, {"the driver has closed the chip", [](iwx_softc &, ItlIwx &x) { x.fPc1Fault = 1; }}, {"the kernel is going to sleep", [](iwx_softc &, ItlIwx &x) { x.fT14Asleep = true; }}, {"outside the gate", [](iwx_softc &, ItlIwx &x) { x.wl.in = false; }}, {"older chip", [](iwx_softc &s, ItlIwx &) { s.sc_device_family = IWX_DEVICE_FAMILY_22000; }}, {"newer chip", [](iwx_softc &s, ItlIwx &) { s.sc_device_family = IWX_DEVICE_FAMILY_BZ; }}};
    for (auto &n : no) { off(); n.f(s, x); x.t14FreshStop(&s); ok(ev.empty() && !x.stops, (std::string("no second start: ") + n.n).c_str()); }
    x.wl.in = false; x.fT14Asleep = false; x.fPc1Fault = 0; }
  t14ByeStart(); t14ByeStart(); ok(regs == 3, "registered once"); t14ByeEnd(); t14ByeEnd(); ok(regs == 0, "taken away once");
  puts(bad ? "NOT OK" : "ALL OK"); return bad != 0; }
