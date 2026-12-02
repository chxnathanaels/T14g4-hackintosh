//
//  VoodooInputSimulatorDevice.cpp
//  VoodooInput
//
//  Copyright © 2018 Alexandre Daoud and Kishor Prins. All rights reserved.
//

#include "VoodooInput.hpp"
#include <pexpert/pexpert.h>
static bool keepPalm = false;
static bool keepPalmChecked = false;
static UInt32 palmOverrides = 0;
// Contact values reported for touchpads without pressure (VoodooI2C PTP): live-tunable for the T14 Gen 4 small-movement test.
// sysctl debug.vi_contact="MAJOR,MINOR,SIZE,PRESSURE" (default 20,20,10,5 = upstream), debug.vi_palm=1 keeps palm tags.
#include <sys/sysctl.h>
static volatile int viMaj = 20, viMin = 20, viSize = 10, viPres = 5;
static int viContactSysctl SYSCTL_HANDLER_ARGS {
    char buf[32];
    snprintf(buf, sizeof(buf), "%d,%d,%d,%d", viMaj, viMin, viSize, viPres);
    int e = sysctl_handle_string(oidp, buf, sizeof(buf), req);
    if (!e && req->newptr) {
        int a, b, c, d;
        if (sscanf(buf, "%d,%d,%d,%d", &a, &b, &c, &d) != 4 || a < 0 || a > 255 || b < 0 || b > 255 || c < 0 || c > 255 || d < 0 || d > 255) return EINVAL;
        viMaj = a; viMin = b; viSize = c; viPres = d;
    }
    return e;
}
SYSCTL_PROC(_debug, OID_AUTO, vi_contact, CTLTYPE_STRING | CTLFLAG_RW | CTLFLAG_LOCKED, nullptr, 0, viContactSysctl, "A", "");
static int viPalmSysctl SYSCTL_HANDLER_ARGS {
    int v = keepPalm ? 1 : 0;
    int e = sysctl_handle_int(oidp, &v, 0, req);
    if (!e && req->newptr) keepPalm = v != 0;
    return e;
}
SYSCTL_PROC(_debug, OID_AUTO, vi_palm, CTLTYPE_INT | CTLFLAG_RW | CTLFLAG_LOCKED, nullptr, 0, viPalmSysctl, "I", "");
static bool viSysctlRegistered = false;
// Smoothing for coarse touchpads (T14 Gen 4: one pad step = ~6 MT2 units). Each finger's reported position moves toward
// the real one by K/16 per report, so slow movement arrives as small continuous steps instead of "0, 0, jump".
// debug.vi_smooth=K: 16 = off (upstream behaviour), 8 = half, 4 = quarter. Boot-arg vismooth=K.
static volatile int viSmooth = 16;
static SInt32 viFx[15], viFy[15];   // filtered position, MT2 units * 16
static bool viFOn[15];
static bool viSeen[15];
// Larger than any real finger movement in one report (~8 ms): snap instead of gliding (finger swap, ID reuse).
static const SInt32 kViSnap = 400 * 16;
static int viSmoothSysctl SYSCTL_HANDLER_ARGS {
    int v = viSmooth;
    int e = sysctl_handle_int(oidp, &v, 0, req);
    if (!e && req->newptr) { if (v < 1 || v > 16) return EINVAL; viSmooth = v; }
    return e;
}
SYSCTL_PROC(_debug, OID_AUTO, vi_smooth, CTLTYPE_INT | CTLFLAG_RW | CTLFLAG_LOCKED, nullptr, 0, viSmoothSysctl, "I", "");
#include "VoodooInputSimulatorDevice.hpp"
#include "../VoodooInputMultitouch/MultitouchHelpers.h"
#include "VoodooInputIDs.hpp"

#include <IOKit/IOWorkLoop.h>
#include <IOKit/IOCommandGate.h>

#define super IOHIDDevice
OSDefineMetaClassAndStructors(VoodooInputSimulatorDevice, IOHIDDevice);


