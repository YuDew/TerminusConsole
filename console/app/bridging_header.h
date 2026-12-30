#import <Foundation/Foundation.h>

// UI phases reported to SwiftUI. Keep in sync with content_view.swift.
typedef NS_ENUM(NSInteger, DemoPhase) {
    DemoPhaseIdle = 0,
    DemoPhaseKASLR = 1,
    DemoPhaseExploit = 2,
    DemoPhaseFind = 3,
    DemoPhaseRemoteCall = 4,   // remotecall'ing... (1/3)
    DemoPhaseDone = 5,
    DemoPhaseFailed = 6,
    DemoPhaseRemoteCall2 = 7,  // remotecall'ing... (2/3)
    DemoPhaseRemoteCall3 = 8,  // remotecall'ing... (3/3)
};

typedef NS_ENUM(NSInteger, DemoModule) {
    DemoModuleOverlay = 0,
    DemoModuleQuickBall,
    DemoModuleLiveWidget,
    DemoModuleRealtime,
    DemoModuleDecoration,
    DemoModuleKernel,
    DemoModuleBeautify,
    DemoModuleDesktopSuite = 8,
};

/// Runs KASLR + the kernel exploit (via the KRW engine) and then the RemoteCall
/// overlay demo.  Executes on a background queue; the block is called on that
/// queue and must hop to the main queue itself.
void RemoteCallRun(void (^phase)(DemoPhase phase));

/// Runs one of the RemoteCall-backed plug-in modules.  module is a DemoModule
/// value; option/accent are module-specific; text/fontName are used by the
/// font module.  The caller must reboot before running a second RemoteCall
/// module in the same boot.
void RemoteCallRunModule(NSInteger module, NSInteger option, NSInteger accent,
                         NSString * _Nullable text, NSString * _Nullable fontName,
                         void (^phase)(DemoPhase phase));

/// Read-only kernel helper used by the in-app kernel tools page.
NSDictionary<NSString *, id> * _Nullable DemoKernelStart(void);
NSData * _Nullable DemoKernelReadBytes(uint64_t address, NSUInteger size);
NSString *DemoLastError(void);

/// Live CPU/memory sample for the in-app realtime dashboard.
NSDictionary<NSString *, id> *DemoRealtimeSample(void);

/// Current boot session; used to warn when a RemoteCall already ran this boot.
NSString *DemoBootSessionUUID(void);

/// Live SpringBoard PID resolved from the userspace process list, or -1 when
/// the sandbox denies the lookup.
int32_t RCDuoCurrentSpringBoardPID(void);

/// Diagnostic: try the sandbox-permitted PID query APIs and log the results.
void RCDuoProbePIDAPIs(void);

#import "worse_query.h"
