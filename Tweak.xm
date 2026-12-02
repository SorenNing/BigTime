//
//  Tweak.xm
//  BigTime
//
//  Hooks the system clock labels and feeds them into AxsClockManager.
//  Every entry below corresponds to an MSHookMessageEx call site in
//  the original constructors (0x20ab8 / 0x21428 / 0x21700).
//

#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>
#import <substrate.h>
#import "AxsClockManager.h"
#import "AxsClockGlassView.h"
#import "AxsConfig.h"
#import "AxsSupport.h"

static AxsClockManager *gManager;

static void AxsApply(AxsClockManager *m, UIView *view, int action) {
    switch (action) {
        case 0: [m updateView:view]; break;
        case 1: [m refreshView:view]; break;
        case 2: [m markDirty:view]; break;
        case 3: [m hideStockLabelIfNeeded:view]; break;
        case 4: break; // appear/disappear: geometry only
    }
}

// CSProminentTimeView -didMoveToWindow
static void (*orig_CSProminentTimeView_didMoveToWindow)(id, SEL);
static void repl_CSProminentTimeView_didMoveToWindow(id self, SEL _cmd) {
    if (orig_CSProminentTimeView_didMoveToWindow) orig_CSProminentTimeView_didMoveToWindow(self, _cmd);
    [[AxsClockManager shared] updateView:(UIView *)self];
}

// CSProminentTimeView -layoutSubviews
static void (*orig_CSProminentTimeView_layoutSubviews)(id, SEL);
static void repl_CSProminentTimeView_layoutSubviews(id self, SEL _cmd) {
    if (orig_CSProminentTimeView_layoutSubviews) orig_CSProminentTimeView_layoutSubviews(self, _cmd);
    [[AxsClockManager shared] updateView:(UIView *)self];
}

// SBFLockScreenDateView -didMoveToWindow
static void (*orig_SBFLockScreenDateView_didMoveToWindow)(id, SEL);
static void repl_SBFLockScreenDateView_didMoveToWindow(id self, SEL _cmd) {
    if (orig_SBFLockScreenDateView_didMoveToWindow) orig_SBFLockScreenDateView_didMoveToWindow(self, _cmd);
    [[AxsClockManager shared] updateView:(UIView *)self];
}

// SBFLockScreenDateView -layoutSubviews
static void (*orig_SBFLockScreenDateView_layoutSubviews)(id, SEL);
static void repl_SBFLockScreenDateView_layoutSubviews(id self, SEL _cmd) {
    if (orig_SBFLockScreenDateView_layoutSubviews) orig_SBFLockScreenDateView_layoutSubviews(self, _cmd);
    [[AxsClockManager shared] updateView:(UIView *)self];
}

// SBFLockScreenDateSubtitleDateView -didMoveToWindow
static void (*orig_SBFLockScreenDateSubtitleDateView_didMoveToWindow)(id, SEL);
static void repl_SBFLockScreenDateSubtitleDateView_didMoveToWindow(id self, SEL _cmd) {
    if (orig_SBFLockScreenDateSubtitleDateView_didMoveToWindow) orig_SBFLockScreenDateSubtitleDateView_didMoveToWindow(self, _cmd);
    [[AxsClockManager shared] refreshView:(UIView *)self];
}

// SBFLockScreenDateSubtitleDateView -layoutSubviews
static void (*orig_SBFLockScreenDateSubtitleDateView_layoutSubviews)(id, SEL);
static void repl_SBFLockScreenDateSubtitleDateView_layoutSubviews(id self, SEL _cmd) {
    if (orig_SBFLockScreenDateSubtitleDateView_layoutSubviews) orig_SBFLockScreenDateSubtitleDateView_layoutSubviews(self, _cmd);
    [[AxsClockManager shared] refreshView:(UIView *)self];
}

// CSProminentSubtitleDateView -setFrame:
static void (*orig_CSProminentSubtitleDateView_setFrame_)(id, SEL, CGRect);
static void repl_CSProminentSubtitleDateView_setFrame_(id self, SEL _cmd, CGRect frame) {
    if (orig_CSProminentSubtitleDateView_setFrame_) orig_CSProminentSubtitleDateView_setFrame_(self, _cmd, frame);
    [[AxsClockManager shared] updateView:(UIView *)self];
}

