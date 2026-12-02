#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""Export full annotated metadata + disassembly for all three binaries."""
import sys, os, json, struct
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from objc import ObjCImage
from disasm import Stubs, Disasm
from annotate import Resolver, annotate_func
from capstone import Cs, CS_ARCH_ARM64, CS_MODE_ARM, CS_OP_IMM

BINARIES = [
    ('BigTime', 'BigTime.dylib'),
    ('AxsBigTimeBackboardd', 'AxsBigTimeBackboardd.dylib'),
    ('BigTimePrefs', 'BigTimePrefs'),
]

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))

def collect_func_entries(oi, st, dis):
    imps = {}
    for c in oi.collect()['classes']:
        for mm in c['methods']:
            imps[mm['imp']] = ('method', c['name'], mm['name'], mm['types'])
        for mm in c.get('classMethods', []):
            imps[mm['imp']] = ('classmethod', c['name'], '+' + mm['name'], mm['types'])
    lo, hi = dis.text_range()
    md = Cs(CS_ARCH_ARM64, CS_MODE_ARM)
    md.detail = True
    o = oi.m.vm_to_off(lo)
    starts = set(imps)
    for i in md.disasm(oi.m.raw[o:o + (hi - lo)], lo):
        if i.mnemonic in ('bl', 'b') and i.operands and i.operands[0].type == CS_OP_IMM:
            t = i.operands[0].imm
            if lo <= t < hi and t not in st.objc_stubs and t not in st.auth_stubs:
                starts.add(t)
    s = oi.m.section('__TEXT', '__init_offsets')
    if s:
        off = oi.m.vm_to_off(s.addr)
        for k in range(s.size // 4):
            starts.add(struct.unpack_from('<i', oi.m.raw, off + k * 4)[0] + oi.m.segments[0].vmaddr)
    return sorted(starts), imps, (lo, hi)


def main():
    out_root = os.path.join(ROOT, 'Analysis')
    os.makedirs(out_root, exist_ok=True)
    summary = {}
    for name, fname in BINARIES:
        path = os.path.join(ROOT, 'reference', 'binaries', fname)
        oi = ObjCImage(path)
        meta = oi.collect()
        st = Stubs(oi.m, oi)
        dis = Disasm(oi.m, st, oi)
        res = Resolver(oi.m, oi)
        starts, imps, (lo, hi) = collect_func_entries(oi, st, dis)
        dis.set_starts(starts)

        d = os.path.join(out_root, name)
        asm_dir = os.path.join(d, 'asm')
        os.makedirs(asm_dir, exist_ok=True)

        # metadata
        with open(os.path.join(d, 'classes.json'), 'w') as f:
            json.dump(meta, f, ensure_ascii=False, indent=1)

        # function index
        index = []
        for i, s in enumerate(starts):
            nxt = starts[i + 1] if i + 1 < len(starts) else hi
            info = imps.get(s)
            index.append({'addr': s, 'size': nxt - s,
                          'kind': info[0] if info else 'cfunc',
                          'class': info[1] if info else '',
                          'name': info[2] if info else '',
                          'types': info[3] if info else ''})
        with open(os.path.join(d, 'functions.json'), 'w') as f:
            json.dump(index, f, ensure_ascii=False, indent=1)

        # stubs
        with open(os.path.join(d, 'stubs.json'), 'w') as f:
            json.dump({'objc': {hex(k): v for k, v in st.objc_stubs.items()},
                       'auth': {hex(k): v for k, v in st.auth_stubs.items()}},
                      f, ensure_ascii=False, indent=1)

        # per-function asm
        for i, s in enumerate(starts):
            info = imps.get(s)
            if info:
                fn = '%s--%s.asm' % (info[1], info[2].replace('/', '_').replace(':', '_'))
            else:
                fn = 'sub_%06x.asm' % s
            fn = fn.replace(' ', '_')
            lines = annotate_func(dis, res, s, maxins=4000)
            with open(os.path.join(asm_dir, fn), 'w') as f:
                f.write('; %s  @ %#x  size=%d  %s\n' % (
                    (info[1] + ' -' + info[2]) if info else 'C function',
                    s, (starts[i + 1] if i + 1 < len(starts) else hi) - s,
                    info[3] if info else ''))
                for l in lines:
                    f.write('%06x  %-7s %-30s ; %s\n' % (l['addr'], l['mn'], l['op'], l['note']))

        summary[name] = {'functions': len(starts), 'methods': len(imps),
                         'classes': len(meta['classes']),
                         'objc_stubs': len(st.objc_stubs),
                         'auth_stubs': len(st.auth_stubs),
                         'text': hex(hi - lo)}
        print(name, summary[name])

    with open(os.path.join(out_root, 'summary.json'), 'w') as f:
        json.dump(summary, f, ensure_ascii=False, indent=1)


if __name__ == '__main__':
    main()
