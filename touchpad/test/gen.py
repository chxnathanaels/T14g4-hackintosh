import sys,re,subprocess
rev,out=sys.argv[1:3]
R='/home/claude/src/v291/VoodooI2C'; D='VoodooI2C/VoodooI2C/VoodooI2CController/'
def f(n):
    return open(R+'/'+D+n).read() if rev=='work' else subprocess.check_output(['git','-C',R,'show',rev+':'+D+n],text=True)
strip=lambda s: re.sub(r'^#include.*$','',s,flags=re.M)
o='#include "stub.h"\n#define kIOReturnNotFound 9\n#define BIT(nr) (1UL << (nr))\n#define kVoodooI2CIOPMNumberPowerStates 2\nenum VoodooI2CState { kVoodooI2CStateOff = 0, kVoodooI2CStateOn = 1 };\nstatic IOPMPowerState VoodooI2CIOPMPowerStates[2];\ninline const char *getMatchedName(IOService *) { return "x"; }\n'
o+=strip(f('VoodooI2CControllerConstants.hpp'))
o+='''
struct FakeDev { IOACPIPlatformDevice *acpi_device; const char *name; bool access_intr_mask_workaround; }; struct VoodooI2CController { FakeDev physical_device; };
struct VoodooI2CControllerDriver; struct VoodooI2CControllerNub : IOService { VoodooI2CController *controller; const char *name = "sim";
  UInt32 readRegister(int o); void writeRegister(UInt32 v, int o); void disableInterrupt(int); void enableInterrupt(int); IOReturn registerInterrupt(int, void *, void *, int) { return 0; } void unregisterInterrupt(int) {}
  IOReturn getACPIParams(const char *, UInt32 *, UInt32 *, UInt32 *) { return 1; } };
struct VoodooI2CDeviceNub : IOService { bool init(OSDictionary *) { return true; } bool attach(void *, void *) { return true; } bool start(void *) { return true; } void stop(void *) {} void detach(void *) {} };
#define private public
'''
o+=strip(f('VoodooI2CControllerDriver.hpp'))+'\n#undef private\n'+strip(f('VoodooI2CControllerDriver.cpp'))
if rev!='work' and 'static int vi_rx ' not in o: o+='\nstatic int vi_rx = 0, vi_rx_timeouts = 0;\n#define OLD 1\n'
o+=open('sim.inc').read()
open(out,'w').write(o)