// NCNotificationListView -setFrame:
static void (*orig_NCNotificationListView_setFrame_)(id, SEL, CGRect);
static void repl_NCNotificationListView_setFrame_(id self, SEL _cmd, CGRect frame) {
    if (orig_NCNotificationListView_setFrame_) orig_NCNotificationListView_setFrame_(self, _cmd, frame);
    [[AxsClockManager shared] refreshView:(UIView *)self];
}

// NCNotificationListView -didMoveToWindow
static void (*orig_NCNotificationListView_didMoveToWindow)(id, SEL);
static void repl_NCNotificationListView_didMoveToWindow(id self, SEL _cmd) {
    if (orig_NCNotificationListView_didMoveToWindow) orig_NCNotificationListView_didMoveToWindow(self, _cmd);
    [[AxsClockManager shared] refreshView:(UIView *)self];
}

// NCNotificationListView -layoutSubviews
static void (*orig_NCNotificationListView_layoutSubviews)(id, SEL);
static void repl_NCNotificationListView_layoutSubviews(id self, SEL _cmd) {
    if (orig_NCNotificationListView_layoutSubviews) orig_NCNotificationListView_layoutSubviews(self, _cmd);
    [[AxsClockManager shared] refreshView:(UIView *)self];
}

// NCNotificationStructuredListViewController -viewWillLayoutSubviews
static void (*orig_NCNotificationStructuredListViewController_viewWillLayoutSubviews)(id, SEL);
static void repl_NCNotificationStructuredListViewController_viewWillLayoutSubviews(id self, SEL _cmd) {
    if (orig_NCNotificationStructuredListViewController_viewWillLayoutSubviews) orig_NCNotificationStructuredListViewController_viewWillLayoutSubviews(self, _cmd);
    [[AxsClockManager shared] refreshView:(UIView *)self];
}

// NCNotificationStructuredListViewController -viewDidLayoutSubviews
static void (*orig_NCNotificationStructuredListViewController_viewDidLayoutSubviews)(id, SEL);
static void repl_NCNotificationStructuredListViewController_viewDidLayoutSubviews(id self, SEL _cmd) {
    if (orig_NCNotificationStructuredListViewController_viewDidLayoutSubviews) orig_NCNotificationStructuredListViewController_viewDidLayoutSubviews(self, _cmd);
    [[AxsClockManager shared] refreshView:(UIView *)self];
}

// UILabel -setText:
static void (*orig_UILabel_setText_)(id, SEL, id);
static void repl_UILabel_setText_(id self, SEL _cmd, id text) {
    if (orig_UILabel_setText_) orig_UILabel_setText_(self, _cmd, text);
    [[AxsClockManager shared] markDirty:(UIView *)self];
}

// UILabel -setFont:
static void (*orig_UILabel_setFont_)(id, SEL, id);
static void repl_UILabel_setFont_(id self, SEL _cmd, id font) {
    if (orig_UILabel_setFont_) orig_UILabel_setFont_(self, _cmd, font);
    [[AxsClockManager shared] markDirty:(UIView *)self];
}

// CSCoverSheetViewController -viewWillAppear:
static void (*orig_CSCoverSheetViewController_viewWillAppear_)(id, SEL, BOOL);
static void repl_CSCoverSheetViewController_viewWillAppear_(id self, SEL _cmd, BOOL animated) {
    if (orig_CSCoverSheetViewController_viewWillAppear_) orig_CSCoverSheetViewController_viewWillAppear_(self, _cmd, animated);
    [[AxsClockManager shared] refreshView:(UIView *)self];
}

// CSCoverSheetViewController -viewDidAppear:
static void (*orig_CSCoverSheetViewController_viewDidAppear_)(id, SEL, BOOL);
static void repl_CSCoverSheetViewController_viewDidAppear_(id self, SEL _cmd, BOOL animated) {
    if (orig_CSCoverSheetViewController_viewDidAppear_) orig_CSCoverSheetViewController_viewDidAppear_(self, _cmd, animated);
    [[AxsClockManager shared] refreshView:(UIView *)self];
}

