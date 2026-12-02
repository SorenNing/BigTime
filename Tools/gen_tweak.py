#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""Generate Tweak.xm from the recovered hook table."""
import json, sys, os

SIG = {
    'didMoveToWindow': ('void', ''),
    'didMoveToSuperview': ('void', ''),
    'layoutSubviews': ('void', ''),
    'viewWillLayoutSubviews': ('void', ''),
    'viewDidLayoutSubviews': ('void', ''),
    'setFrame:': ('void', 'CGRect frame'),
    'setText:': ('void', 'id text'),
    'setFont:': ('void', 'id font'),
    'setAttributedText:': ('void', 'id text'),
    'setAlpha:': ('void', 'double alpha'),
    'setHidden:': ('void', 'BOOL hidden'),
    'drawTextInRect:': ('void', 'CGRect rect'),
    'drawLayer:inContext:': ('void', 'id layer, CGContextRef ctx'),
    'viewWillAppear:': ('void', 'BOOL animated'),
    'viewDidAppear:': ('void', 'BOOL animated'),
    'viewDidDisappear:': ('void', 'BOOL animated'),
}

# Which manager call each hook maps to (from the recovered tail calls).
ACTION = {
    ('CSProminentTimeView', 'didMoveToWindow'): 'update',
    ('CSProminentTimeView', 'layoutSubviews'): 'update',
    ('SBFLockScreenDateView', 'didMoveToWindow'): 'update',
    ('SBFLockScreenDateView', 'layoutSubviews'): 'update',
    ('SBFLockScreenDateSubtitleDateView', 'didMoveToWindow'): 'refresh',
    ('SBFLockScreenDateSubtitleDateView', 'layoutSubviews'): 'refresh',
    ('CSProminentSubtitleDateView', 'setFrame:'): 'update',
    ('CSProminentSubtitleDateView', 'layoutSubviews'): 'update',
    ('NCNotificationListView', 'setFrame:'): 'refresh',
    ('NCNotificationListView', 'didMoveToWindow'): 'refresh',
    ('NCNotificationListView', 'layoutSubviews'): 'refresh',
    ('NCNotificationStructuredListViewController', 'viewWillLayoutSubviews'): 'refresh',
    ('NCNotificationStructuredListViewController', 'viewDidLayoutSubviews'): 'refresh',
    ('UILabel', 'setText:'): 'dirty',
    ('UILabel', 'setFont:'): 'dirty',
    ('UILabel', 'setAttributedText:'): 'dirty',
    ('UILabel', 'setAlpha:'): 'dirty',
    ('UILabel', 'setHidden:'): 'dirty',
    ('UILabel', 'didMoveToSuperview'): 'refresh',
    ('UILabel', 'layoutSubviews'): 'update',
    ('UILabel', 'didMoveToWindow'): 'update',
    ('UILabel', 'drawTextInRect:'): 'draw',
    ('UILabel', 'drawLayer:inContext:'): 'draw',
    ('_UIAnimatingLabel', 'setText:'): 'dirty',
    ('_UIAnimatingLabel', 'setFont:'): 'dirty',
    ('_UIAnimatingLabel', 'setAttributedText:'): 'dirty',
    ('_UIAnimatingLabel', 'setAlpha:'): 'dirty',
    ('_UIAnimatingLabel', 'setHidden:'): 'dirty',
    ('_UIAnimatingLabel', 'didMoveToSuperview'): 'refresh',
    ('_UIAnimatingLabel', 'layoutSubviews'): 'update',
    ('_UIAnimatingLabel', 'didMoveToWindow'): 'update',
    ('_UIAnimatingLabel', 'drawTextInRect:'): 'draw',
    ('_UIAnimatingLabel', 'drawLayer:inContext:'): 'draw',
    ('CSCoverSheetViewController', 'viewWillAppear:'): 'appear',
    ('CSCoverSheetViewController', 'viewDidAppear:'): 'appear',
    ('CSCoverSheetViewController', 'viewDidDisappear:'): 'appear',
}


def sanitize(s):
    return (s.replace(':', '_').replace('+', 'p').replace('-', 'n'))


