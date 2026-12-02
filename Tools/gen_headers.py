#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""ObjC type-encoding decoder + header generator."""
import sys, os, re, json

SIMPLE = {
    'c': 'char', 'i': 'int', 's': 'short', 'l': 'long', 'q': 'long long',
    'C': 'unsigned char', 'I': 'unsigned int', 'S': 'unsigned short',
    'L': 'unsigned long', 'Q': 'unsigned long long',
    'f': 'float', 'd': 'double', 'D': 'long double', 'B': 'BOOL',
    'v': 'void', '*': 'char *', ':': 'SEL', '#': 'Class', '?': 'void *',
    '%': 'NXAtom', 'T': 'unsigned long', 't': 'unsigned long',
}
STRUCTS = {
    'CGPoint': 'CGPoint', 'CGSize': 'CGSize', 'CGRect': 'CGRect',
    'CGAffineTransform': 'CGAffineTransform', 'UIEdgeInsets': 'UIEdgeInsets',
    'CATransform3D': 'CATransform3D', 'NSRange': 'NSRange',
    'CACornerRadii': 'CACornerRadii', 'CLLocationCoordinate2D': 'CLLocationCoordinate2D',
}


class Enc:
    def __init__(self, s):
        self.s = s or ''
        self.i = 0

    def peek(self):
        return self.s[self.i] if self.i < len(self.s) else ''

    def take(self):
        c = self.peek()
        self.i += 1
        return c

    def number(self):
        j = self.i
        while self.i < len(self.s) and (self.s[self.i].isdigit() or self.s[self.i] == '-'):
            self.i += 1
        t = self.s[j:self.i]
        return int(t) if t and t != '-' else None

    def type(self):
        c = self.take()
        if c == '^':
            inner = self.type()
            return inner.rstrip() + ' *'
        if c == '@':
            if self.peek() == '?':
                self.take()
                return 'id /* block */'
            if self.peek() == '"':
                self.take()
                j = self.s.find('"', self.i)
                name = self.s[self.i:j] if j > 0 else ''
                self.i = (j + 1) if j > 0 else self.i
                return name
            return 'id'
        if c == 'b':
            self.number()
            return 'BOOL'
        if c == '[':
            n = self.number()
            inner = self.type()
            self.take()  # ]
            return '%s[%s]' % (inner, n)
        if c == '{':
            start = self.i - 1          # back to the opening brace
            j = self.s.find('=', self.i)
            name = self.s[start + 1:j] if j > 0 else self.s[start + 1:start + 24]
            depth = 1                   # the opening brace is already consumed
            while self.i < len(self.s):
                ch = self.s[self.i]
                if ch == '{':
                    depth += 1
                elif ch == '}':
                    depth -= 1
                    if depth == 0:
                        self.i += 1
                        break
                self.i += 1
            return STRUCTS.get(name, name)
        if c == '(':
            j = self.s.find('=', self.i)
            if j < 0:
                j = self.s.find(')', self.i)
            else:
                j = self.s.find(')', self.i)
            self.i = j + 1
            return 'union'
        if c == '!':
            self.i += 2
            return 'unknown'
        if c in SIMPLE:
            return SIMPLE[c]
        return SIMPLE.get(c, 'id')


def parse_types(types):
    """Return (ret, [args]) for a method type encoding."""
    e = Enc(types)
    ret = e.type()
    e.number()
    args = []
    while e.i < len(e.s):
        c = e.peek()
        if c in '+':
            e.take()
            continue
        if c == 'n':          # 'n' modifiers
            e.take()
            continue
        t = e.type()
        off = e.number()
        args.append((t, off))
    return ret, args


def method_line(name, types, is_class):
    ret, args = parse_types(types or '')
    # skip self/_cmd
    if len(args) >= 2:
        args = args[2:]
    elif len(args) == 1:
        args = []
    pre = '+' if is_class else '-'
    if ':' not in name:
        return '%s (%s)%s' % (pre, ret, name)
    parts = name.split(':')
    out = []
    for idx, p in enumerate(parts[:-1]):
        t = args[idx][0] if idx < len(args) else 'id'
        if t == 'SEL':
            t = 'SEL'
        out.append('%s:(%s)arg%d' % (p, t, idx + 1))
    return '%s (%s)%s' % (pre, ret, ' '.join(out))