const unsigned char report_descriptor[] = {0x05, 0x01, 0x09, 0x02, 0xa1, 0x01, 0x09, 0x01, 0xa1, 0x00, 0x05, 0x09, 0x19, 0x01, 0x29, 0x03, 0x15, 0x00, 0x25, 0x01, 0x85, 0x02, 0x95, 0x03, 0x75, 0x01, 0x81, 0x02, 0x95, 0x01, 0x75, 0x05, 0x81, 0x01, 0x05, 0x01, 0x09, 0x30, 0x09, 0x31, 0x15, 0x81, 0x25, 0x7f, 0x75, 0x08, 0x95, 0x02, 0x81, 0x06, 0x95, 0x04, 0x75, 0x08, 0x81, 0x01, 0xc0, 0xc0, 0x05, 0x0d, 0x09, 0x05, 0xa1, 0x01, 0x06, 0x00, 0xff, 0x09, 0x0c, 0x15, 0x00, 0x26, 0xff, 0x00, 0x75, 0x08, 0x95, 0x10, 0x85, 0x3f, 0x81, 0x22, 0xc0, 0x06, 0x00, 0xff, 0x09, 0x0c, 0xa1, 0x01, 0x06, 0x00, 0xff, 0x09, 0x0c, 0x15, 0x00, 0x26, 0xff, 0x00, 0x85, 0x44, 0x75, 0x08, 0x96, 0x6b, 0x05, 0x81, 0x00, 0xc0};

void VoodooInputSimulatorDevice::constructReport(const VoodooInputEvent& multitouch_event) {
    if (!ready_for_reports)
        return;

    command_gate->runAction(OSMemberFunctionCast(IOCommandGate::Action, this, &VoodooInputSimulatorDevice::constructReportGated), (void*)&multitouch_event);
}

void VoodooInputSimulatorDevice::sendReport() {
#if DEBUG
    size_t fingerCount = (input_report_buffer->getLength() - sizeof(MAGIC_TRACKPAD_INPUT_REPORT)) / sizeof(MAGIC_TRACKPAD_INPUT_REPORT_FINGER);
    IOLog("Sending report with touch active %d, button %d, finger count %zu\n", input_report->TouchActive, input_report->Button, fingerCount);
    for (size_t i = 0; i < fingerCount; i++) {
        MAGIC_TRACKPAD_INPUT_REPORT_FINGER &f = input_report->FINGERS[i];
        IOLog("[%zu] (%d, %d) F%d St%d Maj%d Min%d Sz%d P%d ID%d A%d\n", i, f.X, f.Y, f.Finger, f.State, f.Touch_Major, f.Touch_Minor, f.Size, f.Pressure, f.Identifier, f.Angle);
    }
#endif
    handleReport(input_report_buffer, kIOHIDReportTypeInput);
}

