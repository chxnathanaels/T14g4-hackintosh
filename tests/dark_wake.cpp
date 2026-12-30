// macOS's rules (IOPMrootDomain) against the driver's: is the DSP off at every halt, on after every full wake?
#include <cstdio>
#include <cstdlib>
#include "../kext/LatSOFAudio/dark_wake.h"
struct Drv { bool fix, lose; LatDarkWake d{false,0}; bool dsp=true, ready=true, pend=false, press=false; int div=0;
  void willSleep(){ press=true; dsp=false; ready=false; }
  void state0(){ pend=false; press=true; ready=false; if(fix) d.slept(); }
  void state1(){ press=false; if(!ready){ pend=true; div=0; } }
  void full(){ press=false; if(fix && !lose) d.fullWake(); }
  void tick(){ if(press) return; if(fix && d.hold()) return; if(pend && !ready && ++div>=3){ dsp=ready=true; pend=false; } } };
int main(){ for(int mode=0;mode<3;mode++){ srand(1); long halts=0,on=0,fulls=0,dead=0;
  for(int run=0;run<20000;run++){ Drv v{mode>0,mode==2}; bool everFull=true;
    for(int k=0;k<20;k++){ if(everFull) v.willSleep();                       // kernel clients hear it only after a full wake
      v.state0(); halts++; on+=v.dsp; everFull=false;
      int first=rand()%2;                                                    // which comes first is not promised
      if(rand()%3==0){ if(first) v.full(); v.state1(); if(!first) v.full(); everFull=true; }
      else { v.state1(); for(int t=rand()%95;t--;) v.tick(); if(rand()%3==0){ v.full(); everFull=true; } }
      if(everFull){ for(int t=0;t<(mode==2?260:8);t++) v.tick(); fulls++; dead+=!v.ready; } } }
  printf("%s: %ld halts, DSP on at %ld; %ld full wakes, mic dead after %ld\n",mode==0?"1.0.3":mode==1?"1.0.4":"1.0.4, message lost",halts,on,fulls,dead); } }
