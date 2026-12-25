#include <assert.h>
#include <map>
#include <stdio.h>
#include "kern_tgl_shared_reset.hpp"
using namespace TGLSharedReset;
int main() {
 std::map<uint32_t,uint32_t> hw;
 auto rd=[&](uint32_t r) {return hw.count(r) ? hw[r] : 0U;};
 auto wr=[&](uint32_t r,uint32_t v) {
  for (unsigned e=0;e<2;++e) {unsigned n;auto l=list(e,n);for (unsigned i=0;i<n;++i) if (l[i].offset==r) {
   if (l[i].masked) {hw[r]=(hw[r]&~(v>>16))|(v&(v>>16));} else hw[r]=v;return;}}
  assert(false);
 };
 auto configure=[&] {hw={{0x2080,0x1000},{0x229C,8},{0x209C,0x200},{0x20A8,0xFFFFFFFF},{0x24D0,0xE100},
  {0x1A080,0x5000},{0x1A29C,8},{0x1A09C,0x300},{0x1A0A8,0xFFFFFEFE},{0x1A4D0,0xB134}};};
 configure();Saved s[2] {};
 assert(save(s[0],0,rd) && save(s[1],1,rd));
 hw.clear(); // GDRST render domain: both engines lose their setup
 Saved wiped=s[1];assert(!save(wiped,1,rd) && wiped.value[0]==0x5000); // keeps the last good copy
 assert(restore(s[1],1,wr) && restore(s[0],0,wr));
 assert(hw[0x1A29C]==8 && hw[0x1A080]==0x5000 && hw[0x1A0A8]==0xFFFFFEFE && hw[0x1A4D0]==0xB134);
 assert(hw[0x1A09C]==0x200); // STOP_RING is never restored
 assert(hw[0x229C]==8 && hw[0x2080]==0x1000 && hw[0x20A8]==0xFFFFFFFF);
 Saved none {};assert(!restore(none,1,wr));
 assert(!save(none,2,rd) && !save(none,1,[](uint32_t) {return UINT32_MAX;}));
 puts("PASS: shared RCS/CCS reset keeps and restores both engines");
}
