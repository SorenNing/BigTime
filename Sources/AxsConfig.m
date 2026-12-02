//
//  AxsConfig.m
//  BigTime
//

#import "AxsConfig.h"
#import "AxsSupport.h"

@implementation AxsConfig

/// +[AxsConfig shared] @ 0xa4ec - dispatch_once singleton.
+ (instancetype)shared {
    static AxsConfig *instance = nil;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        instance = [[self alloc] init];
    });
    return instance;
}

/// -[AxsConfig isEnabled] @ 0xa580
- (BOOL)isEnabled {
    return AxsGetBool(kAxsKeyEnabled, NO);
}

/// -[AxsConfig clockEnabled] @ 0xa590
- (BOOL)clockEnabled {
    if (![self isEnabled]) {
        return NO;
    }
    return AxsGetBool(kAxsKeyClockEnabled, YES);
}

/// -[AxsConfig registerDefaults] @ 0xa5d0
- (void)registerDefaults {
    NSDictionary *values = AxsDefaultValues();
    AxsApplyDefaultsIfNeeded(values);
}

@end
