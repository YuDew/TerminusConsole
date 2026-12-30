#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

typedef NS_ENUM(NSUInteger, RCDemoTarget) {
    RCDemoTargetUnsupported,
    RCDemoTargetLegacy24B156,
    RCDemoTargetLegacy24B119,
    RCDemoTargetDuo24A94425,
    RCDemoTargetX1Phone24A446,
    RCDemoTargetDuo24B91034,
    RCDemoTargetX1PhoneProMax24A446,
    RCDemoTargetDuo24B156H18,
    RCDemoTargetDuo24B156H18_3,
    RCDemoTargetX1Phone24A437,
};

FOUNDATION_EXPORT RCDemoTarget RCDemoCurrentTarget(
    NSString * _Nullable * _Nullable machine,
    NSString * _Nullable * _Nullable build);

NS_ASSUME_NONNULL_END