void VoodooInputSimulatorDevice::constructReportGated(const VoodooInputEvent& multitouch_event) {
    AbsoluteTime timestamp = multitouch_event.timestamp;

    input_report->ReportID = 0x02;
    input_report->Unused[0] = 0;
    input_report->Unused[1] = 0;
    input_report->Unused[2] = 0;
    input_report->Unused[3] = 0;
    input_report->Unused[4] = 0;

    const VoodooInputTransducer* transducer = &multitouch_event.transducers[0];

    // physical button
    input_report->Button = transducer->isPhysicalButtonDown;
    
    // touch active

    // rotation check
    
    UInt8 transform = engine->getTransformKey();

    // multitouch report id
    input_report->multitouch_report_id = 0x31; // Magic
    
    // timestamp
    AbsoluteTime relative_timestamp = timestamp;
    
    SUB_ABSOLUTETIME(&relative_timestamp, &start_timestamp);
    
    UInt64 milli_timestamp;
    
    absolutetime_to_nanoseconds(relative_timestamp, &milli_timestamp);
    
    milli_timestamp /= 1000000;
    
    input_report->timestamp_buffer[0] = (milli_timestamp << 0x3) | 0x4;
    input_report->timestamp_buffer[1] = (milli_timestamp >> 0x5) & 0xFF;
    input_report->timestamp_buffer[2] = (milli_timestamp >> 0xd) & 0xFF;
    
    // finger data
    bool input_active = input_report->Button;
    bool is_error_input_active = false;
    
    for (int j = 0; j < 15; j++) viSeen[j] = false;
    
    for (int i = 0; i < multitouch_event.contact_count; i++) {
        const VoodooInputTransducer* transducer = &multitouch_event.transducers[i];

        if (!transducer || !transducer->isValid)
            continue;

        if (transducer->type == VoodooInputTransducerType::STYLUS) {
            continue;
        }

        // in case the obtained id is greater than 14, usually 0~4 for common devices.
        UInt16 touch_id = transducer->secondaryId % 15;
        input_active |= transducer->isTransducerActive;

        MAGIC_TRACKPAD_INPUT_REPORT_FINGER& finger_data = input_report->FINGERS[i];

        IOFixed scaled_x = ((transducer->currentCoordinates.x * 1.0f) / engine->getLogicalMaxX()) * MT2_MAX_X;
        IOFixed scaled_y = ((transducer->currentCoordinates.y * 1.0f) / engine->getLogicalMaxY()) * MT2_MAX_Y;

        if (scaled_x < 1 && scaled_y >= MT2_MAX_Y) {
            is_error_input_active = true;
        }
        
        if (transform) {
            if (transform & kIOFBSwapAxes) {
                scaled_x = ((transducer->currentCoordinates.y * 1.0f) / engine->getLogicalMaxY()) * MT2_MAX_X;
                scaled_y = ((transducer->currentCoordinates.x * 1.0f) / engine->getLogicalMaxX()) * MT2_MAX_Y;
            }
            
            if (transform & kIOFBInvertX) {
                scaled_x = MT2_MAX_X - scaled_x;
            }
            if (transform & kIOFBInvertY) {
                scaled_y = MT2_MAX_Y - scaled_y;
            }
        }

        finger_data.State = touch_active[touch_id] ? kTouchStateActive : kTouchStateStart;
        touch_active[touch_id] = transducer->isTransducerActive || transducer->isPhysicalButtonDown;

        finger_data.Finger = transducer->fingerType;
        // T14 Gen 4 test: the touchpad firmware clears the PTP confidence bit near the pad edge, VoodooI2C then marks the
        // finger as a palm, and newer macOS stops or damps a palm's pointer motion. Report it as a normal finger unless
        // -vipalm is set. Overrides are counted in the "PalmOverrides" property.
        if (finger_data.Finger == kMT2FingerTypePalm && !keepPalm) {
            finger_data.Finger = kMT2FingerTypeIndexFinger;
            if ((++palmOverrides & 0xFF) == 1) setProperty("PalmOverrides", palmOverrides, 32);
        }

        if (transducer->supportsPressure) {
            finger_data.Pressure = transducer->currentCoordinates.pressure;
            finger_data.Size = transducer->currentCoordinates.width;
            finger_data.Touch_Major = transducer->currentCoordinates.width;
            finger_data.Touch_Minor = transducer->currentCoordinates.width;
        } else {
            finger_data.Pressure = (UInt8)viPres;
            finger_data.Size = (UInt8)viSize;
            finger_data.Touch_Major = (UInt8)viMaj;
            finger_data.Touch_Minor = (UInt8)viMin;
        }
        
        if (input_report->Button) {
            finger_data.Pressure = 120;
        }
        
        if (!transducer->isTransducerActive && !transducer->isPhysicalButtonDown) {
            finger_data.State = kTouchStateStop;
            finger_data.Size = 0x0;
            finger_data.Pressure = 0x0;
            finger_data.Touch_Minor = 0;
            finger_data.Touch_Major = 0;
        }

        {
            const int k = viSmooth;
            const SInt32 rx = (SInt32)scaled_x * 16, ry = (SInt32)scaled_y * 16;
            viSeen[touch_id] = true;
            const SInt32 dx = rx - viFx[touch_id], dy = ry - viFy[touch_id];
            const bool far = dx > kViSnap || dx < -kViSnap || dy > kViSnap || dy < -kViSnap;
            if (k >= 16 || far || finger_data.State == kTouchStateStart || finger_data.State == kTouchStateStop || !viFOn[touch_id]) {
                viFx[touch_id] = rx; viFy[touch_id] = ry;
            } else {
                viFx[touch_id] += (rx - viFx[touch_id]) * k / 16;
                viFy[touch_id] += (ry - viFy[touch_id]) * k / 16;
            }
            viFOn[touch_id] = finger_data.State != kTouchStateStop;
            scaled_x = (IOFixed)((viFx[touch_id] + 8) / 16);
            scaled_y = (IOFixed)((viFy[touch_id] + 8) / 16);
        }
        finger_data.X = (SInt16)(scaled_x - (MT2_MAX_X / 2));
        finger_data.Y = (SInt16)(scaled_y - (MT2_MAX_Y / 2)) * -1;
        
        finger_data.Angle = 0x4; // pi/2
        finger_data.Identifier = touch_id + 1;
    }
    for (int j = 0; j < 15; j++) if (!viSeen[j]) viFOn[j] = false;   // finger gone this report: next touch starts fresh

    if (input_active)
        input_report->TouchActive = 0x3;
    else
        input_report->TouchActive = 0x2;

    vm_size_t total_report_len = sizeof(MAGIC_TRACKPAD_INPUT_REPORT) +
        sizeof(MAGIC_TRACKPAD_INPUT_REPORT_FINGER) * multitouch_event.contact_count;

    if (!is_error_input_active) {
        input_report_buffer->setLength(total_report_len);
        sendReport();
    }
    
    if (!input_active) {
        memset(touch_active, false, sizeof(touch_active));

        input_report->FINGERS[0].Size = 0x0;
        input_report->FINGERS[0].Pressure = 0x0;
        input_report->FINGERS[0].Touch_Major = 0x0;
        input_report->FINGERS[0].Touch_Minor = 0x0;

        milli_timestamp += 10;

        input_report->timestamp_buffer[0] = (milli_timestamp << 0x3) | 0x4;
        input_report->timestamp_buffer[1] = (milli_timestamp >> 0x5) & 0xFF;
        input_report->timestamp_buffer[2] = (milli_timestamp >> 0xd) & 0xFF;
        input_report_buffer->setLength(total_report_len);
        sendReport();

        input_report->FINGERS[0].Finger = kMT2FingerTypeUndefined;
        input_report->FINGERS[0].State = kTouchStateInactive;
        input_report_buffer->setLength(total_report_len);
        sendReport();

        milli_timestamp += 10;

        input_report->timestamp_buffer[0] = (milli_timestamp << 0x3) | 0x4;
        input_report->timestamp_buffer[1] = (milli_timestamp >> 0x5) & 0xFF;
        input_report->timestamp_buffer[2] = (milli_timestamp >> 0xd) & 0xFF;
        input_report_buffer->setLength(sizeof(MAGIC_TRACKPAD_INPUT_REPORT));
        sendReport();
    }

    memset(input_report, 0, total_report_len);
}

