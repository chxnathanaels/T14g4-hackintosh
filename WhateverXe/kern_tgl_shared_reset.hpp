// T14G4: RCS and CCS share one Gen12 GDRST domain (bit 1). The donor resets that
// domain for either engine, but saves/restores only the guilty engine's registers
// and replays only its context. The other engine loses GFX_MODE (execlists) and
// HWS_PGA, ignores every later submission, and its own later reset then saves and
// "restores" the wiped values. Pure register logic only; no driver state here.
#ifndef kern_tgl_shared_reset_hpp
#define kern_tgl_shared_reset_hpp
#include <stdint.h>
namespace TGLSharedReset {
constexpr uint32_t Domain = 2;
struct Reg { uint32_t offset; bool masked; };
// Donor rcsRegisters, same order and write form.
constexpr Reg Render[] {
 {0x2080,false},{0x2134,false},{0x20C0,true},{0x7000,true},{0x7004,true},{0x20A8,false},
 {0x209C,true},{0x2090,true},{0x4090,false},{0x229C,true},{0x20A0,false},{0x20E4,true},
 {0x9430,false},{0x7010,true},{0xD08,false},{0xE194,true},{0xB004,false},{0x20EC,true},
 {0x2580,true},{0x2058,false},{0x20E0,true},{0x20D4,true},{0x24D0,false},{0x24D4,false},
 {0x24D8,false},{0x24DC,false},{0x24E0,false},{0x24EC,false},{0x24F0,false},{0x24F4,false},
 {0x24F8,false},{0x24FC,false}};
// Donor ccsRegisters, plus IMR and the NONPRIV slot initModeRegisters programs
// once at start; the donor's own CCS list omits both.
constexpr Reg Compute[] {
 {0x1A080,false},{0x1A0C0,true},{0x1A09C,true},{0x1A29C,true},{0x1A0A8,false},{0x1A4D0,false}};
constexpr unsigned MaxRegs = 32;
template<unsigned N> constexpr unsigned count(const Reg (&)[N]) { return N; }
inline const Reg *list(unsigned engine,unsigned &n) {
 if (engine==0) {n=count(Render);return Render;}
 if (engine==1) {n=count(Compute);return Compute;}
 n=0;return nullptr;
}
struct Saved { uint32_t value[MaxRegs]; bool valid; };
// valid only if the engine was still configured: execlists on, HWSP mapped.
template<class Read> bool save(Saved &out,unsigned engine,Read read) {
 unsigned n;auto regs=list(engine,n);Saved s {};
 bool mode=false,page=false;
 const uint32_t base=engine ? 0x1A000 : 0x2000;
 for (unsigned i=0;i<n;++i) {
  uint32_t v=read(regs[i].offset);
  if (v==UINT32_MAX && regs[i].offset!=base+0xA8) return false; // no MMIO access
  if (regs[i].offset==base+0x29C) mode=(v&8)!=0;
  if (regs[i].offset==base+0x80) page=v!=0;
  if (regs[i].offset==base+0x9C) v&=~0x100U; // never restore STOP_RING
  s.value[i]=v;
 }
 if (!n || !mode || !page) return false;
 s.valid=true;out=s;return true;
}
template<class Write> bool restore(const Saved &s,unsigned engine,Write write) {
 if (!s.valid) return false;
 unsigned n;auto regs=list(engine,n);
 for (unsigned i=0;i<n;++i) write(regs[i].offset,regs[i].masked ? s.value[i]|0xFFFF0000U : s.value[i]);
 return n!=0;
}
}
#endif
