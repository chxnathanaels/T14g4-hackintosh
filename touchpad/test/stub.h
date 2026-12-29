// enough of IOKit to run VoodooI2CControllerDriver.cpp on Linux, on top of a model of the DesignWare controller
#pragma once
#include <cstdint>
#include <cstdio>
#include <cstring>
#include <cstdlib>
#include <cstdarg>
typedef uint8_t UInt8; typedef uint16_t UInt16; typedef uint32_t UInt32; typedef uint64_t UInt64; typedef int32_t SInt32; typedef int64_t SInt64; typedef unsigned UInt; typedef uint64_t AbsoluteTime; typedef int IOReturn; typedef unsigned IOOptionBits;
#define EXPORT
#define kIOReturnSuccess 0
#define kIOReturnError 1
#define kIOReturnBusy 2
#define kIOReturnTimeout 3
#define kIOReturnNotReady 4
#define kIOReturnNoResources 5
#define kIOReturnNoMemory 6
#define kIOReturnStillOpen 7
#define kIOReturnUnsupported 8
#define kIOPMAckImplied 0
#define THREAD_TIMED_OUT 1
#define THREAD_AWAKENED 0
#define THREAD_INTERRUPTIBLE 1
#define THREAD_UNINT 0
#define kMillisecondScale 1000000
#define OSDeclareDefaultStructors(c)
#define OSDefineMetaClassAndStructors(c, s)
#define OSSafeReleaseNULL(x) (x = nullptr)
#define OSDynamicCast(t, x) (static_cast<t *>(x))
#define OSTypeAlloc(t) (new t)
#define OSMemberFunctionCast(t, self, f) nullptr
#define kOSBooleanTrue nullptr
#define SYSCTL_DECL(x)
#define SYSCTL_HANDLER_ARGS (void *oidp, void *arg1, int arg2, sysctl_req *req)
#define SYSCTL_PROC(p, n, name, k, a, b, f, fmt, d) static int sysctl_##p##_##name; static void *use_##name() { return (void *)f; }
#define CTLTYPE_INT 0
#define CTLTYPE_STRING 0
#define CTLFLAG_RW 0
#define CTLFLAG_RD 0
#define CTLFLAG_LOCKED 0
struct sysctl_req { void *newptr; };
inline int sysctl_handle_int(void *, int *, int, sysctl_req *) { return 0; } inline int sysctl_handle_string(void *, char *, int, sysctl_req *) { return 0; }
#define sysctl_register_oid(x) (void)(x)
#define sysctl_unregister_oid(x) (void)(x)
extern bool quiet; extern uint64_t now_ns; void advance(uint64_t ns);
inline void IOLog(const char *f, ...) { if (quiet) return; va_list a; va_start(a, f); vprintf(f, a); va_end(a); }
inline void IODelay(unsigned us) { advance(us * 1000ull); } inline void IOSleep(unsigned ms) { advance(ms * 1000000ull); }
inline void nanoseconds_to_absolutetime(uint64_t n, uint64_t *a) { *a = n; } inline void clock_absolutetime_interval_to_deadline(uint64_t a, uint64_t *d) { *d = now_ns + a; }
inline void clock_interval_to_deadline(unsigned n, unsigned scale, uint64_t *d) { *d = now_ns + (uint64_t)n * scale; }
inline SInt32 OSIncrementAtomic(SInt32 *p) { return (*p)++; } inline SInt32 OSDecrementAtomic(SInt32 *p) { return (*p)--; }
inline bool PE_parse_boot_argn(const char *, void *, int) { return false; }
struct IOLock {}; inline IOLock *IOLockAlloc() { return new IOLock; } inline void IOLockFree(IOLock *) {} inline void IOLockLock(IOLock *) {} inline void IOLockUnlock(IOLock *) {}
struct OSObject { void release() {} void retain() {} virtual ~OSObject() {} }; struct OSDictionary : OSObject { static OSDictionary *withCapacity(int) { return nullptr; } };
struct OSArray : OSObject { static OSArray *withCapacity(int) { return new OSArray; } int getCount() { return 0; } void setObject(OSObject *) {} void removeObject(int) {} OSObject *getLastObject() { return nullptr; } };
struct OSIterator : OSObject { OSObject *getNextObject() { return nullptr; } };
inline void setOSDictionaryNumber(OSDictionary *, const char *, unsigned) {}
struct OSNumber : OSObject { UInt32 unsigned32BitValue() { return 0; } }; struct OSBoolean : OSObject { bool getValue() { return false; } };
#define gIOServicePlane 0
struct IOService; struct IOCommandGate; struct IOWorkLoop : OSObject { int addEventSource(IOCommandGate *) { return 0; } void removeEventSource(IOCommandGate *) {} };
struct IOCommandGate : OSObject { typedef void *Action; static IOCommandGate *commandGate(OSObject *) { return new IOCommandGate; } int commandSleep(void *e, uint64_t deadline, int); void commandWakeup(void *e); int runAction(Action, void *, void *) { return 0; } };
typedef void *IOInterruptAction; struct IOPMPowerState { int v[12]; };
struct IOService : OSObject { virtual void free() {} virtual bool init(OSDictionary *) { return true; } virtual IOService *probe(IOService *, SInt32 *) { return this; } virtual bool start(IOService *) { return true; } virtual void stop(IOService *) {}
  virtual IOReturn setPowerState(unsigned long, IOService *) { return 0; } virtual IOWorkLoop *getWorkLoop() const { static IOWorkLoop w; return &w; } const char *getName() { return "sim"; } void PMinit() {} void PMstop() {} void joinPMtree(IOService *) {} void registerPowerDriver(IOService *, void *, int) {}
  void setProperty(const char *, void *) {} void registerService() {} bool attach(IOService *, IOService * = nullptr) { return true; } void detach(IOService *) {} OSDictionary *dictionaryWithProperties() { return nullptr; } OSObject *getProperty(const char *, int = 0) { return nullptr; } OSIterator *getChildIterator(int) { return nullptr; } };
#define gIOACPIPlane 0
typedef IOService IOACPIPlatformDevice;
