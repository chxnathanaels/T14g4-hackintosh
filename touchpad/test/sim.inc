#undef readRegister
#undef writeRegister
#include <deque>
#include <vector>
#include <random>
// ---- the controller -------------------------------------------------------------------------------------------------------
bool quiet = true; uint64_t now_ns = 0; static std::mt19937 rng;
static unsigned R(unsigned a, unsigned b) { return a + rng() % (b - a + 1); }
static struct Chip {
  unsigned depth = 64, hold = 1, byte_ns = 22500, tx_ctrl = 0; bool nack = false, stuck = false; unsigned nack_data = ~0u;
  bool en = false, stopping = false; unsigned mask = 0, rxtl = 0, txtl = 0; unsigned latched = 0, abrt = 0; std::deque<unsigned> tx; std::deque<unsigned char> rx;
  bool busy = false; unsigned cur = 0; uint64_t end = 0, stop_at = 0; bool open = false; unsigned char next = 0; std::vector<unsigned char> wrote; unsigned bytes = 0; bool over = false, dry = false; unsigned maxtl = 0;
} C;
static bool irq_on = true, in_isr = false; static uint64_t irqs = 0, isr_ns = 0, irq_at = 0; static unsigned lat_lo = 1000, lat_hi = 6000, mmio = 300; static VoodooI2CControllerDriver *drv;
static unsigned quirk = ~0u, flip = 0, late = 0;
static unsigned raw() { unsigned s = C.latched; if (C.rx.size() > C.rxtl && C.rxtl <= quirk) s |= 4; if (C.en && C.tx.size() <= C.txtl) s |= 16; return s; }
static void chip(uint64_t t) {   // what the hardware does up to time t
  for (;;) {
    if (C.stop_at && C.stop_at <= t) { C.latched |= 0x200; C.stop_at = 0; C.open = false; }
    if (C.busy) { if (C.end > t || C.stuck) return; C.busy = false; unsigned c = C.cur; C.bytes++;
      if (C.nack || C.bytes == C.nack_data) { C.latched |= 0x40; C.abrt = 1; C.tx.clear(); C.rx.clear(); C.stop_at = C.end + 5000; if (C.stopping) { C.en = false; C.stopping = false; } continue; }
      if (c & 0x100) { if (C.rx.size() >= C.depth) { C.over = true; C.latched |= 2; } else C.rx.push_back(C.next++); } else C.wrote.push_back(c & 0xff);
      if (c & 0x200) C.stop_at = C.end + 5000;
      else if (C.tx.empty() && !C.hold) { C.stop_at = C.end + 5000; C.dry = true; }
      if (C.stopping) { C.en = false; C.stopping = false; C.tx.clear(); C.rx.clear(); C.open = false; C.stop_at = 0; return; }
      if (!C.tx.empty() && !C.stop_at) { C.cur = C.tx.front(); C.tx.pop_front(); C.busy = true; C.end += C.byte_ns + ((C.cur & 0x400) ? 30000 : 0); }
      continue; }
    if (C.en && !C.tx.empty() && !C.stop_at) { C.cur = C.tx.front(); C.tx.pop_front(); C.busy = true; C.end = (now_ns > t ? t : now_ns) + C.byte_ns + (C.open ? 0 : 35000); C.open = true; continue; }
    if (C.stop_at) { if (C.stop_at > t) return; continue; }
    return; } }
static void isr();
void advance(uint64_t ns) { uint64_t to = now_ns + ns;
  while (now_ns < to) { uint64_t step = std::min<uint64_t>(to - now_ns, 250); now_ns += step; chip(now_ns); if (flip && !(rng() % flip)) vi_rx = !vi_rx;
    bool line = irq_on && !in_isr && (raw() & C.mask);
    if (!line) irq_at = 0; else if (!irq_at) irq_at = now_ns + R(lat_lo, lat_hi); else if (now_ns >= irq_at) { irq_at = 0; isr(); } } }
static void isr() { in_isr = true; irqs++; uint64_t a = now_ns; drv->handleInterrupt(nullptr, nullptr, nullptr, 0); isr_ns += now_ns - a; in_isr = false; }
UInt32 VoodooI2CControllerNub::readRegister(int o) { advance(mmio);
  switch (o) { case DW_IC_CON: return 0; case DW_IC_DATA_CMD: { if (C.rx.empty()) return 0xEE; unsigned v = C.rx.front(); C.rx.pop_front(); return v; }
    case DW_IC_INTR_STAT: return raw() & C.mask; case DW_IC_INTR_MASK: return C.mask; case DW_IC_RAW_INTR_STAT: return raw();
    case DW_IC_CLR_INTR: C.latched = 0; return 0; case DW_IC_CLR_TX_ABRT: C.latched &= ~0x40u; return 0; case DW_IC_CLR_STOP_DET: C.latched &= ~0x200u; return 0; case DW_IC_CLR_RX_OVER: C.latched &= ~2u; return 0;
    case DW_IC_ENABLE: return C.en && !C.stopping; case DW_IC_ENABLE_STATUS: return C.en; case DW_IC_STATUS: return C.busy || C.stop_at || C.open; case DW_IC_TXFLR: return C.tx.size(); case DW_IC_RXFLR: return C.rx.size();
    case DW_IC_TX_ABRT_SOURCE: return C.abrt; case DW_IC_COMP_TYPE: return DW_IC_COMP_TYPE_VALUE; case DW_IC_COMP_PARAM_1: return ((C.depth - 1) << 16) | ((C.depth - 1) << 8); case DW_IC_COMP_VERSION: return 0x3230312A; } return 0; }
