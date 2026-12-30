#include <IOKit/IOKitLib.h>
#include <CoreFoundation/CoreFoundation.h>
#include <string.h>
#include <stdio.h>
extern void*MTLCreateSystemDefaultDevice(void);extern void*MTLCopyAllDevices(void);
static void*d1(void){puts("MTLCreate");return MTLCreateSystemDefaultDevice();} static void*d2(void){puts("MTLCopyAll");return MTLCopyAllDevices();}
static CFMutableDictionaryRef m(const char*n){ printf("match %s\n",n); return IOServiceMatching(!strcmp(n,"IOGraphicsAccelerator2")?"IOResources":n); }
static CFTypeRef val(CFStringRef k){ char t[99]="";CFStringGetCString(k,t,99,kCFStringEncodingUTF8);printf("prop %s\n",t); uint32_t v; if(CFEqual(k,CFSTR("vendor-id")))v=0x8086; else if(CFEqual(k,CFSTR("device-id")))v=0x9a49; else if(CFEqual(k,CFSTR("class-code")))v=0x30000; else return 0; return CFDataCreate(0,(void*)&v,4); }
static CFTypeRef a(io_registry_entry_t e,CFStringRef k,CFAllocatorRef l,IOOptionBits o){ CFTypeRef v=val(k); return v?v:IORegistryEntryCreateCFProperty(e,k,l,o); }
static CFTypeRef b(io_registry_entry_t e,const io_name_t p,CFStringRef k,CFAllocatorRef l,IOOptionBits o){ CFTypeRef v=val(k); return v?v:IORegistryEntrySearchCFProperty(e,p,k,l,o); }
#define X(n,o) __attribute__((used,section("__DATA,__interpose"))) static struct{const void*x,*y;} i_##n={(void*)n,(void*)o};
X(m,IOServiceMatching) X(a,IORegistryEntryCreateCFProperty) X(b,IORegistryEntrySearchCFProperty)
X(d1,MTLCreateSystemDefaultDevice) X(d2,MTLCopyAllDevices)
