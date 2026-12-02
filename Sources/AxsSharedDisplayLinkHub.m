//
//  AxsSharedDisplayLinkHub.m
//  BigTime
//

#import "AxsSharedDisplayLinkHub.h"
#import <QuartzCore/QuartzCore.h>
#import <objc/runtime.h>
#import <objc/message.h>

/// Registry of live clock views. The original keeps these in three globals at
/// 0x32708 / 0x32710 / 0x32718 (main link, driver set, subscriber set).
static NSHashTable *gSubscribers = nil;
static CADisplayLink *gDisplayLink = nil;
static AxsSharedDisplayLinkHub *gHub = nil;

@implementation AxsSharedDisplayLinkHub

/// -[AxsSharedDisplayLinkHub tick:] @ 0x8a4c
/// Walks a snapshot of the subscriber table and lets each subscriber advance if
/// its own accumulated interval has elapsed.
- (void)tick:(CADisplayLink *)link {
    NSArray *snapshot = [[gSubscribers allObjects] copy];
    for (NSValue *box in snapshot) {
        id subscriber = [box pointerValue];
        if (!subscriber) {
            continue;
        }
        if (object_getClass(subscriber) != objc_getClass("AxsClockGlassView")) {
            continue;
        }
        if (![subscriber respondsToSelector:NSSelectorFromString(@"tick:")]) {
            continue;
        }
        ((void (*)(id, SEL, id))objc_msgSend)(subscriber, NSSelectorFromString(@"tick:"), link);
    }
}

@end
