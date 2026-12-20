#include <DriverKit/DriverKit.h>
#include <HIDDriverKit/IOUserHIDEventDriver.h>
#include "CFPanel.h"
#include <HIDDriverKit/IOHIDElement.h>
#include <HIDDriverKit/IOHIDDigitizerStructs.h>
#include <HIDDriverKit/IOHIDUsageTables.h>
#include "Contacts.hpp"
struct CFPanel_IVars {
    Contacts fingers;
    unsigned reports, other, touch, length, invalid[6], empty, frames, calls, errors, lastError, peak, released;
    void publish(CFPanel *service) {
        auto props=OSDictionary::withCapacity(18);
        if(!props) return;
        auto put=[&](const char *name, unsigned value) {
            auto number=OSNumber::withNumber(value,32);
            if(number) { props->setObject(name,number); number->release(); }
        };
        put("CF7Reports",reports); put("CF7Other",other); put("CF7Touch",touch);
        put("CF7Length",length); put("CF7Empty",empty); put("CF7Frames",frames);
        put("CF7Short",invalid[0]); put("CF7Prefix",invalid[1]); put("CF7Count",invalid[2]);
        put("CF7ID",invalid[3]); put("CF7Duplicate",invalid[4]); put("CF7Range",invalid[5]);
        put("CF7Calls",calls); put("CF7Errors",errors); put("CF7LastError",lastError);
        put("CF7Peak",peak); put("CF7Released",released);
        auto rc=service->SetProperties(props);
        if(rc) IOLog("CFPanel8 diagnostic update %x",rc);
        props->release();
    }
};
// Keep the physical pen-first interface match in Info.plist. This event
// service handles report 13 and exposes the screen and its finger contacts.
static bool describeTouchscreen(OSDictionary *props) {
    auto page = OSNumber::withNumber(kHIDPage_Digitizer, 32);
    auto screen = OSNumber::withNumber(kHIDUsage_Dig_TouchScreen, 32);
    auto finger = OSNumber::withNumber(kHIDUsage_Dig_Finger, 32);
    auto pairs = OSArray::withCapacity(2);
    auto add = [&](OSNumber *usage) {
        auto pair = OSDictionary::withCapacity(2);
        bool ok = pair && pair->setObject("DeviceUsagePage", page)
            && pair->setObject("DeviceUsage", usage) && pairs->setObject(pair);
        OSSafeReleaseNULL(pair);
        return ok;
    };
    bool ok = page && screen && finger && pairs && add(screen) && add(finger)
        && props->setObject("PrimaryUsagePage", page)
        && props->setObject("PrimaryUsage", screen)
        && props->setObject("DeviceUsagePairs", pairs);
    OSSafeReleaseNULL(pairs);
    OSSafeReleaseNULL(finger);
    OSSafeReleaseNULL(screen);
    OSSafeReleaseNULL(page);
    return ok;
}

bool CFPanel::handleStart(IOService *provider) {
    if (!IOUserHIDEventDriver::handleStart(provider)) return false;
    auto props = OSDictionary::withCapacity(5);
    auto uuid = OSString::withCString("00000000-0000-0000-0000-000000000000");
    bool ok = props && props->setObject("RegisterService", kOSBooleanTrue) && uuid && props->setObject("displayUUID", uuid)
        && describeTouchscreen(props) && SetProperties(props, SUPERDISPATCH) == kIOReturnSuccess;
    OSSafeReleaseNULL(uuid);
    OSSafeReleaseNULL(props);
    return ok;
}

kern_return_t IMPL(CFPanel, Start) {
    auto result = Start(provider, SUPERDISPATCH);
    if (result != kIOReturnSuccess) return result;
    RegisterService(); ivars->publish(this); return kIOReturnSuccess;
}


bool CFPanel::init() {
    if (!IOUserHIDEventDriver::init()) return false;
    ivars=IONewZero(CFPanel_IVars,1);
    return ivars!=nullptr;
}
void CFPanel::free() {
    if(ivars) IODelete(ivars,CFPanel_IVars,1);
    IOUserHIDEventDriver::free();
}
bool CFPanel::parseDigitizerElement(IOHIDElement *element) {
    return element->getReportID()!=6 && IOUserHIDEventDriver::parseDigitizerElement(element);
}
void CFPanel::handleReport(uint64_t timestamp,uint8_t *report,uint32_t reportLength,IOHIDReportType type,uint32_t reportID) {
    auto &s=*ivars;
    ++s.reports;
    if(reportID!=13) {
        if(++s.other==1 || s.other%64==0) s.publish(this);
        IOUserHIDEventDriver::handleReport(timestamp,report,reportLength,type,reportID);
        return;
    }
    ++s.touch;
    s.length=reportLength;
    IOHIDDigitizerTouchData data[16]{};
    int count=s.fingers.decode(report,reportLength,data);
    bool sample=s.touch<=3 || s.touch%32==0;
    if(count<0) {
        if(++s.invalid[-count-1]==1 || sample) s.publish(this);
        return;
    }
    if(!count) {
        if(++s.empty==1 || sample) s.publish(this);
        return;
    }
    unsigned active=0;
    for(int i=0;i<count;i++) active+=data[i].touch;
    if(active>s.peak){s.peak=active;sample=true;}
    if(!active){++s.released;sample=true;}
    if(++s.frames==1) s.publish(this);
    auto rc=dispatchDigitizerTouchEvent(timestamp,data,count);
    ++s.calls;
    if(rc){s.lastError=rc;if(++s.errors==1)sample=true;}
    if(sample || s.calls==1) s.publish(this);
}
