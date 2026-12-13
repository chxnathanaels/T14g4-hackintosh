// T14G4 battery package power limit.
//
// Windows (Lenovo DTT) caps the i5-1345U at PL1=PL2=11 W on battery by writing
// the MMIO copy of the package RAPL limit (MCHBAR+0x59A0); the MSR copy stays at
// the BIOS 64 W. The CPU enforces the lower of the two. macOS has no DTT, so the
// MMIO limit stays at the BIOS value. This module mirrors DTT: on battery it
// writes PL1/PL2 = t14plbat watts (default 11) to the MMIO limit only; on AC it
// restores the value the BIOS left at boot. MSR 0x610 is never written, so XCPM
// is not touched. A 10 s timer re-applies after wake (firmware may reset it) and
// follows charger plug/unplug. Nothing is written if the MMIO limit is locked.
//
// Boot-args: -t14pl-off disables; t14plbat=N sets the battery limit (5..64 W).
// Registry (root): T14PowerLimit = <state>.
#pragma once
#include <Headers/kern_util.hpp>
#include <IOKit/IOService.h>
#include <IOKit/IOMemoryDescriptor.h>
#include <IOKit/pci/IOPCIDevice.h>
#include <IOKit/pwr_mgt/RootDomain.h>
#include <kern/thread_call.h>
#include <kern/clock.h>

namespace T14PowerLimit {

static thread_call_t call;
static IOMemoryMap *map;
static volatile uint32_t *limitLo,*limitHi;   // MCHBAR+0x59A0 / +0x59A4
static uint64_t biosValue;                    // MMIO limit as the BIOS left it
static uint32_t batteryWatts=11,powerUnit=3,applied,writes,lastMode=2;
static bool ready,failed;

static inline uint64_t readMSR(uint32_t msr) {
    uint32_t lo,hi;
    asm volatile("rdmsr" : "=a"(lo), "=d"(hi) : "c"(msr));
    return (static_cast<uint64_t>(hi)<<32)|lo;
}

static uint64_t readLimit() {return (static_cast<uint64_t>(*limitHi)<<32)|*limitLo;}

static void publish() {
    // state: watts, unit, mode (0 battery, 1 AC, 2 unknown), writes, bios lo/hi, current lo/hi
    uint32_t s[8]={batteryWatts,powerUnit,lastMode,writes,
        static_cast<uint32_t>(biosValue),static_cast<uint32_t>(biosValue>>32),
        limitLo?*limitLo:0,limitHi?*limitHi:0};
    IORegistryEntry::getRegistryRoot()->setProperty("T14PowerLimit",s,sizeof(s));
}

static bool setup() {
    // Host bridge 00:00.0 holds MCHBAR at config 0x48 (bit 0 = enable).
    auto match=IOService::serviceMatching("IOPCIDevice");
    if(!match)return false;
    IOPCIDevice *host=nullptr;
    if(auto it=IOService::getMatchingServices(match)) {
        while(auto o=it->getNextObject()) {
            auto d=OSDynamicCast(IOPCIDevice,o);
            if(d && !d->getBusNumber() && !d->getDeviceNumber() && !d->getFunctionNumber() &&
               d->configRead16(0)==0x8086){host=d;host->retain();break;}
        }
        it->release();
    }
    match->release();
    if(!host)return false;
    const uint64_t bar=(static_cast<uint64_t>(host->configRead32(0x4C))<<32)|host->configRead32(0x48);
    host->release();
    if(!(bar&1))return false;
    const uint64_t base=bar&~0x1FFFFULL;
    if(!base || base>=0x100000000ULL)return false;
    auto md=IOMemoryDescriptor::withPhysicalAddress(base+0x5000,0x1000,kIODirectionInOut);
    if(!md)return false;
    map=md->map(kIOMapInhibitCache);
    md->release();
    if(!map)return false;
    auto va=reinterpret_cast<volatile uint8_t *>(map->getVirtualAddress());
    limitLo=reinterpret_cast<volatile uint32_t *>(va+0x9A0);
    limitHi=reinterpret_cast<volatile uint32_t *>(va+0x9A4);
    biosValue=readLimit();
    if(biosValue==~0ULL || !biosValue)return false;
    powerUnit=static_cast<uint32_t>(readMSR(0x606)&0xF);   // 1/2^unit W
    if(powerUnit>10)return false;
    return true;
}

// Replace PL1 (bits 14:0) and PL2 (bits 46:32) with `watts`, keep enables/time windows.
static uint64_t withWatts(uint64_t v,uint32_t watts) {
    const uint64_t w=static_cast<uint64_t>(watts)<<powerUnit;
    v=(v&~0x7FFFULL)|(w&0x7FFF)|(1ULL<<15);
    v=(v&~(0x7FFFULL<<32))|((w&0x7FFF)<<32)|(1ULL<<47);
    return v;
}

static int onBattery() {
    int mode=2;
    if(auto m=IOService::serviceMatching("IOPMPowerSource")) {
        if(auto it=IOService::getMatchingServices(m)) {
            while(auto o=it->getNextObject()) {
                auto s=OSDynamicCast(IOService,o);
                auto b=s?OSDynamicCast(OSBoolean,s->getProperty("ExternalConnected")):nullptr;
                if(b){mode=b->isTrue()?1:0;break;}
            }
            it->release();
        }
        m->release();
    }
    return mode;
}

static void tick(thread_call_param_t,thread_call_param_t) {
    if(!ready && !failed) {
        ready=setup();
        if(!ready)failed=true;
    }
    if(ready && !(readLimit()&(1ULL<<63))) {
        const int mode=onBattery();
        if(mode!=2) {
            const uint64_t want=mode==0?withWatts(readLimit(),batteryWatts):biosValue;
            if(readLimit()!=want) {
                *limitLo=static_cast<uint32_t>(want);
                *limitHi=static_cast<uint32_t>(want>>32);
                ++writes;
            }
            lastMode=static_cast<uint32_t>(mode);
        }
        publish();
    }
    if(failed){IORegistryEntry::getRegistryRoot()->setProperty("T14PowerLimit","unavailable");return;}
    uint64_t deadline;clock_interval_to_deadline(10,kSecondScale,&deadline);
    thread_call_enter_delayed(call,deadline);
}

static void start() {
    if(checkKernelArgument("-t14pl-off"))return;
    uint32_t w=0;
    if(PE_parse_boot_argn("t14plbat",&w,sizeof(w)) && w>=5 && w<=64)batteryWatts=w;
    call=thread_call_allocate(tick,nullptr);
    if(!call)return;
    // Give IOKit time to publish the host bridge and the battery service.
    uint64_t deadline;clock_interval_to_deadline(30,kSecondScale,&deadline);
    thread_call_enter_delayed(call,deadline);
}

} // namespace T14PowerLimit