// CSCoverSheetViewController -viewDidDisappear:
static void (*orig_CSCoverSheetViewController_viewDidDisappear_)(id, SEL, BOOL);
static void repl_CSCoverSheetViewController_viewDidDisappear_(id self, SEL _cmd, BOOL animated) {
    if (orig_CSCoverSheetViewController_viewDidDisappear_) orig_CSCoverSheetViewController_viewDidDisappear_(self, _cmd, animated);
    [[AxsClockManager shared] refreshView:(UIView *)self];
}

// UILabel -didMoveToSuperview
static void (*orig_UILabel_didMoveToSuperview)(id, SEL);
static void repl_UILabel_didMoveToSuperview(id self, SEL _cmd) {
    if (orig_UILabel_didMoveToSuperview) orig_UILabel_didMoveToSuperview(self, _cmd);
    [[AxsClockManager shared] refreshView:(UIView *)self];
}

// UILabel -layoutSubviews
static void (*orig_UILabel_layoutSubviews)(id, SEL);
static void repl_UILabel_layoutSubviews(id self, SEL _cmd) {
    if (orig_UILabel_layoutSubviews) orig_UILabel_layoutSubviews(self, _cmd);
    [[AxsClockManager shared] updateView:(UIView *)self];
}

// UILabel -didMoveToWindow
static void (*orig_UILabel_didMoveToWindow)(id, SEL);
static void repl_UILabel_didMoveToWindow(id self, SEL _cmd) {
    if (orig_UILabel_didMoveToWindow) orig_UILabel_didMoveToWindow(self, _cmd);
    [[AxsClockManager shared] updateView:(UIView *)self];
}

// UILabel -setAttributedText:
static void (*orig_UILabel_setAttributedText_)(id, SEL, id);
static void repl_UILabel_setAttributedText_(id self, SEL _cmd, id text) {
    if (orig_UILabel_setAttributedText_) orig_UILabel_setAttributedText_(self, _cmd, text);
    [[AxsClockManager shared] markDirty:(UIView *)self];
}

// UILabel -setAlpha:
static void (*orig_UILabel_setAlpha_)(id, SEL, double);
static void repl_UILabel_setAlpha_(id self, SEL _cmd, double alpha) {
    if (orig_UILabel_setAlpha_) orig_UILabel_setAlpha_(self, _cmd, alpha);
    [[AxsClockManager shared] markDirty:(UIView *)self];
}

// UILabel -setHidden:
static void (*orig_UILabel_setHidden_)(id, SEL, BOOL);
static void repl_UILabel_setHidden_(id self, SEL _cmd, BOOL hidden) {
    if (orig_UILabel_setHidden_) orig_UILabel_setHidden_(self, _cmd, hidden);
    [[AxsClockManager shared] markDirty:(UIView *)self];
}

// UILabel -drawTextInRect:
static void (*orig_UILabel_drawTextInRect_)(id, SEL, CGRect);
static void repl_UILabel_drawTextInRect_(id self, SEL _cmd, CGRect rect) {
    if (orig_UILabel_drawTextInRect_) orig_UILabel_drawTextInRect_(self, _cmd, rect);
    // Drawing hooks let the glass clock own the glyph rendering.
}

// UILabel -drawLayer:inContext:
static void (*orig_UILabel_drawLayer_inContext_)(id, SEL, id, CGContextRef);
static void repl_UILabel_drawLayer_inContext_(id self, SEL _cmd, id layer, CGContextRef ctx) {
    if (orig_UILabel_drawLayer_inContext_) orig_UILabel_drawLayer_inContext_(self, _cmd, layer, ctx);
    // Drawing hooks let the glass clock own the glyph rendering.
}

// _UIAnimatingLabel -didMoveToSuperview
static void (*orig__UIAnimatingLabel_didMoveToSuperview)(id, SEL);
static void repl__UIAnimatingLabel_didMoveToSuperview(id self, SEL _cmd) {
    if (orig__UIAnimatingLabel_didMoveToSuperview) orig__UIAnimatingLabel_didMoveToSuperview(self, _cmd);
    [[AxsClockManager shared] refreshView:(UIView *)self];
}

