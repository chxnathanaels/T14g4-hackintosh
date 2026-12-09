// T14G4 wake-failure diagnostic.
//
// When the display13 framebuffer refuses its wake power state (state 2), IOGraphics
// keeps WindowServer in an uninterruptible _extEntry() wait and the userspace
// watchdog panics ~120 s later, wiping the registry diagnostics. This module keeps
// a CPU copy of the relevant registry records taken at the failing callback and,
// only if the same framebuffer has not reached state 2 within 20 s, writes them
// once per boot to NVRAM (Lilu vendor GUID) so they survive the panic.
//
// Read back:  nvram 4D1FDA02-38C7-4A6A-9CC6-4BCCA8B30102:wex-wakefail
//             nvram 4D1FDA02-38C7-4A6A-9CC6-4BCCA8B30102:wex-wakefail-pwr
// Disable:    -wexwakediag-off
#pragma once
#include <Headers/kern_nvram.hpp>
#include <Headers/kern_util.hpp>
#include <kern/thread_call.h>
#include <kern/clock.h>
#include <IOKit/IOLocks.h>

namespace T14WakeDiag {

// Filled by prepareDisplay13Wake / restoreDisplay13ResourcesLocked (last call wins).
struct Probe {
    uint32_t restoreExit;   // source line of the restore exit; 0 = restore succeeded
    uint32_t restoreStatus; // Display13Power::Status of the restore, UINT32_MAX if not reached
    uint32_t prepDriver;    // Display13Power::Driver register read in prepareDisplay13Wake
    uint32_t prepFlags;     // see prepareDisplay13Wake
    uint32_t prepDDI;
    uint32_t prepPipe;
};
static Probe probe {0,UINT32_MAX,0,0,UINT32_MAX,UINT32_MAX};

enum Stage : uint32_t {
    StagePrepare=1,   // prepareDisplay13Wake returned false
    StageNative=2,    // native AppleIntelFramebuffer power callback failed
    StageFinish=3,    // finishDisplay13SystemWake returned false
};

struct Header {
    char magic[4];          // "WXWF"
    uint16_t version,size;  // 1, total bytes written
    uint32_t stage,status,fbIndex,nativePower,failures,successes;
    uint32_t restoreExit,restoreStatus,prepDriver,prepFlags,prepDDI,prepPipe;
    uint64_t uptimeMs;
};

static const char *primaryKeys[]={"WEXDisplay13SharedResume","WEXDisplay13ResumePorts",
    "WEXDisplay13SystemWakeEvents","T14WakeResync"};
static const char *powerKeys[]={"N97FBPowerRestore","N97FBFirstPowerError"};

static constexpr uint32_t primaryMax=768,powerMax=600;
static IOLock *lock;
static thread_call_t call;
alignas(8) static uint8_t primary[primaryMax];
alignas(8) static uint8_t power[powerMax];
static uint32_t primaryLen,powerLen;
static uint32_t successes[3],failures[3];
static uint32_t armedIndex=UINT32_MAX,armedSuccesses;
static bool written,armed;
static int disabled=-1;

static uint32_t appendKeys(uint8_t *buf,uint32_t off,uint32_t max,const char *const *keys,unsigned count) {
    auto root=IORegistryEntry::getRegistryRoot();
    for(unsigned i=0;i<count;++i) {
        auto data=OSDynamicCast(OSData,root->getProperty(keys[i]));
        uint32_t len=data ? data->getLength() : 0;
        if(off+4>max)break;
        if(off+4+len>max)len=0;            // keep the record framing intact
        memcpy(buf+off,&len,4);off+=4;
        if(len){memcpy(buf+off,data->getBytesNoCopy(),len);off+=len;}
    }
    return off;
}

static void writeOut(thread_call_param_t,thread_call_param_t) {
    uint8_t p[primaryMax],w[powerMax];uint32_t pl=0,wl=0;bool go=false;
    IOLockLock(lock);
    if(armed && !written && armedIndex<3 && successes[armedIndex]==armedSuccesses) {
        written=true;go=true;
        // Stamp the final counters into the header copy.
        auto h=reinterpret_cast<Header *>(primary);
        h->failures=failures[armedIndex];h->successes=successes[armedIndex];
        pl=primaryLen;wl=powerLen;memcpy(p,primary,pl);memcpy(w,power,wl);
    }
    armed=false;
    IOLockUnlock(lock);
    if(!go)return;
    NVStorage nv;
    if(nv.init()) {
        nv.write("wex-wakefail",p,pl,NVStorage::OptRaw);
        if(wl)nv.write("wex-wakefail-pwr",w,wl,NVStorage::OptRaw);
        nv.sync();
    }
    nv.deinit();
    IORegistryEntry::getRegistryRoot()->setProperty("T14WakeDiagWritten",true);
}

// Called once per wrapDisplay13SetPowerState with the final result.
static void note(uint32_t fbIndex,uint32_t state,uint32_t result,uint32_t stage,uint32_t status,uint32_t nativePower) {
    if(state!=2 || fbIndex>=3)return;
    if(disabled<0)disabled=checkKernelArgument("-wexwakediag-off");
    if(disabled)return;
    if(!lock) {
        auto l=IOLockAlloc();if(!l)return;
        if(!__sync_bool_compare_and_swap(&lock,static_cast<IOLock *>(nullptr),l))IOLockFree(l);
    }
    IOLockLock(lock);
    if(result==0) {
        ++successes[fbIndex];
        IOLockUnlock(lock);return;
    }
    ++failures[fbIndex];
    if(written){IOLockUnlock(lock);return;}
    // Keep the latest failing snapshot; the timer decides whether it was fatal.
    Header h {};
    memcpy(h.magic,"WXWF",4);h.version=1;
    h.stage=stage;h.status=status;h.fbIndex=fbIndex;h.nativePower=nativePower;
    h.failures=failures[fbIndex];h.successes=successes[fbIndex];
    h.restoreExit=probe.restoreExit;h.restoreStatus=probe.restoreStatus;
    h.prepDriver=probe.prepDriver;h.prepFlags=probe.prepFlags;h.prepDDI=probe.prepDDI;h.prepPipe=probe.prepPipe;
    uint64_t now;clock_get_uptime(&now);absolutetime_to_nanoseconds(now,&now);h.uptimeMs=now/1000000ULL;
    memcpy(primary,&h,sizeof(h));
    primaryLen=appendKeys(primary,sizeof(h),primaryMax,primaryKeys,arraySize(primaryKeys));
    reinterpret_cast<Header *>(primary)->size=static_cast<uint16_t>(primaryLen);
    powerLen=appendKeys(power,0,powerMax,powerKeys,arraySize(powerKeys));
    const bool arm=!armed;
    if(arm){armed=true;armedIndex=fbIndex;armedSuccesses=successes[fbIndex];}
    IOLockUnlock(lock);
    if(!arm)return;
    if(!call)call=thread_call_allocate(writeOut,nullptr);
    if(!call)return;
    uint64_t deadline;clock_interval_to_deadline(20,kSecondScale,&deadline);
    thread_call_enter_delayed(call,deadline);
}

} // namespace T14WakeDiag
