#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""Dump readable pseudo-code for every method, grouped by class."""
import sys, os, json
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from objc import ObjCImage
from disasm import Stubs, Disasm
from annotate import Resolver
from pseudocode import Emu
from export_all import collect_func_entries

SKIP = ('objc_retain', 'objc_release', 'objc_retainAutoreleasedReturnValue',
        'objc_autoreleaseReturnValue', 'objc_storeStrong', 'objc_retainAutorelease',
        'objc_autorelease', 'objc_retainBlock', 'objc_begin_catch', 'objc_end_catch')


def argc_from_types(t):
    if not t:
        return 0
    n = t.count(':')
    if ':' in t:
        # method types: ret off0 self off _cmd then args
        parts = t.split(':')
        return len(parts) - 1 - 1 if len(parts) > 1 else 0
    return 0


def main(binname, outdir):
    path = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))),
                        'reference', 'binaries', binname)
    oi = ObjCImage(path)
    st = Stubs(oi.m, oi)
    dis = Disasm(oi.m, st, oi)
    res = Resolver(oi.m, oi)
    starts, imps, _ = collect_func_entries(oi, st, dis)
    dis.set_starts(starts)
    meta = oi.collect()
    os.makedirs(outdir, exist_ok=True)

    for c in meta['classes']:
        fn = os.path.join(outdir, c['name'] + '.txt')
        with open(fn, 'w') as f:
            f.write('CLASS %s : %s\n' % (c['name'], c['superclass']))
            f.write('ivars:\n')
            for iv in c['ivars']:
                f.write('   %-28s %-24s off=%#x\n' % (iv['name'], iv['type'], iv['offset']))
            f.write('\n')
            for kind, methods in (('-', c['methods']), ('+', c.get('classMethods', []))):
                for m in methods:
                    iscls = (kind == '+')
                    f.write('\n%s (%s)%s   @ %#x\n' % (kind, m['types'], m['name'], m['imp']))
                    argc = argc_from_types(m['types'])
                    e = Emu(dis, res, st, oi, not iscls, argc)
                    e.regs['x0'] = ('self',)
                    for n in range(1, 8):
                        e.regs['x%d' % n] = None
                    if not iscls:
                        e.regs['x1'] = ('sel', '_cmd')
                        for n in range(2, 2 + argc):
                            e.regs['x%d' % n] = ('arg', n - 1)
                    else:
                        for n in range(1, min(8, argc + 1)):
                            e.regs['x%d' % n] = ('arg', n)
                    for line in e.run(m['imp']):
                        f.write('    %s\n' % line)
            # c functions referenced
        print('wrote', fn)


if __name__ == '__main__':
    main(sys.argv[1], sys.argv[2])