// _UIAnimatingLabel -setAlpha:
static void (*orig__UIAnimatingLabel_setAlpha_)(id, SEL, double);
static void repl__UIAnimatingLabel_setAlpha_(id self, SEL _cmd, double alpha) {
    if (orig__UIAnimatingLabel_setAlpha_) orig__UIAnimatingLabel_setAlpha_(self, _cmd, alpha);
    [[AxsClockManager shared] markDirty:(UIView *)self];
}

// _UIAnimatingLabel -setHidden:
static void (*orig__UIAnimatingLabel_setHidden_)(id, SEL, BOOL);
static void repl__UIAnimatingLabel_setHidden_(id self, SEL _cmd, BOOL hidden) {
    if (orig__UIAnimatingLabel_setHidden_) orig__UIAnimatingLabel_setHidden_(self, _cmd, hidden);
    [[AxsClockManager shared] markDirty:(UIView *)self];
}

// _UIAnimatingLabel -layoutSubviews
static void (*orig__UIAnimatingLabel_layoutSubviews)(id, SEL);
static void repl__UIAnimatingLabel_layoutSubviews(id self, SEL _cmd) {
    if (orig__UIAnimatingLabel_layoutSubviews) orig__UIAnimatingLabel_layoutSubviews(self, _cmd);
    [[AxsClockManager shared] updateView:(UIView *)self];
}

// _UIAnimatingLabel -didMoveToWindow
static void (*orig__UIAnimatingLabel_didMoveToWindow)(id, SEL);
static void repl__UIAnimatingLabel_didMoveToWindow(id self, SEL _cmd) {
    if (orig__UIAnimatingLabel_didMoveToWindow) orig__UIAnimatingLabel_didMoveToWindow(self, _cmd);
    [[AxsClockManager shared] updateView:(UIView *)self];
}

// _UIAnimatingLabel -setText:
static void (*orig__UIAnimatingLabel_setText_)(id, SEL, id);
static void repl__UIAnimatingLabel_setText_(id self, SEL _cmd, id text) {
    if (orig__UIAnimatingLabel_setText_) orig__UIAnimatingLabel_setText_(self, _cmd, text);
    [[AxsClockManager shared] markDirty:(UIView *)self];
}

// _UIAnimatingLabel -setAttributedText:
static void (*orig__UIAnimatingLabel_setAttributedText_)(id, SEL, id);
static void repl__UIAnimatingLabel_setAttributedText_(id self, SEL _cmd, id text) {
    if (orig__UIAnimatingLabel_setAttributedText_) orig__UIAnimatingLabel_setAttributedText_(self, _cmd, text);
    [[AxsClockManager shared] markDirty:(UIView *)self];
}

// _UIAnimatingLabel -setFont:
static void (*orig__UIAnimatingLabel_setFont_)(id, SEL, id);
static void repl__UIAnimatingLabel_setFont_(id self, SEL _cmd, id font) {
    if (orig__UIAnimatingLabel_setFont_) orig__UIAnimatingLabel_setFont_(self, _cmd, font);
    [[AxsClockManager shared] markDirty:(UIView *)self];
}

// _UIAnimatingLabel -drawTextInRect:
static void (*orig__UIAnimatingLabel_drawTextInRect_)(id, SEL, CGRect);
static void repl__UIAnimatingLabel_drawTextInRect_(id self, SEL _cmd, CGRect rect) {
    if (orig__UIAnimatingLabel_drawTextInRect_) orig__UIAnimatingLabel_drawTextInRect_(self, _cmd, rect);
    // Drawing hooks let the glass clock own the glyph rendering.
}

// _UIAnimatingLabel -drawLayer:inContext:
static void (*orig__UIAnimatingLabel_drawLayer_inContext_)(id, SEL, id, CGContextRef);
static void repl__UIAnimatingLabel_drawLayer_inContext_(id self, SEL _cmd, id layer, CGContextRef ctx) {
    if (orig__UIAnimatingLabel_drawLayer_inContext_) orig__UIAnimatingLabel_drawLayer_inContext_(self, _cmd, layer, ctx);
    // Drawing hooks let the glass clock own the glyph rendering.
}