bool VoodooInputSimulatorDevice::start(IOService* provider) {
    if (!keepPalmChecked) {
        int dummy[4];
        keepPalm = PE_parse_boot_argn("-vipalm", dummy, sizeof(dummy));
        keepPalmChecked = true;
    }
    setProperty("PalmOverride", keepPalm ? kOSBooleanFalse : kOSBooleanTrue);
    {
        char b[32];
        if (PE_parse_boot_argn("vicontact", b, sizeof(b))) {
            int a, c, d, f;
            if (sscanf(b, "%d,%d,%d,%d", &a, &c, &d, &f) == 4 && a >= 0 && a <= 255 && c >= 0 && c <= 255 && d >= 0 && d <= 255 && f >= 0 && f <= 255) {
                viMaj = a; viMin = c; viSize = d; viPres = f;
            }
        }
    }
    { int k; if (PE_parse_boot_argn("vismooth", &k, sizeof(k)) && k >= 1 && k <= 16) viSmooth = k; }
    if (!viSysctlRegistered) {
        sysctl_register_oid(&sysctl__debug_vi_contact);
        sysctl_register_oid(&sysctl__debug_vi_palm);
        sysctl_register_oid(&sysctl__debug_vi_smooth);
        viSysctlRegistered = true;
    }
    if (!super::start(provider))
        return false;
    ready_for_reports = false;

    input_report_buffer = IOBufferMemoryDescriptor::inTaskWithOptions(kernel_task, 0,
        sizeof(MAGIC_TRACKPAD_INPUT_REPORT) + sizeof(MAGIC_TRACKPAD_INPUT_REPORT_FINGER) * VOODOO_INPUT_MAX_TRANSDUCERS);
    if (!input_report_buffer) {
        IOLog("%s Could not allocate IOBufferMemoryDescriptor\n", getName());
        return false;
    }
    input_report = (MAGIC_TRACKPAD_INPUT_REPORT *) input_report_buffer->getBytesNoCopy();

    clock_get_uptime(&start_timestamp);
    
    engine = OSDynamicCast(VoodooInput, provider);
    
    if (!engine) {
        releaseResources();
        return false;
    }

    work_loop = this->getWorkLoop();
    if (!work_loop) {
        IOLog("%s Could not get a IOWorkLoop instance\n", getName());
        releaseResources();
        return false;
    }
    
    work_loop->retain();
    
    command_gate = IOCommandGate::commandGate(this);
    if (!command_gate || (work_loop->addEventSource(command_gate) != kIOReturnSuccess)) {
        IOLog("%s Could not open command gate\n", getName());
        releaseResources();
        return false;
    }

    PMinit();
    provider->joinPMtree(this);
    registerPowerDriver(this, PMPowerStates, kIOPMNumberPowerStates);
        
    new_get_report_buffer = nullptr;
    
    ready_for_reports = true;
    
    return true;
}