void VoodooI2CControllerNub::writeRegister(UInt32 v, int o) { advance(mmio);
  switch (o) { case DW_IC_ENABLE: if (v & 1) { C.en = true; C.stopping = false; } else if (C.en) { if (C.busy) C.stopping = true; else { C.en = false; C.tx.clear(); C.rx.clear(); C.open = false; C.stop_at = 0; } } break;
    case DW_IC_INTR_MASK: C.mask = v; break; case DW_IC_RX_TL: C.rxtl = v; if (v > C.maxtl) C.maxtl = v; if (v >= C.depth) { printf("threshold %u over depth\n", v); exit(1); } break; case DW_IC_TX_TL: C.txtl = v; break;
    case DW_IC_DATA_CMD: if (C.tx.size() >= C.depth) { printf("TX overflow\n"); exit(1); } C.tx.push_back(v); break; } }
void VoodooI2CControllerNub::disableInterrupt(int) { irq_on = false; } void VoodooI2CControllerNub::enableInterrupt(int) { irq_on = true; }
static bool woken, sleeping; int IOCommandGate::commandSleep(void *, uint64_t deadline, int) { if (late) advance(R(0, late)); woken = false; sleeping = true; while (!woken && now_ns < deadline) advance(250); sleeping = false; return woken ? THREAD_AWAKENED : THREAD_TIMED_OUT; }
void IOCommandGate::commandWakeup(void *) { if (sleeping) woken = true; }
// ---- the tests ------------------------------------------------------------------------------------------------------------
static unsigned long bad = 0, runs = 0;
static int one(std::vector<std::pair<bool, int>> ms, const char *what, bool expect_ok = true) {
  static unsigned char buf[8][1024]; VoodooI2CControllerBusMessage m[8]; std::vector<unsigned char> sent; int n = ms.size(); unsigned char first = C.next; C.wrote.clear(); C.bytes = 0; C.over = false; C.dry = false;
  for (int i = 0; i < n; i++) { memset(buf[i], 0xCC, sizeof buf[i]); if (!ms[i].first) for (int k = 0; k < ms[i].second; k++) { buf[i][k] = R(0, 255); sent.push_back(buf[i][k]); }
    m[i].address = 0x2c; m[i].buffer = buf[i]; m[i].flags = ms[i].first ? I2C_M_RD : 0; m[i].length = ms[i].second; }
  int r = drv->transferI2CGated(m, &n); runs++; bool ok = r == 0;
  if (expect_ok) { unsigned char v = first; for (int i = 0; i < n && ok; i++) { if (ms[i].first) for (int k = 0; k < ms[i].second; k++) if (buf[i][k] != v++) ok = false; for (int k = ms[i].second; k < 1024; k++) if (buf[i][k] != 0xCC) ok = false; }
    if (C.wrote != sent || C.over) ok = false;
    if (!ok) { if (bad++ < 5) { printf("  WRONG %s: result %d over %d dry %d depth %u hold %u lat %u-%u msgs", what, r, C.over, C.dry, C.depth, C.hold, lat_lo, lat_hi); for (auto &x : ms) printf(" %s%d", x.first ? "r" : "w", x.second); puts(""); } } }
  return r; }
static void fresh(unsigned depth, unsigned hold, unsigned lo, unsigned hi) { C = Chip(); C.depth = depth; C.hold = hold; lat_lo = lo; lat_hi = hi; irq_on = true; in_isr = false; irq_at = 0;
  static VoodooI2CController ctl; ctl.physical_device.name = "sim"; ctl.physical_device.access_intr_mask_workaround = false; static VoodooI2CControllerNub nub; nub.controller = &ctl; delete drv; drv = new VoodooI2CControllerDriver; drv->init(nullptr); drv->nub = &nub; drv->bus_device.name = "sim"; drv->command_gate = new IOCommandGate;
  drv->bus_device.bus_config = DW_IC_CON_RESTART_EN; drv->bus_device.transaction_fifo_depth = depth; drv->bus_device.receive_fifo_depth = depth; drv->initialiseBus(); drv->toggleInterrupts(kVoodooI2CStateOff); }
