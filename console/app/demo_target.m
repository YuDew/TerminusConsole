#import "demo_target.h"

#import <sys/sysctl.h>

static NSString *SystemValue(const char *name)
{
    size_t size = 0;
    if (sysctlbyname(name, NULL, &size, NULL, 0) != 0 || size < 2) {
        return @"";
    }

    NSMutableData *data = [NSMutableData dataWithLength:size];
    if (sysctlbyname(name, data.mutableBytes, &size, NULL, 0) != 0) {
        return @"";
    }
    return [NSString stringWithUTF8String:data.bytes] ?: @"";
}

RCDemoTarget RCDemoCurrentTarget(NSString **machineOut, NSString **buildOut)
{
    NSString *machine = SystemValue("hw.machine");
    NSString *build = SystemValue("kern.osversion");
    if (machineOut) *machineOut = machine;
    if (buildOut) *buildOut = build;

    if ([machine isEqualToString:@"iPhone12,1"] &&
        [build isEqualToString:@"24B119"]) {
        return RCDemoTargetLegacy24B119;
    }
    if ([machine isEqualToString:@"iPhone12,8"] &&
        [build isEqualToString:@"24B156"]) {
        return RCDemoTargetLegacy24B156;
    }
    if ([machine isEqualToString:@"iPhone19,4"] &&
        ([build isEqualToString:@"24A94425"] ||
         [build isEqualToString:@"24A94232"])) {
        // 24A94232 is the factory-preinstalled 27.1 build; its XNU kernel
        // matches the 24A94425 day-one update (same xnu-13432.2.10~176).
        return RCDemoTargetDuo24A94425;
    }
    if ([machine isEqualToString:@"iPhone19,2"] &&
        [build isEqualToString:@"24A446"]) {
        return RCDemoTargetX1Phone24A446;
    }
    if ([machine isEqualToString:@"iPhone17,1"] &&
        [build isEqualToString:@"24A437"]) {
        return RCDemoTargetX1Phone24A437;
    }
    if ([machine isEqualToString:@"iPhone18,1"] &&
        [build isEqualToString:@"24A446"]) {
        return RCDemoTargetX1Phone24A446;
    }
    if ([machine isEqualToString:@"iPhone19,4"] &&
        [build isEqualToString:@"24B91034"]) {
        return RCDemoTargetDuo24B91034;
    }
    if (([machine isEqualToString:@"iPhone16,1"] ||
         [machine isEqualToString:@"iPhone16,2"]) &&
        [build isEqualToString:@"24A446"]) {
        return RCDemoTargetX1Phone24A446;
    }
    if ([machine isEqualToString:@"iPhone17,5"] &&
        [build isEqualToString:@"24A446"]) {
        return RCDemoTargetX1Phone24A446;
    }
    if ([machine isEqualToString:@"iPhone18,2"] &&
        [build isEqualToString:@"24A446"]) {
        return RCDemoTargetX1Phone24A446;
    }
    if ([machine isEqualToString:@"iPhone17,3"] &&
        [build isEqualToString:@"24A446"]) {
        return RCDemoTargetX1Phone24A446;
    }
    if ([machine isEqualToString:@"iPhone19,3"] &&
        [build isEqualToString:@"24A446"]) {
        return RCDemoTargetX1PhoneProMax24A446;
    }
    if ([machine isEqualToString:@"iPhone18,1"] &&
        [build isEqualToString:@"24B156"]) {
        return RCDemoTargetDuo24B156H18;
    }
    if ([machine isEqualToString:@"iPhone18,3"] &&
        [build isEqualToString:@"24B156"]) {
        return RCDemoTargetDuo24B156H18_3;
    }
    if ([machine isEqualToString:@"iPhone14,2"] &&
        [build isEqualToString:@"24A446"]) {
        /* Old 39-bit VA layout, same A15/H11 ANE geometry as iPhone14,3. */
        return RCDemoTargetX1Phone24A446;
    }
    return RCDemoTargetUnsupported;
}

/* Runtime-resolved RemoteCall offset overrides, installed by the Duo
 * RemoteCall milestone when the exact-build table needs a probe. */
uint64_t TerminusResolvedAllproc;
uint64_t TerminusResolvedPidHashDescriptor;
uint64_t TerminusResolvedPlatformTaskPolicy;
uint32_t TerminusResolvedProcTaskOffset;
uint32_t TerminusResolvedThreadTROOffset;
uint32_t TerminusResolvedThreadROTaskOffset;