// CSProminentSubtitleDateView -layoutSubviews
static void (*orig_CSProminentSubtitleDateView_layoutSubviews)(id, SEL);
static void repl_CSProminentSubtitleDateView_layoutSubviews(id self, SEL _cmd) {
    if (orig_CSProminentSubtitleDateView_layoutSubviews) orig_CSProminentSubtitleDateView_layoutSubviews(self, _cmd);
    [[AxsClockManager shared] updateView:(UIView *)self];
}

%ctor {
    gManager = [AxsClockManager shared];
    [gManager start];

    {
        Class cls = objc_getClass("CSProminentTimeView");
        if (cls) {
            MSHookMessageEx(cls, @selector(didMoveToWindow),
                           (IMP)&repl_CSProminentTimeView_didMoveToWindow,
                           (IMP *)&orig_CSProminentTimeView_didMoveToWindow);
        }
    }
    {
        Class cls = objc_getClass("CSProminentTimeView");
        if (cls) {
            MSHookMessageEx(cls, @selector(layoutSubviews),
                           (IMP)&repl_CSProminentTimeView_layoutSubviews,
                           (IMP *)&orig_CSProminentTimeView_layoutSubviews);
        }
    }
    {
        Class cls = objc_getClass("SBFLockScreenDateView");
        if (cls) {
            MSHookMessageEx(cls, @selector(didMoveToWindow),
                           (IMP)&repl_SBFLockScreenDateView_didMoveToWindow,
                           (IMP *)&orig_SBFLockScreenDateView_didMoveToWindow);
        }
    }
    {
        Class cls = objc_getClass("SBFLockScreenDateView");
        if (cls) {
            MSHookMessageEx(cls, @selector(layoutSubviews),
                           (IMP)&repl_SBFLockScreenDateView_layoutSubviews,
                           (IMP *)&orig_SBFLockScreenDateView_layoutSubviews);
        }
    }
    {
        Class cls = objc_getClass("SBFLockScreenDateSubtitleDateView");
        if (cls) {
            MSHookMessageEx(cls, @selector(didMoveToWindow),
                           (IMP)&repl_SBFLockScreenDateSubtitleDateView_didMoveToWindow,
                           (IMP *)&orig_SBFLockScreenDateSubtitleDateView_didMoveToWindow);
        }
    }
    {
        Class cls = objc_getClass("SBFLockScreenDateSubtitleDateView");
        if (cls) {
            MSHookMessageEx(cls, @selector(layoutSubviews),
                           (IMP)&repl_SBFLockScreenDateSubtitleDateView_layoutSubviews,
                           (IMP *)&orig_SBFLockScreenDateSubtitleDateView_layoutSubviews);
        }
    }
    {
        Class cls = objc_getClass("CSProminentSubtitleDateView");
        if (cls) {
            MSHookMessageEx(cls, @selector(setFrame:),
                           (IMP)&repl_CSProminentSubtitleDateView_setFrame_,
                           (IMP *)&orig_CSProminentSubtitleDateView_setFrame_);
        }
    }
    {
        Class cls = objc_getClass("NCNotificationListView");
        if (cls) {
            MSHookMessageEx(cls, @selector(setFrame:),
                           (IMP)&repl_NCNotificationListView_setFrame_,
                           (IMP *)&orig_NCNotificationListView_setFrame_);
        }
    }
    {
        Class cls = objc_getClass("NCNotificationListView");
        if (cls) {
            MSHookMessageEx(cls, @selector(didMoveToWindow),
                           (IMP)&repl_NCNotificationListView_didMoveToWindow,
                           (IMP *)&orig_NCNotificationListView_didMoveToWindow);
        }
    }
    {
        Class cls = objc_getClass("NCNotificationListView");
        if (cls) {
            MSHookMessageEx(cls, @selector(layoutSubviews),
                           (IMP)&repl_NCNotificationListView_layoutSubviews,
                           (IMP *)&orig_NCNotificationListView_layoutSubviews);
        }
    }
    {
        Class cls = objc_getClass("NCNotificationStructuredListViewController");
        if (cls) {
            MSHookMessageEx(cls, @selector(viewWillLayoutSubviews),
                           (IMP)&repl_NCNotificationStructuredListViewController_viewWillLayoutSubviews,
                           (IMP *)&orig_NCNotificationStructuredListViewController_viewWillLayoutSubviews);
        }
    }
    {
        Class cls = objc_getClass("NCNotificationStructuredListViewController");
        if (cls) {
            MSHookMessageEx(cls, @selector(viewDidLayoutSubviews),
                           (IMP)&repl_NCNotificationStructuredListViewController_viewDidLayoutSubviews,
                           (IMP *)&orig_NCNotificationStructuredListViewController_viewDidLayoutSubviews);
        }
    }
    {
        Class cls = objc_getClass("UILabel");
        if (cls) {
            MSHookMessageEx(cls, @selector(setText:),
                           (IMP)&repl_UILabel_setText_,
                           (IMP *)&orig_UILabel_setText_);
        }
    }
    {
        Class cls = objc_getClass("UILabel");
        if (cls) {
            MSHookMessageEx(cls, @selector(setFont:),
                           (IMP)&repl_UILabel_setFont_,
                           (IMP *)&orig_UILabel_setFont_);
        }
    }
    {
        Class cls = objc_getClass("CSCoverSheetViewController");
        if (cls) {
            MSHookMessageEx(cls, @selector(viewWillAppear:),
                           (IMP)&repl_CSCoverSheetViewController_viewWillAppear_,
                           (IMP *)&orig_CSCoverSheetViewController_viewWillAppear_);
        }
    }
    {
        Class cls = objc_getClass("CSCoverSheetViewController");
        if (cls) {
            MSHookMessageEx(cls, @selector(viewDidAppear:),
                           (IMP)&repl_CSCoverSheetViewController_viewDidAppear_,
                           (IMP *)&orig_CSCoverSheetViewController_viewDidAppear_);
        }
    }
    {
        Class cls = objc_getClass("CSCoverSheetViewController");
        if (cls) {
            MSHookMessageEx(cls, @selector(viewDidDisappear:),
                           (IMP)&repl_CSCoverSheetViewController_viewDidDisappear_,
                           (IMP *)&orig_CSCoverSheetViewController_viewDidDisappear_);
        }
    }
    {
        Class cls = objc_getClass("UILabel");
        if (cls) {
            MSHookMessageEx(cls, @selector(didMoveToSuperview),
                           (IMP)&repl_UILabel_didMoveToSuperview,
                           (IMP *)&orig_UILabel_didMoveToSuperview);
        }
    }
    {
        Class cls = objc_getClass("UILabel");
        if (cls) {
            MSHookMessageEx(cls, @selector(layoutSubviews),
                           (IMP)&repl_UILabel_layoutSubviews,
                           (IMP *)&orig_UILabel_layoutSubviews);
        }
    }
    {
        Class cls = objc_getClass("UILabel");
        if (cls) {
            MSHookMessageEx(cls, @selector(didMoveToWindow),
                           (IMP)&repl_UILabel_didMoveToWindow,
                           (IMP *)&orig_UILabel_didMoveToWindow);
        }
    }
    {
        Class cls = objc_getClass("UILabel");
        if (cls) {
            MSHookMessageEx(cls, @selector(setAttributedText:),
                           (IMP)&repl_UILabel_setAttributedText_,
                           (IMP *)&orig_UILabel_setAttributedText_);
        }
    }
    {
        Class cls = objc_getClass("UILabel");
        if (cls) {
            MSHookMessageEx(cls, @selector(setAlpha:),
                           (IMP)&repl_UILabel_setAlpha_,
                           (IMP *)&orig_UILabel_setAlpha_);
        }
    }
    {
        Class cls = objc_getClass("UILabel");
        if (cls) {
            MSHookMessageEx(cls, @selector(setHidden:),
                           (IMP)&repl_UILabel_setHidden_,
                           (IMP *)&orig_UILabel_setHidden_);
        }
    }
    {
        Class cls = objc_getClass("UILabel");
        if (cls) {
            MSHookMessageEx(cls, @selector(drawTextInRect:),
                           (IMP)&repl_UILabel_drawTextInRect_,
                           (IMP *)&orig_UILabel_drawTextInRect_);
        }
    }
    {
        Class cls = objc_getClass("UILabel");
        if (cls) {
            MSHookMessageEx(cls, @selector(drawLayer:inContext:),
                           (IMP)&repl_UILabel_drawLayer_inContext_,
                           (IMP *)&orig_UILabel_drawLayer_inContext_);
        }
    }
    {
        Class cls = objc_getClass("_UIAnimatingLabel");
        if (cls) {
            MSHookMessageEx(cls, @selector(didMoveToSuperview),
                           (IMP)&repl__UIAnimatingLabel_didMoveToSuperview,
                           (IMP *)&orig__UIAnimatingLabel_didMoveToSuperview);
        }
    }
    {
        Class cls = objc_getClass("_UIAnimatingLabel");
        if (cls) {
            MSHookMessageEx(cls, @selector(setAlpha:),
                           (IMP)&repl__UIAnimatingLabel_setAlpha_,
                           (IMP *)&orig__UIAnimatingLabel_setAlpha_);
        }
    }
    {
        Class cls = objc_getClass("_UIAnimatingLabel");
        if (cls) {
            MSHookMessageEx(cls, @selector(setHidden:),
                           (IMP)&repl__UIAnimatingLabel_setHidden_,
                           (IMP *)&orig__UIAnimatingLabel_setHidden_);
        }
    }
    {
        Class cls = objc_getClass("_UIAnimatingLabel");
        if (cls) {
            MSHookMessageEx(cls, @selector(layoutSubviews),
                           (IMP)&repl__UIAnimatingLabel_layoutSubviews,
                           (IMP *)&orig__UIAnimatingLabel_layoutSubviews);
        }
    }
    {
        Class cls = objc_getClass("_UIAnimatingLabel");
        if (cls) {
            MSHookMessageEx(cls, @selector(didMoveToWindow),
                           (IMP)&repl__UIAnimatingLabel_didMoveToWindow,
                           (IMP *)&orig__UIAnimatingLabel_didMoveToWindow);
        }
    }
    {
        Class cls = objc_getClass("_UIAnimatingLabel");
        if (cls) {
            MSHookMessageEx(cls, @selector(setText:),
                           (IMP)&repl__UIAnimatingLabel_setText_,
                           (IMP *)&orig__UIAnimatingLabel_setText_);
        }
    }
    {
        Class cls = objc_getClass("_UIAnimatingLabel");
        if (cls) {
            MSHookMessageEx(cls, @selector(setAttributedText:),
                           (IMP)&repl__UIAnimatingLabel_setAttributedText_,
                           (IMP *)&orig__UIAnimatingLabel_setAttributedText_);
        }
    }
    {
        Class cls = objc_getClass("_UIAnimatingLabel");
        if (cls) {
            MSHookMessageEx(cls, @selector(setFont:),
                           (IMP)&repl__UIAnimatingLabel_setFont_,
                           (IMP *)&orig__UIAnimatingLabel_setFont_);
        }
    }
    {
        Class cls = objc_getClass("_UIAnimatingLabel");
        if (cls) {
            MSHookMessageEx(cls, @selector(drawTextInRect:),
                           (IMP)&repl__UIAnimatingLabel_drawTextInRect_,
                           (IMP *)&orig__UIAnimatingLabel_drawTextInRect_);
        }
    }
    {
        Class cls = objc_getClass("_UIAnimatingLabel");
        if (cls) {
            MSHookMessageEx(cls, @selector(drawLayer:inContext:),
                           (IMP)&repl__UIAnimatingLabel_drawLayer_inContext_,
                           (IMP *)&orig__UIAnimatingLabel_drawLayer_inContext_);
        }
    }
    {
        Class cls = objc_getClass("CSProminentSubtitleDateView");
        if (cls) {
            MSHookMessageEx(cls, @selector(layoutSubviews),
                           (IMP)&repl_CSProminentSubtitleDateView_layoutSubviews,
                           (IMP *)&orig_CSProminentSubtitleDateView_layoutSubviews);
        }
    }
}
