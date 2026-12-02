//
//  AxsClockManager.h
//  BigTime
//
//  Glue between the hooked system labels and the AxsClockGlassView instances.
//

#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>

@class AxsClockGlassView;

NS_ASSUME_NONNULL_BEGIN

@interface AxsClockManager : NSObject

+ (instancetype)shared;

/// Associates a glass view with a system label, creating one when needed (0x19080).
- (void)updateView:(UIView *)view;
/// Text/style sync only (0x1900c).
- (void)refreshView:(UIView *)view;
/// Called from UILabel setters; marks the label dirty (0x1c164).
- (void)markDirty:(UIView *)view;
/// Hides the stock label when the glass clock is active (0x1be84).
- (void)hideStockLabelIfNeeded:(UIView *)view;
/// YES when this label should be replaced by the glass clock (0x122f8).
- (BOOL)shouldHandleView:(UIView *)view;
/// YES when the current context is the lock screen (0x128d4).
- (BOOL)isLockScreenContext;

/// The glass view currently attached to a label, if any.
- (nullable AxsClockGlassView *)clockViewForView:(UIView *)view;

/// Registers / unregisters global observers.
- (void)start;
- (void)stop;

@end

NS_ASSUME_NONNULL_END
