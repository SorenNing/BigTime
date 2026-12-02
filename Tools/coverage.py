#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""Verify every recovered method has an implementation in the sources."""
import os, re, json, sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))

def strip(text):
    text = re.sub(r'/\*.*?\*/', '', text, flags=re.S)
    text = re.sub(r'//[^\n]*', '', text)
    text = re.sub(r'"(?:[^"\\]|\\.)*"', '""', text)
    return text

def implemented_selectors(paths):
    impl = {}
    for p in paths:
        text = strip(open(p, encoding='utf-8', errors='replace').read())
        # method definition heads: - (ret)name:(type)arg name:(type)arg ... {
        for m in re.finditer(r'^[-+]\s*\([^)]*\)\s*(.{0,400}?)\{', text, re.M | re.S):
            head = m.group(1)
            parts = re.findall(r'([A-Za-z_][A-Za-z0-9_]*)\s*:', head)
            if parts:
                sel = ''.join(x + ':' for x in parts)
            else:
                bare = re.match(r'\s*([A-Za-z_][A-Za-z0-9_]*)', head)
                sel = bare.group(1) if bare else None
            if sel:
                impl[sel] = p
    return impl

def classify(entries):
    acc = set()
    for p in entries:
        acc.add(p['name'])
        acc.add('set' + p['name'][0].upper() + p['name'][1:] + ':')
        if p['name'].startswith('is'):
            acc.add('set' + p['name'][2:] + ':')
    return acc

def main():
    files = []
    for d in ('Sources', 'Prefs', 'prefs', 'backboardd'):
        p = os.path.join(ROOT, d)
        if not os.path.isdir(p):
            continue
        for f in os.listdir(p):
            if f.endswith(('.m', '.mm', '.xm')):
                files.append(os.path.join(p, f))
    impl = implemented_selectors(files)

    total = covered = 0
    missing = []
    for binname in ('BigTime', 'BigTimePrefs'):
        meta = json.load(open(os.path.join(ROOT, 'Analysis', binname, 'classes.json')))
        for c in meta['classes']:
            acc = classify(c['properties'])
            for m in c['methods']:
                total += 1
                name = m['name']
                if name in acc:
                    covered += 1          # synthesised accessor
                    continue
                if name in impl:
                    covered += 1
                    continue
                if name == '.cxx_destruct':
                    if any('.cxx_destruct' in open(p, encoding='utf-8', errors='replace').read()
                           for p in files):
                        covered += 1
                        continue
                missing.append((c['name'], name))
            for m in c.get('classMethods', []):
                total += 1
                if m['name'] in impl:
                    covered += 1
                else:
                    missing.append((c['name'], '+' + m['name']))
    print('methods: %d/%d covered' % (covered, total))
    if missing:
        print('missing (%d):' % len(missing))
        for cls, name in missing:
            print('   %s  %s' % (cls, name))
    else:
        print('no missing methods')

if __name__ == '__main__':
    main()