void VoodooInputSimulatorDevice::stop(IOService* provider) {
    releaseResources();
    
    PMstop();
    
    super::stop(provider);
}

IOReturn VoodooInputSimulatorDevice::setPowerState(unsigned long whichState, IOService* whatDevice) {
    if (whatDevice != this)
        return kIOReturnInvalid;
    if (whichState == 0) {
        // ready_for_reports = false;
    } else {
        // ready_for_reports = true;
    }
    return kIOPMAckImplied;
}

void VoodooInputSimulatorDevice::releaseResources() {
    if (command_gate) {
        work_loop->removeEventSource(command_gate);
        OSSafeReleaseNULL(command_gate);
    }
    input_report = nullptr;

    OSSafeReleaseNULL(work_loop);

    OSSafeReleaseNULL(new_get_report_buffer);

    OSSafeReleaseNULL(input_report_buffer);
}

IOReturn VoodooInputSimulatorDevice::setReport(IOMemoryDescriptor* report, IOHIDReportType reportType, IOOptionBits options) {
    UInt32 report_id = options & 0xFF;
    
    if (report_id == 0x1) {
        char* raw_buffer = (char*)IOMalloc(report->getLength());
        
        report->prepare();
        
        report->readBytes(0, raw_buffer, report->getLength());
        
        report->complete();
        
        if (new_get_report_buffer) {
            new_get_report_buffer->release();
        }
        
        new_get_report_buffer = OSData::withCapacity(1);
        
        if (!new_get_report_buffer) {
            return kIOReturnNoResources;
        }
        
        UInt8 value = raw_buffer[1];
        
        if (value == 0xDB) {
            unsigned char buffer[] = {0x1, 0xDB, 0x00, 0x49, 0x00};
            new_get_report_buffer->appendBytes(buffer, sizeof(buffer));
        }
        
        if (value == 0xD1) {
            unsigned char buffer[] = {0x1, 0xD1, 0x00, 0x01, 0x00};
            new_get_report_buffer->appendBytes(buffer, sizeof(buffer));
        }
        
        if (value == 0xD3) {
            unsigned char buffer[] = {0x1, 0xD3, 0x00, 0x0C, 0x00};
            new_get_report_buffer->appendBytes(buffer, sizeof(buffer));
        }
        
        if (value == 0xD0) {
            unsigned char buffer[] = {0x1, 0xD0, 0x00, 0x0F, 0x00};
            new_get_report_buffer->appendBytes(buffer, sizeof(buffer));
        }
        
        if (value == 0xA1) {
            unsigned char buffer[] = {0x1, 0xA1, 0x00, 0x06, 0x00};
            new_get_report_buffer->appendBytes(buffer, sizeof(buffer));
        }
        
        if (value == 0xD9) {
            //Sensor Surface Width = 0x3cf0 (0xf0, 0x3c) = 15.600 cm
            //Sensor Surface Height = 0x2b20 (0x20, 0x2b) = 11.040 cm

            // It's already in 0.01 mm units
            uint32_t rawWidth = engine->getPhysicalMaxX();
            uint32_t rawHeight = engine->getPhysicalMaxY();

            uint8_t rawWidthLower = rawWidth & 0xff;
            uint8_t rawWidthHigher = (rawWidth >> 8) & 0xff;

            uint8_t rawHeightLower = rawHeight & 0xff;
            uint8_t rawHeightHigher = (rawHeight >> 8) & 0xff;

            unsigned char buffer[] = {0xD9, rawWidthLower, rawWidthHigher, 0x00, 0x00, rawHeightLower, rawHeightHigher, 0x00, 0x00, 0x44, 0xE3, 0x52, 0xFF, 0xBD, 0x1E, 0xE4, 0x26}; //Sensor Surface Description
            new_get_report_buffer->appendBytes(buffer, sizeof(buffer));
        }
        
        if (value == 0x7F) {
            unsigned char buffer[] = {0x1, 0x7F, 0x00, 0x04, 0x00};
            new_get_report_buffer->appendBytes(buffer, sizeof(buffer));
        }
        
        if (value == 0xC8) {
            unsigned char buffer[] = {0x1, 0xC8, 0x00, 0x01, 0x00};
            new_get_report_buffer->appendBytes(buffer, sizeof(buffer));
        }
        
        IOFree(raw_buffer, report->getLength());
    }
    
    return kIOReturnSuccess;
}

