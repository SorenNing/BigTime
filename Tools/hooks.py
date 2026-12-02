#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""Extract MSHookMessageEx call sites from the constructor functions."""
import sys, os, json
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from objc import ObjCImage
from disasm import Stubs, Disasm
from annotate import Resolver
from capstone import CS_ARCH_ARM64, CS_MODE_ARM, CS_OP_IMM, CS_OP_REG, CS_OP_MEM


def norm(reg):
    n = reg
    if n.startswith('w') and n[1:].isdigit():
        return 'x' + n[1:]
    return {'fp': 'x29', 'lr': 'x30'}.get(n, n)


def extract(img_path, ctors):
    oi = ObjCImage(img_path)
    st = Stubs(oi.m, oi)
    dis = Disasm(oi.m, st, oi)
    res = Resolver(oi.m, oi)
    md = dis.md
    hooks = []
    for ctor in ctors:
        o = oi.m.vm_to_off(ctor)
        if o is None:
            continue
        end = min(len(oi.m.raw), o + 0x2000)
        page = {}
        regs = {}
        for i in md.disasm(oi.m.raw[o:end], ctor):
            mn, ops = i.mnemonic, i.operands
            if mn == 'adrp':
                page[norm(md.reg_name(ops[0].reg))] = ops[1].imm
                regs[norm(md.reg_name(ops[0].reg))] = ('page', ops[1].imm)
            elif mn == 'add' and len(ops) > 2 and ops[2].type == CS_OP_IMM:
                d = norm(md.reg_name(ops[0].reg))
                s = norm(md.reg_name(ops[1].reg))
                base = page.get(s)
                if base is not None:
                    vm = base + ops[2].imm
                    regs[d] = ('addr', vm)
                elif s == 'sp':
                    regs[d] = ('stack', ops[2].imm)
            elif mn in ('ldr', 'ldur') and len(ops) > 1 and ops[1].type == CS_OP_MEM:
                d = norm(md.reg_name(ops[0].reg))
                m = ops[1].mem
                base = norm(md.reg_name(m.base)) if m.base else None
                if base in page:
                    vm = page[base] + m.disp
                    mm = res.meaning(vm)
                    if mm and mm[0] == 'selref':
                        regs[d] = ('sel', mm[1])
                    elif mm and mm[0] == 'classref':
                        regs[d] = ('class', mm[1])
                    else:
                        regs[d] = ('mem', vm)
                elif base == 'sp':
                    regs[d] = ('stack', m.disp)
            elif mn == 'mov' and len(ops) > 1 and ops[1].type == CS_OP_REG:
                regs[norm(md.reg_name(ops[0].reg))] = regs.get(norm(md.reg_name(ops[1].reg)))
            elif mn == 'paciza' or mn == 'pacia':
                pass
            elif mn in ('bl', 'b'):
                br = dis.classify_branch(i)
                if br and br[0] == 'c' and br[1] == '_objc_getClass':
                    # arg x0 came from a cstring
                    v = regs.get('x0')
                    if v and v[0] == 'addr':
                        name = oi.str_at(v[1])
                        regs['x0'] = ('class', name)
                elif br and br[0] == 'c' and br[1] == '_NSClassFromString':
                    v = regs.get('x0')
                    if v and v[0] == 'addr':
                        regs['x0'] = ('class', oi.str_at(v[1]))
                elif br and br[0] == 'c' and br[1] == '_MSHookMessageEx':
                    cls = regs.get('x0')
                    sel = regs.get('x1')
                    imp = regs.get('x2')
                    orig = regs.get('x3')
                    hooks.append({
                        'ctor': ctor,
                        'class': cls[1] if cls and cls[0] == 'class' else (
                            oi.str_at(cls[1]) if cls and cls[0] == 'addr' else None),
                        'selector': sel[1] if sel and sel[0] == 'sel' else None,
                        'replacement': hex(imp[1]) if imp and imp[0] == 'addr' else None,
                        'orig_slot': hex(orig[1]) if orig and orig[0] == 'addr' else (
                            'sp+%d' % orig[1] if orig and orig[0] == 'stack' else None),
                    })
                    regs.pop('x0', None)
                    regs.pop('x1', None)
                    regs.pop('x2', None)
                    regs.pop('x3', None)
    return hooks


if __name__ == '__main__':
    hooks = extract(sys.argv[1], [int(x, 0) for x in sys.argv[2:]])
    print(json.dumps(hooks, ensure_ascii=False, indent=1))
    print('total', len(hooks), file=sys.stderr)