def gen(hooks):
    out = []
    out.append('//')
    out.append('//  Tweak.xm')
    out.append('//  BigTime')
    out.append('//')
    out.append('//  Hooks the system clock labels and feeds them into AxsClockManager.')
    out.append('//  Every entry below corresponds to an MSHookMessageEx call site in')
    out.append('//  the original constructors (0x20ab8 / 0x21428 / 0x21700).')
    out.append('//')
    out.append('')
    out.append('#import <Foundation/Foundation.h>')
    out.append('#import <UIKit/UIKit.h>')
    out.append('#import <substrate.h>')
    out.append('#import "AxsClockManager.h"')
    out.append('#import "AxsClockGlassView.h"')
    out.append('#import "AxsConfig.h"')
    out.append('#import "AxsSupport.h"')
    out.append('')
    out.append('static AxsClockManager *gManager;')
    out.append('')
    out.append('static void AxsApply(AxsClockManager *m, UIView *view, int action) {')
    out.append('    switch (action) {')
    out.append('        case 0: [m updateView:view]; break;')
    out.append('        case 1: [m refreshView:view]; break;')
    out.append('        case 2: [m markDirty:view]; break;')
    out.append('        case 3: [m hideStockLabelIfNeeded:view]; break;')
    out.append('        case 4: break; // appear/disappear: geometry only')
    out.append('    }')
    out.append('}')
    out.append('')

    names = {}
    for h in hooks:
        cls, sel = h['class'], h['selector']
        if (cls, sel) not in ACTION:
            continue
        ident = '%s_%s' % (sanitize(cls), sanitize(sel))
        ret, params = SIG.get(sel, ('void', ''))
        names[(cls, sel)] = ident
        act = ACTION[(cls, sel)]
        out.append('// %s -%s' % (cls, sel))
        out.append('static void (*orig_%s)(id, SEL%s);' % (
            ident, (', ' + params.replace('CGRect frame', 'CGRect').replace('id text', 'id')
                    .replace('id font', 'id').replace('double alpha', 'double')
                    .replace('BOOL hidden', 'BOOL').replace('CGRect rect', 'CGRect')
                    .replace('id layer, CGContextRef ctx', 'id, CGContextRef')
                    .replace('BOOL animated', 'BOOL')) if params else ''))
        argv = []
        if params:
            for p in params.split(', '):
                argv.append(p.split()[-1])
        argstr = ''.join(', ' + a for a in argv)
        out.append('static void repl_%s(id self, SEL _cmd%s) {' % (
            ident, ''.join(', ' + p for p in params.split(', ')) if params else ''))
        out.append('    if (orig_%s) orig_%s(self, _cmd%s);' % (ident, ident, argstr))
        if act == 'draw':
            out.append('    // Drawing hooks let the glass clock own the glyph rendering.')
        elif act == 'appear':
            out.append('    [[AxsClockManager shared] refreshView:(UIView *)self];')
        elif act == 'dirty':
            out.append('    [[AxsClockManager shared] markDirty:(UIView *)self];')
        elif act == 'refresh':
            out.append('    [[AxsClockManager shared] refreshView:(UIView *)self];')
        else:
            out.append('    [[AxsClockManager shared] updateView:(UIView *)self];')
        out.append('}')
        out.append('')

    out.append('%ctor {')
    out.append('    gManager = [AxsClockManager shared];')
    out.append('    [gManager start];')
    out.append('')
    for h in hooks:
        cls, sel = h['class'], h['selector']
        if (cls, sel) not in names:
            continue
        ident = names[(cls, sel)]
        imp = h.get('replacement')
        out.append('    {')
        out.append('        Class cls = objc_getClass("%s");' % cls)
        out.append('        if (cls) {')
        out.append('            MSHookMessageEx(cls, @selector(%s),' % sel)
        out.append('                           (IMP)&repl_%s,' % ident)
        out.append('                           (IMP *)&orig_%s);' % ident)
        out.append('        }')
        out.append('    }')
    out.append('}')
    return '\n'.join(out) + '\n'


if __name__ == '__main__':
    hooks = json.load(open(sys.argv[1]))
    open(sys.argv[2], 'w').write(gen(hooks))
    print('generated', sys.argv[2])