IOReturn VoodooInputSimulatorDevice::getReport(IOMemoryDescriptor* report, IOHIDReportType reportType, IOOptionBits options) {
    UInt32 report_id = options & 0xFF;
    Boolean getReportedAllocated = true;
    
    OSData* get_buffer = OSData::withCapacity(1);

    if (!get_buffer || (report_id == 0x1 && !new_get_report_buffer)) {
       OSSafeReleaseNULL(get_buffer);
       return kIOReturnNoResources;
    }
    
    if (report_id == 0x0) {
        unsigned char buffer[] = {0x0, 0x01};
        get_buffer->appendBytes(buffer, sizeof(buffer));
    }
    
    if (report_id == 0x1) {
        get_buffer->release();
        get_buffer = new_get_report_buffer;
        getReportedAllocated = false;
    }
    
    if (report_id == 0xD1) {
        unsigned char buffer[] = {0xD1, 0x81};
        // Family ID = 0x81
        get_buffer->appendBytes(buffer, sizeof(buffer));
    }
    
    if (report_id == 0xD3) {
        unsigned char buffer[] = {0xD3, 0x01, 0x16, 0x1E, 0x03, 0x95, 0x00, 0x14, 0x1E, 0x62, 0x05, 0x00, 0x00};
        // Sensor Rows = 0x16
        // Sensor Columns = 0x1e
        get_buffer->appendBytes(buffer, sizeof(buffer));
    }
    
    if (report_id == 0xD0) {
        unsigned char buffer[] = {0xD0, 0x02, 0x01, 0x00, 0x14, 0x01, 0x00, 0x1E, 0x00, 0x02, 0x14, 0x02, 0x01, 0x0E, 0x02, 0x00}; // Sensor Region Description
        get_buffer->appendBytes(buffer, sizeof(buffer));
    }
    
    if (report_id == 0xA1) {
        unsigned char buffer[] = {0xA1, 0x00, 0x00, 0x05, 0x00, 0xFC, 0x01}; // Sensor Region Param
        get_buffer->appendBytes(buffer, sizeof(buffer));
    }
    
    if (report_id == 0xD9) {
        // Sensor Surface Width = 0x3cf0 (0xf0, 0x3c) = 15.600 cm
        // Sensor Surface Height = 0x2b20 (0x20, 0x2b) = 11.040 cm
        
        uint32_t rawWidth = engine->getPhysicalMaxX();
        uint32_t rawHeight = engine->getPhysicalMaxY();
        
        uint8_t rawWidthLower = rawWidth & 0xff;
        uint8_t rawWidthHigher = (rawWidth >> 8) & 0xff;
        
        uint8_t rawHeightLower = rawHeight & 0xff;
        uint8_t rawHeightHigher = (rawHeight >> 8) & 0xff;
        
        unsigned char buffer[] = {0xD9, rawWidthLower, rawWidthHigher, 0x00, 0x00, rawHeightLower, rawHeightHigher, 0x00, 0x00, 0x44, 0xE3, 0x52, 0xFF, 0xBD, 0x1E, 0xE4, 0x26}; // Sensor Surface Description
        get_buffer->appendBytes(buffer, sizeof(buffer));
    }
    
    if (report_id == 0x7F) {
        unsigned char buffer[] = {0x7F, 0x00, 0x00, 0x00, 0x00};
        get_buffer->appendBytes(buffer, sizeof(buffer));
    }
    
    if (report_id == 0xC8) {
        unsigned char buffer[] = {0xC8, 0x08};
        get_buffer->appendBytes(buffer, sizeof(buffer));
    }
    
    if (report_id == 0x2) {
        unsigned char buffer[] = {0x02, 0x01};
        get_buffer->appendBytes(buffer, sizeof(buffer));
    }
    
    if (report_id == 0xDB) {
        uint32_t rawWidth = engine->getPhysicalMaxX();
        uint32_t rawHeight = engine->getPhysicalMaxY();
        
        uint8_t rawWidthLower = rawWidth & 0xff;
        uint8_t rawWidthHigher = (rawWidth >> 8) & 0xff;
        
        uint8_t rawHeightLower = rawHeight & 0xff;
        uint8_t rawHeightHigher = (rawHeight >> 8) & 0xff;
        
        unsigned char buffer[] = {0xDB, 0x01, 0x02, 0x00,
            /* Start 0xD1 */ 0xD1, 0x81, /* End 0xD1 */
            0x0D, 0x00,
            /* Start 0xD3 */ 0xD3, 0x01, 0x16, 0x1E, 0x03, 0x95, 0x00, 0x14, 0x1E, 0x62, 0x05, 0x00, 0x00, /* End 0xD3 */
            0x10, 0x00,
            /* Start 0xD0 */ 0xD0, 0x02, 0x01, 0x00, 0x14, 0x01, 0x00, 0x1E, 0x00, 0x02, 0x14, 0x02, 0x01, 0x0E, 0x02, 0x00, /* End 0xD0 */
            0x07, 0x00,
            /* Start 0xA1 */ 0xA1, 0x00, 0x00, 0x05, 0x00, 0xFC, 0x01, /* End 0xA1 */
            0x11, 0x00,
            /* Start 0xD9 */ 0xD9, rawWidthLower, rawWidthHigher, 0x00, 0x00, rawHeightLower, rawHeightHigher, 0x00, 0x00, 0x44, 0xE3, 0x52, 0xFF, 0xBD, 0x1E, 0xE4, 0x26,
            /* Start 0x7F */ 0x7F, 0x00, 0x00, 0x00, 0x00 /*End 0x7F */};
        get_buffer->appendBytes(buffer, sizeof(buffer));
    }
    
    report->writeBytes(0, get_buffer->getBytesNoCopy(), get_buffer->getLength());
    
   if (getReportedAllocated) {
        get_buffer->release();
   }
    
    return kIOReturnSuccess;
}