def prop_type(attrs):
    m = re.search(r'T(@?"[^"]+"|[^,]+)', attrs or '')
    if not m:
        return 'id'
    t = m.group(1)
    if t.startswith('T@'):
        t = t[1:]
    if t == '@':
        return 'id'
    if t == '@?':
        return 'id /* block */'
    if t.startswith('@"'):
        inner = t[2:].rstrip('"')
        if inner.startswith('<'):
            return 'id ' + inner
        return inner + ' *'
    if t.startswith('@'):
        return 'id'
    e = Enc(t)
    r = e.type()
    return r


def prop_line(name, attrs):
    t = prop_type(attrs)
    mods = []
    a = attrs or ''
    if ',C' in a or a.startswith('C,') or ',C,' in a:
        mods.append('copy')
    if ',&' in a:
        mods.append('strong')
    if ',W' in a:
        mods.append('weak')
    if ',R' in a:
        mods.append('readonly')
    if ',N' in a:
        mods.append('nonatomic')
    if ',G' in a:
        m = re.search(r',G([^,]+)', a)
        if m:
            mods.append('getter=' + m.group(1))
    if ',S' in a:
        m = re.search(r',S([^,]+)', a)
        if m:
            mods.append('setter=' + m.group(1))
    return '@property (%s) %s %s;' % (', '.join(mods), t, name)


def gen_headers(meta, outdir):
    os.makedirs(outdir, exist_ok=True)
    written = {}
    for c in meta['classes']:
        name = c['name']
        sup = c['superclass'] or 'NSObject'
        ivars = c['ivars']
        props = c['properties']
        # split methods: instance vs class isn't recorded separately; detect by
        # whether the method name is in both lists. We treat all as instance
        # unless the meta says otherwise; class methods are recovered from the
        # metaclass method list at parse time (see objc.py note).
        lines = []
        lines.append('#import <Foundation/Foundation.h>')
        lines.append('#import <UIKit/UIKit.h>')
        lines.append('#import <QuartzCore/QuartzCore.h>')
        lines.append('')
        lines.append('NS_ASSUME_NONNULL_BEGIN')
        lines.append('')
        lines.append('@interface %s : %s {' % (name, sup))
        for iv in ivars:
            t = iv['type'] or 'id'
            if t.startswith('@"') and t.endswith('"'):
                inner = t[1:].strip('"')
                t = ('id ' + inner) if inner.startswith('<') else (inner + ' *')
            elif t == '@':
                t = 'id'
            elif t == '@?':
                t = 'id /* block */'
            elif t.startswith('^'):
                t = t[1:] + ' *'
            elif t == 'q':
                t = 'long long'
            elif t == 'Q':
                t = 'unsigned long long'
            elif t == 'i':
                t = 'int'
            elif t == 'd':
                t = 'double'
            elif t == 'f':
                t = 'float'
            elif t == 'B':
                t = 'BOOL'
            elif t == 'c':
                t = 'char'
            elif t == '{' or t.startswith('{'):
                t = 'CGRect'
            lines.append('    %s %s;' % (t, iv['name']))
        lines.append('}')
        lines.append('')
        for p in props:
            lines.append(prop_line(p['name'], p['attributes']))
        if props:
            lines.append('')
        seen = set()
        for m in c.get('classMethods', []):
            nm = m['name'] or ''
            if not nm or nm in seen:
                continue
            seen.add(nm)
            lines.append(method_line(nm, m['types'], True) + ';')
        for m in c['methods']:
            nm = m['name'] or ''
            if not nm or nm in seen:
                continue
            seen.add(nm)
            lines.append(method_line(nm, m['types'], False) + ';')
        lines.append('')
        lines.append('@end')
        lines.append('')
        lines.append('NS_ASSUME_NONNULL_END')
        fn = os.path.join(outdir, name + '.h')
        open(fn, 'w').write('\n'.join(lines) + '\n')
        written[name] = fn
    return written


if __name__ == '__main__':
    meta = json.load(open(sys.argv[1]))
    out = sys.argv[2]
    w = gen_headers(meta, out)
    print('wrote', len(w), 'headers')
    for k in list(w)[:3]:
        print('---', k)
        print(open(w[k]).read()[:900])
