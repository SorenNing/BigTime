#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""Disassembly + call-site annotation engine."""
import sys, os, json
from capstone import Cs, CS_ARCH_ARM64, CS_MODE_ARM, CS_OP_REG, CS_OP_IMM, CS_OP_MEM
from capstone.arm64 import *
from macholib import load, u32, u64, i32

REG_NAMES = {}
for r in range(0, 34):
    REG_NAMES[ARM64_REG_X0 + r if r < 29 else 0] = 'x%d' % r

class Stubs:
    """Resolve __objc_stubs (-> selector) and __auth_stubs (-> C symbol)."""
    def __init__(self, img, objcimg):
        self.img = img
        self.objc = objcimg
        self.objc_stub_size = 32
        self.auth_stub_size = 16
        self.objc_stubs = {}   # vmaddr -> selector
        self.auth_stubs = {}   # vmaddr -> symbol
        self.selref_cache = {}
        self._parse()

    def _parse(self):
        m = self.img
        md = Cs(CS_ARCH_ARM64, CS_MODE_ARM)
        md.detail = True
        st = None
        for s in m.sections:
            if s.name == '__objc_stubs':
                st = s
        if st:
            n = st.size // self.objc_stub_size
            for k in range(n):
                base = st.addr + k * self.objc_stub_size
                o = m.vm_to_off(base)
                if o is None:
                    continue
                ins = list(md.disasm(m.raw[o:o + self.objc_stub_size], base))
                sel = self._stub_sel(ins)
                if sel:
                    self.objc_stubs[base] = sel
        at = None
        for s in m.sections:
            if s.name == '__auth_stubs':
                at = s
        if at:
            n = at.size // self.auth_stub_size
            for k in range(n):
                base = at.addr + k * self.auth_stub_size
                o = m.vm_to_off(base)
                if o is None:
                    continue
                ins = list(md.disasm(m.raw[o:o + self.auth_stub_size], base))
                tgt = self._stub_got(ins)
                if tgt:
                    sym = m.ptr_bind(tgt) or ('got_%x' % tgt)
                    self.auth_stubs[base] = sym

    def _stub_sel(self, ins):
        page = None
        for i in ins:
            if i.mnemonic == 'adrp':
                page = i.operands[1].imm
            elif i.mnemonic == 'ldr' and page is not None:
                if len(i.operands) > 1 and i.operands[1].type == CS_OP_MEM:
                    addr = page + i.operands[1].mem.disp
                    return self.sel_at(addr)
        return None

    def _stub_got(self, ins):
        page = None
        val = None
        for i in ins:
            if i.mnemonic == 'adrp':
                page = i.operands[1].imm
            elif i.mnemonic == 'add' and page is not None:
                if len(i.operands) > 2 and i.operands[2].type == CS_OP_IMM:
                    val = page + i.operands[2].imm
                    return val
        return val

    def sel_at(self, selref_vm):
        if selref_vm in self.selref_cache:
            return self.selref_cache[selref_vm]
        r = self.img.ptr(selref_vm)
        s = None
        if r and r[0] != 'bind':
            s = self.objc.str_at(r[1])
        self.selref_cache[selref_vm] = s
        return s


class Disasm:
    def __init__(self, img, stubs, objcimg):
        self.m = img
        self.stubs = stubs
        self.objc = objcimg
        self.md = Cs(CS_ARCH_ARM64, CS_MODE_ARM)
        self.md.detail = True
        self.all_imps = set()
        self.func_starts = []   # sorted, set by caller for exact boundaries

    def set_starts(self, starts):
        self.func_starts = sorted(starts)

    def next_start(self, vm):
        import bisect
        if not self.func_starts:
            return None
        i = bisect.bisect_right(self.func_starts, vm)
        if i < len(self.func_starts):
            return self.func_starts[i]
        return None

    def text_range(self):
        s = None
        for x in self.m.sections:
            if x.name == '__text':
                s = x
        return (s.addr, s.addr + s.size) if s else (0, 0)

    def func_range(self, start, limit=4000):
        """Linear sweep from start until a terminator that isn't b/cond-b."""
        lo, hi = self.text_range()
        o = self.m.vm_to_off(start)
        if o is None:
            return []
        end = min(hi, start + limit * 4)
        ns = self.next_start(start)
        if ns and ns < end:
            end = ns
        eo = self.m.vm_to_off(end)
        if eo is None:
            eo = min(len(self.m.raw), o + (end - start))
        ins = list(self.md.disasm(self.m.raw[o:eo], start))
        out = []
        for i in ins:
            if i.mnemonic == 'brk':
                continue          # PAC check failure path
            out.append(i)
            if i.mnemonic in ('ret', 'retab'):
                break
            if i.mnemonic in ('b', 'br', 'braa', 'braaz', 'blr'):
                break
        return out

    def classify_branch(self, ins):
        """Return ('objc', selector) / ('c', symbol) / ('local', target) / None."""
        if ins.mnemonic not in ('bl', 'b', 'braa', 'blr', 'br'):
            return None
        if not ins.operands:
            return None
        op = ins.operands[0]
        if op.type != CS_OP_IMM:
            return None
        tgt = op.imm
        if tgt in self.stubs.objc_stubs:
            return ('objc', self.stubs.objc_stubs[tgt])
        if tgt in self.stubs.auth_stubs:
            return ('c', self.stubs.auth_stubs[tgt])
        lo, hi = self.text_range()
        if lo <= tgt < hi:
            return ('local', tgt)
        return None


def disasm_func(dis, start):
    ins = dis.func_range(start)
    lines = []
    for i in ins:
        lines.append({'addr': i.address, 'mn': i.mnemonic, 'op': i.op_str,
                      'branch': dis.classify_branch(i)})
    return lines


if __name__ == '__main__':
    from objc import ObjCImage
    path = sys.argv[1]
    oi = ObjCImage(path)
    st = Stubs(oi.m, oi)
    print('objc stubs', len(st.objc_stubs), 'auth stubs', len(st.auth_stubs))
    items = list(st.objc_stubs.items())[:5]
    for k, v in items:
        print(hex(k), v)
    print('auth sample', list(st.auth_stubs.items())[:8])
