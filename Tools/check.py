#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""Static consistency checks for the recovered Objective-C sources."""
import os, re, sys, json

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))

def read(p):
    return open(p, encoding='utf-8', errors='replace').read()

def strip_comments(s):
    s = re.sub(r'/\*.*?\*/', '', s, flags=re.S)
    s = re.sub(r'//[^\n]*', '', s)
    return s

def check_balance(path, text):
    depth = {'{': 0, '(': 0, '[': 0}
    pairs = {'}': '{', ')': '(', ']': '['}
    i, n = 0, len(text)
    line = 1
    while i < n:
        c = text[i]
        if c == '\n':
            line += 1
            i += 1
            continue
        if c == '/' and i + 1 < n and text[i+1] == '/':
            while i < n and text[i] != '\n':
                i += 1
            continue
        if c == '/' and i + 1 < n and text[i+1] == '*':
            i += 2
            while i + 1 < n and not (text[i] == '*' and text[i+1] == '/'):
                if text[i] == '\n': line += 1
                i += 1
            i += 2
            continue
        if c == '"':
            i += 1
            while i < n and text[i] != '"':
                if text[i] == '\\': i += 1
                if text[i] == '\n': line += 1
                i += 1
            i += 1
            continue
        if c == "'":
            i += 1
            while i < n and text[i] != "'":
                if text[i] == '\\': i += 1
                i += 1
            i += 1
            continue
        if c in depth:
            depth[c] += 1
        elif c in pairs:
            depth[pairs[c]] -= 1
            if depth[pairs[c]] < 0:
                return '%s:%d: unexpected %s' % (os.path.basename(path), line, c)
        i += 1
    for k, v in depth.items():
        if v != 0:
            return '%s: unbalanced %s (%d open)' % (os.path.basename(path), k, v)
    return None

def collect_headers():
    decls = {}
    for d in ('Headers', 'Sources', 'Prefs', 'prefs'):
        p = os.path.join(ROOT, d)
        if not os.path.isdir(p):
            continue
        for f in os.listdir(p):
            if not f.endswith('.h'):
                continue
            text = strip_comments(read(os.path.join(p, f)))
            for m in re.finditer(r'[-+]\s*\(([^)]*)\)\s*([A-Za-z_][A-Za-z0-9_:]*)', text):
                decls.setdefault(m.group(2), set()).add(f)
            for m in re.finditer(r'@property[^;]*?([A-Za-z_][A-Za-z0-9_]*)\s*;', text):
                decls.setdefault(m.group(1), set()).add(f)
    return decls

UIKIT = {'setHidden','layer','bounds','setUserInteractionEnabled','setBackgroundColor',
 'addSubview','superview','setFrame','setNeedsLayout','setAlpha','frame','window',
 'setAutoresizingMask','contentView','textLabel','specifier','setNeedsDisplay',
 'setContentMode','setImage','setMaskView','setShapeMaskView','insertSublayer',
 'addSublayer','removeFromSuperlayer','setPath','setFillColor','setContentsGravity',
 'setActions','setMask','setCornerRadius','setStartPoint','setEndPoint',
 'setMinificationFilter','setMagnificationFilter','setDisableActions','begin','commit',
 'setText','setFont','setNumberOfLines','setAdjustsFontSizeToFitWidth',
 'setMinimumScaleFactor','setValue','value','setTitle','setAccessibilityValue',
 'setStyle','setSelectionStyle','setTintColor','setDelegate','setEditing',
 'setAccessoryType','setBackgroundView','setSeparatorStyle','view','layerClass',
 'navigationItem','specifierAtIndexPath:','presentViewController:animated:completion:',
 'dismissViewControllerAnimated:completion:',
 'setNeedsStatusBarAppearanceUpdate','reloadSpecifiers','reloadSpecifier',
 'setValue:forKey:','valueForKey:','respondsToSelector:','performSelector:',
 'isKindOfClass:','isEqual:','copy','mutableCopy','retain','release','autorelease',
 'init','new','alloc','dealloc','description','hash','superclass','debugDescription',
 'name','setName','propertyForKey:','setProperty:forKey:','removePropertyForKey:'}

def check_impl(path, text, decls):
    problems = []
    clean = strip_comments(text)
    cls = re.search(r'@implementation\s+(\w+)', clean)
    name = os.path.basename(path)
    if '@interface' in clean and '@end' not in clean:
        problems.append('%s: @interface without @end' % name)
    if '@implementation' in clean and '@end' not in clean:
        problems.append('%s: @implementation without @end' % name)
    # full selectors implemented in this file
    impl = set(re.findall(r'[-+]\s*\([^)]*\)\s*([A-Za-z_][A-Za-z0-9_]*(?::[A-Za-z0-9_]*)*)', clean))
    # build full selectors from [self foo:bar:] call sites
    for m in re.finditer(r'\[\s*self\s+([A-Za-z_][A-Za-z0-9_]*(?::[^\]]*)?)\]', clean):
        raw = m.group(1)
        parts = re.findall(r'([A-Za-z_][A-Za-z0-9_]*):', raw)
        if parts:
            sel = ''.join(p + ':' for p in parts)
        else:
            sel = raw
        if sel in impl or sel in decls or sel in UIKIT:
            continue
        if any(d.startswith(sel.split(':')[0]) for d in impl):
            continue
        if any(d.startswith(sel.split(':')[0]) for d in decls):
            continue
        if sel.split(':')[0] in UIKIT:
            continue
        problems.append('%s: [self %s] not declared/implemented' % (name, sel))
    # messaged selectors that look local
    for m in re.finditer(r'\[\s*(\w+)\s+([A-Za-z_][A-Za-z0-9_]*):', clean):
        pass
    return problems

def main():
    problems = []
    decls = collect_headers()
    for d in ('Sources', 'Prefs', 'prefs', 'backboardd', '.'):
        p = os.path.join(ROOT, d) if d != '.' else ROOT
        if not os.path.isdir(p):
            continue
        for f in sorted(os.listdir(p)):
            if not (f.endswith('.m') or f.endswith('.mm') or f.endswith('.xm')):
                continue
            fp = os.path.join(p, f)
            text = read(fp)
            b = check_balance(fp, text)
            if b:
                problems.append(b)
            problems.extend(check_impl(fp, text, decls))
    # dedupe
    seen = set()
    out = []
    for p in problems:
        if p in seen:
            continue
        seen.add(p)
        out.append(p)
    print('files checked; problems: %d' % len(out))
    for p in out:
        print('  -', p)
    if out:
        raise SystemExit(1)

if __name__ == '__main__':
    main()
