//
//  Backboardd.xm
//  AxsBigTimeBackboardd
//
//  Entry point for the backboardd side. The renderer is driven from the
//  notification posted by SpringBoard whenever the glyph mask changes.
//

#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>
#import <substrate.h>

extern void AxsBackboarddStart(void);
extern void AxsBackboarddReloadMask(void);
extern void AxsBackboarddTick(void);

static const char *kAxsMaskReload = "com.axs.bigtime.glass/ClockMaskReload";

static void AxsReloadCallback(CFNotificationCenterRef center,
                              void *observer,
                              CFStringRef name,
                              const void *object,
                              CFDictionaryRef userInfo) {
    AxsBackboarddReloadMask();
}

%ctor {
    @autoreleasepool {
        AxsBackboarddStart();
        CFNotificationCenterAddObserver(CFNotificationCenterGetDarwinNotifyCenter(),
                                        NULL,
                                        AxsReloadCallback,
                                        CFSTR("com.axs.bigtime.glass/ClockMaskReload"),
                                        NULL,
                                        CFNotificationSuspensionBehaviorDeliverImmediately);
    }
}