int main(int argc, char **argv) {
  int modes[2] = {0, 1}, nm = 2;
#ifdef OLD
  nm = 1;
#endif
  for (int q = 0; q < nm; q++) { rng.seed(7); bad = runs = 0; vi_rx = modes[q]; printf("== vi_rx %d\n", vi_rx);
    fresh(64, 1, 1000, 6000); for (int len : {2, 32, 64, 66, 128}) { irqs = isr_ns = 0; uint64_t t = now_ns; for (int i = 0; i < 200; i++) one({{true, len}}, "report"); printf("  read %3d bytes: %5.1f interrupts, %6.1f us in the handler, %7.1f us in all\n", len, irqs / 200.0, isr_ns / 200e3, (now_ns - t) / 200e3); }
    irqs = isr_ns = 0; for (int i = 0; i < 200; i++) one({{false, 2}, {true, 30}}, "descriptor"); printf("  write 2, read 30: %5.1f interrupts\n", irqs / 200.0);
    for (unsigned depth : {8u, 16u, 32u, 64u, 128u, 256u}) for (unsigned hold : {1u, 0u}) for (auto l : std::vector<std::pair<unsigned, unsigned>>{{250, 500}, {1000, 6000}, {5000, 60000}, {20000, 900000}, {1000, 3000000}}) { if (!hold && l.second > 60000) continue; if (!hold && (l.second > 6000 || depth < 16)) continue;
        fresh(depth, hold, l.first, l.second); vi_rx = modes[q];
        for (int i = 0; i < (l.second > 100000 ? 150 : 600); i++) { std::vector<std::pair<bool, int>> m; int k = R(1, 4) > 3 ? R(2, 5) : R(1, 2); for (int j = 0; j < k; j++) m.push_back({R(0, 2) != 0, (int)(R(0, 5) ? R(1, 90) : R(1, 1000))}); one(m, "random"); } if (vi_rx != modes[q]) { printf("  turned itself off at depth %u hold %u lat %u\n", depth, hold, l.second); vi_rx = modes[q]; vi_rx_timeouts = 0; bad++; } }
#ifndef OLD
    if (q) { fresh(64, 1, 1000, 20000); for (int i = 0; i < 4000; i++) { extern uint64_t flip_at; std::vector<std::pair<bool, int>> m{{true, (int)R(1, 200)}}; vi_rx = R(0, 1); one(m, "switched between"); } vi_rx = 1; }
#endif
    fresh(64, 1, 1000, 6000); for (int i = 0; i < 300; i++) { C.nack = R(0, 1); C.nack_data = C.nack ? ~0u : (R(0, 1) ? R(1, 60) : ~0u); bool x = C.nack || C.nack_data != ~0u; int r = one({{false, 2}, {true, 64}}, "nack", !x); if (x && !r) { bad++; printf("  a refused transfer said ok\n"); } C.nack = false; C.nack_data = ~0u; if (one({{true, 64}}, "after nack")) {} }
    fresh(64, 1, 1000, 6000); int before = vi_rx; C.stuck = true; int r1 = one({{true, 64}}, "stuck", false), a1 = vi_rx; int r2 = one({{true, 64}}, "stuck", false); printf("  dead bus: results %d %d, switch %d -> %d -> %d\n", r1, r2, before, a1, vi_rx); C.stuck = false; fresh(64, 1, 1000, 6000); one({{true, 64}}, "after the dead bus");
    { fresh(64, 1, 1000, 6000); vi_rx = modes[q]; vi_rx_timeouts = 0; late = 3000000; unsigned long b = bad; uint64_t worst = 0; int slow = 0; for (int i = 0; i < 400; i++) { uint64_t t = now_ns; one({{true, (int)R(1, 64)}}, "slept late", false) ? bad++ : 0; t = now_ns - t; if (t > worst) worst = t; slow += t > 100000000; } late = 0; printf("  sleep begins up to 3 ms late: %lu failed, longest %.1f ms, over 100 ms: %d of 400\n", bad - b, worst / 1e6, slow); bad = b; }
    if (q) { fresh(64, 1, 1000, 20000); vi_rx = 1; flip = 300; for (int i = 0; i < 6000; i++) { std::vector<std::pair<bool, int>> m{{true, (int)R(1, 300)}}; if (R(0, 1)) m.insert(m.begin(), {false, (int)R(1, 60)}); one(m, "switched in the middle"); } flip = 0; vi_rx = 1; vi_rx_timeouts = 0;
      fresh(64, 1, 1000, 6000); quirk = 0; int res[5]; for (int i = 0; i < 5; i++) { res[i] = one({{true, 64}}, "no high threshold", i > 1); } printf("  a chip that ignores a high threshold: results %d %d %d %d %d, switch now %d\n", res[0], res[1], res[2], res[3], res[4], vi_rx); quirk = ~0u; }
    printf("  %lu transfers, %lu wrong\n", runs, bad); }
}
