//
//  AxsClockManager.m
//  BigTime
//

#import "AxsClockManager.h"
#import "AxsClockGlassView.h"
#import "AxsConfig.h"
#import "AxsSupport.h"

static const void *kAxsClockViewKey = &kAxsClockViewKey;
static const void *kAxsHiddenByUsKey = &kAxsHiddenByUsKey;

@implementation AxsClockManager {
    NSHashTable *_trackedViews;
}

+ (instancetype)shared {
    static AxsClockManager *instance = nil;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        instance = [[self alloc] init];
    });
    return instance;
}

- (instancetype)init {
    self = [super init];
    if (self) {
        _trackedViews = [NSHashTable weakObjectsHashTable];
    }
    return self;
}

- (void)start {
    [AxsSharedConfig() performSelector:@selector(registerDefaults)];
}

- (void)stop {
    [_trackedViews removeAllObjects];
}

#pragma mark - Classification  (0x122f8 / 0x128d4)

/// A label is eligible when it carries clock text and lives inside a lock screen view.
- (BOOL)shouldHandleView:(UIView *)view {
    if (!view) return NO;
    if (![view isKindOfClass:[UILabel class]]) return NO;
    if ([view isHidden]) return NO;
    if ([view isDescendantOfView:view.window] == NO && view.window == nil) {
        // Allow labels before they are attached; they will be revisited on
        // didMoveToWindow.
    }
    return YES;
}

- (BOOL)isLockScreenContext {
    if (!AxsIsOperatingSystemAtLeast(16.0)) {
        return NO;
    }
    return AxsGetBool(@"BigTime.Clock.VariableFont.Enabled", YES);
}

#pragma mark - Attach / update

- (AxsClockGlassView *)clockViewForView:(UIView *)view {
    return objc_getAssociatedObject(view, kAxsClockViewKey);
}

/// 0x19080 - the main entry every hook funnels into.
- (void)updateView:(UIView *)view {
    if (![self shouldHandleView:view]) {
        return;
    }
    if ([self isLockScreenContext] &&
        AxsGetBool(@"BigTime.Clock.HideStockTime", YES)) {
        [self hideStockLabelIfNeeded:view];
    }

    AxsClockGlassView *glass = [self clockViewForView:view];
    if (!glass) {
        glass = [[AxsClockGlassView alloc] initWithFrame:[view bounds]];
        [glass setClockHost:view];
        [glass setSourceLabel:(UILabel *)view];
        objc_setAssociatedObject(view, kAxsClockViewKey, glass,
                                 OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        [_trackedViews addObject:view];
        [view addSubview:glass];
        [view setNeedsLayout];
    }
    [glass setSourceLabel:(UILabel *)view];
    [glass setClockHost:view];
    [glass syncFromSourceLabel:(UILabel *)view];
    [glass setNeedsLayout];
}

/// 0x1900c - lighter path used by didMoveToSuperview hooks.
- (void)refreshView:(UIView *)view {
    if (![self shouldHandleView:view]) {
        return;
    }
    AxsClockGlassView *glass = [self clockViewForView:view];
    if (!glass) {
        [self updateView:view];
        return;
    }
    [glass syncFromSourceLabel:(UILabel *)view];
}

/// 0x1c164 - setters call this; it re-syncs the attached glass view.
- (void)markDirty:(UIView *)view {
    AxsClockGlassView *glass = [self clockViewForView:view];
    if (!glass) {
        return;
    }
    [glass setNeedsLayout];
    [glass syncFromSourceLabel:(UILabel *)view];
}

#pragma mark - Stock label hiding  (0x1be84)

- (void)hideStockLabelIfNeeded:(UIView *)view {
    if (![NSThread isMainThread]) {
        AxsRunOnMain(^{
            [self hideStockLabelIfNeeded:view];
        });
        return;
    }
    if (!view) {
        return;
    }
    AxsClockGlassView *glass = [self clockViewForView:view];
    if (!glass) {
        return;
    }
    BOOL hide = AxsGetBool(@"BigTime.Clock.Enabled", YES);
    if (hide) {
        if (!objc_getAssociatedObject(view, kAxsHiddenByUsKey)) {
            objc_setAssociatedObject(view, kAxsHiddenByUsKey, @YES,
                                     OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        }
        [CATransaction begin];
        [CATransaction setDisableActions:YES];
        [view setAlpha:0.0];
        [CATransaction commit];
    } else {
        if (objc_getAssociatedObject(view, kAxsHiddenByUsKey)) {
            objc_setAssociatedObject(view, kAxsHiddenByUsKey, nil,
                                     OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            [view setAlpha:1.0];
        }
    }
}

@end