IOReturn VoodooInputSimulatorDevice::newReportDescriptor(IOMemoryDescriptor** descriptor) const {
    IOBufferMemoryDescriptor* report_descriptor_buffer = IOBufferMemoryDescriptor::inTaskWithOptions(kernel_task, 0, sizeof(report_descriptor));
    
    if (!report_descriptor_buffer) {
        IOLog("%s Could not allocate buffer for report descriptor\n", getName());
        return kIOReturnNoResources;
    }
    
    report_descriptor_buffer->writeBytes(0, report_descriptor, sizeof(report_descriptor));
    *descriptor = report_descriptor_buffer;
    
    return kIOReturnSuccess;
}

OSString* VoodooInputSimulatorDevice::newManufacturerString() const {
    return OSString::withCString("Apple Inc.");
}

OSNumber* VoodooInputSimulatorDevice::newPrimaryUsageNumber() const {
    return OSNumber::withNumber(kHIDUsage_GD_Mouse, 32);
}

OSNumber* VoodooInputSimulatorDevice::newPrimaryUsagePageNumber() const {
    return OSNumber::withNumber(kHIDPage_GenericDesktop, 32);
}

OSNumber* VoodooInputSimulatorDevice::newProductIDNumber() const {
    return OSNumber::withNumber(VoodooInputGetProductId(), 32);
}

OSString* VoodooInputSimulatorDevice::newProductString() const {
    return OSString::withCString("Magic Trackpad 2");
}

OSString* VoodooInputSimulatorDevice::newSerialNumberString() const {
    return OSString::withCString("Voodoo Magic Trackpad 2 Simulator");
}

OSString* VoodooInputSimulatorDevice::newTransportString() const {
    return OSString::withCString("I2C");
}

OSNumber* VoodooInputSimulatorDevice::newVendorIDNumber() const {
    return OSNumber::withNumber(kVoodooInputVendorApple, 16);
}

OSNumber* VoodooInputSimulatorDevice::newLocationIDNumber() const {
    return OSNumber::withNumber(0x14400000, 32);
}

OSNumber* VoodooInputSimulatorDevice::newVersionNumber() const {
    return OSNumber::withNumber(0x804, 32);
}
