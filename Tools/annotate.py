#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""Address -> meaning resolver + disassembly annotator."""
import sys, struct, json
from capstone import Cs, CS_ARCH_ARM64, CS_MODE_ARM, CS_OP_IMM, CS_OP_REG, CS_OP_MEM
from macholib import load, u32, u64, i32, u16, cstr

class Resolver:
    def __init__(self, img, objcimg):
        self.m = img
        self.objc = objcimg
        self.ranges = {}
        for s in img.sections:
            self.ranges[(s.segname, s.name)] = (s.addr, s.addr + s.size)
        self.cf_cache = {}
        self.classref_map = {}
        self.selref_map = {}
        self._build_classrefs()
        self._build_selrefs()

    def in_(self, key, vm):
        r = self.ranges.get(key)
        return r and r[0] <= vm < r[1]

    def _build_classrefs(self):
        for seg in ('__DATA_CONST', '__DATA'):
            r = self.ranges.get((seg, '__objc_classrefs'))
            if not r:
                continue
            n = (r[1] - r[0]) // 8
            for i in range(n):
                vm = r[0] + i * 8
                sym = self.m.ptr_bind(vm)
                if sym:
                    nm = sym
                    for pre in ('_OBJC_CLASS_$_', '_OBJC_METACLASS_$_'):
                        if nm.startswith(pre):
                            nm = nm[len(pre):]
                    self.classref_map[vm] = nm
                else:
                    p = self.m.ptr_vm(vm)
                    if p:
                        self.classref_map[vm] = self.object_class_name(p)

    def _build_selrefs(self):
        for seg in ('__DATA_CONST', '__DATA'):
            r = self.ranges.get((seg, '__objc_selrefs'))
            if not r:
                continue
            n = (r[1] - r[0]) // 8
            for i in range(n):
                vm = r[0] + i * 8
                p = self.m.ptr_vm(vm)
                if p:
                    s = self.objc.str_at(p)
                    if s:
                        self.selref_map[vm] = s

    def object_class_name(self, cls_vm):
        try:
            ro = self.m.ptr_vm(cls_vm + 32)
            if ro is None:
                o = self.m.vm_to_off(cls_vm + 32)
                if o is not None:
                    ro = u64(self.m.raw, o) & ~0x7
            if ro:
                np_ = self.m.ptr_vm((ro & ~0x7) + 24)
                if np_:
                    return self.objc.str_at(np_)
        except Exception:
            pass
        return None

    def cfstring(self, vm):
        if vm in self.cf_cache:
            return self.cf_cache[vm]
        res = None
        b = self.m.read(vm, 32)
        if b:
            flags = u32(b, 8)
            length = u32(b, 12)
            if flags & 0x20:  # inline (Mac only)
                res = None
            else:
                p = self.m.ptr_vm(vm + 16)
                if p:
                    if self.in_(('__TEXT', '__cstring'), p) or self.in_(('__TEXT', '__objc_methname'), p):
                        res = self.objc.str_at(p)
                    elif self.in_(('__TEXT', '__ustring'), p):
                        o = self.m.vm_to_off(p)
                        if o:
                            try:
                                res = self.m.raw[o:o + length * 2].decode('utf-16-le', 'replace')
                            except Exception:
                                res = None
                    elif self.in_(('__DATA', '__data'), p) or self.in_(('__DATA_CONST', '__const'), p):
                        res = self.objc.str_at(p)
                    elif p < 0x400000 and length < 4000:
                        res = self.objc.str_at(p)
        self.cf_cache[vm] = res
        return res

    def meaning(self, vm):
        """Describe what lives at vm."""
        if vm is None:
            return None
        if vm in self.classref_map:
            return ('classref', self.classref_map[vm])
        if vm in self.selref_map:
            return ('selref', self.selref_map[vm])
        for seg in ('__DATA_CONST', '__DATA'):
            k = (seg, '__objc_selrefs')
            if self.in_(k, vm):
                p = self.m.ptr_vm(vm)
                s = self.objc.str_at(p) if p else None
                self.selref_map[vm] = s
                return ('selref', s)
        for seg in ('__DATA_CONST', '__DATA'):
            k = (seg, '__objc_classrefs')
            if self.in_(k, vm):
                sym = self.m.ptr_bind(vm)
                nm = None
                if sym:
                    for pre in ('_OBJC_CLASS_$_', '_OBJC_METACLASS_$_'):
                        if sym.startswith(pre):
                            nm = sym[len(pre):]
                    if nm is None:
                        nm = sym
                self.classref_map[vm] = nm
                return ('classref', nm)
        for seg in ('__DATA_CONST', '__DATA'):
            if self.in_((seg, '__cfstring'), vm):
                return ('cfstring', self.cfstring(vm))
        if self.in_(('__TEXT', '__objc_methname'), vm):
            return ('methname', self.objc.str_at(vm))
        if self.in_(('__TEXT', '__objc_classname'), vm):
            return ('classname', self.objc.str_at(vm))
        if self.in_(('__TEXT', '__cstring'), vm):
            return ('cstring', self.objc.str_at(vm))
        if self.in_(('__TEXT', '__objc_methtype'), vm):
            return ('methtype', self.objc.str_at(vm))
        if self.in_(('__DATA', '__objc_ivar'), vm):
            return ('ivar', self.objc.str_at(vm))
        if self.in_(('__DATA_CONST', '__const'), vm) or self.in_(('__TEXT', '__const'), vm):
            b = self.m.read(vm, 8)
            if b:
                d = struct.unpack('<d', b)[0]
                f = struct.unpack('<f', b[:4])[0]
                out = []
                if abs(d) > 1e-300 and abs(d) < 1e300 and d == d:
                    out.append('double %g' % d)
                if f == f and f != 0:
                    out.append('float %g' % f)
                return ('const', out)
        b = self.m.read(vm, 8)
        if b:
            v = u64(b, 0)
            if 0 < v < 0x400000:
                return ('ptr', v)
        return None


def annotate_func(dis, res, start, maxins=2000):
    ins = dis.func_range(start, maxins)
    lines = []
    pending_page = {}
    for i in ins:
        note = ''
        mn, op = i.mnemonic, i.op_str
        # adrp page tracking for comment on add/ldr
        if mn == 'adrp' and i.operands and i.operands[0].type == CS_OP_REG \
                and len(i.operands) > 1 and i.operands[1].type == CS_OP_IMM:
            pending_page[i.operands[0].reg] = i.operands[1].imm
        elif mn == 'add' and len(i.operands) == 3 and i.operands[0].type == CS_OP_REG \
                and i.operands[1].type == CS_OP_REG and i.operands[2].type == CS_OP_IMM:
            base = pending_page.get(i.operands[1].reg)
            if base is not None:
                vm = base + i.operands[2].imm
                mm = res.meaning(vm)
                if mm:
                    note = fmt_meaning(mm, vm)
        elif mn in ('ldr', 'ldrb', 'ldrh', 'ldrsw') and len(i.operands) >= 2 \
                and i.operands[1].type == CS_OP_MEM:
            base_reg = i.operands[1].mem.base
            disp = i.operands[1].mem.disp
            base = pending_page.get(base_reg)
            if base is not None:
                vm = base + disp
                mm = res.meaning(vm)
                if mm:
                    note = fmt_meaning(mm, vm)
            elif base_reg == 0x1f0000 or base_reg == 0:  # invalid
                pass
        elif mn in ('bl', 'b') and i.operands and i.operands[0].type == CS_OP_IMM:
            br = dis.classify_branch(i)
            if br:
                if br[0] == 'objc':
                    note = 'objc_msgSend -> %s' % br[1]
                elif br[0] == 'c':
                    note = 'CALL %s' % br[1]
                elif br[0] == 'local':
                    note = '-> %#x' % br[1]
        lines.append({'addr': i.address, 'mn': mn, 'op': op, 'note': note, 'raw': i.bytes.hex()})
    return lines


def fmt_meaning(mm, vm):
    kind, val = mm
    if kind == 'cfstring':
        return 'CFSTR "%s" @%#x' % (val, vm)
    if kind == 'classref':
        return 'class %s @%#x' % (val, vm)
    if kind == 'selref':
        return 'sel @selector(%s) @%#x' % (val, vm)
    if kind == 'cstring':
        return 'cstr "%s" @%#x' % (val, vm)
    if kind == 'methname':
        return 'name "%s" @%#x' % (val, vm)
    if kind == 'classname':
        return 'classname "%s" @%#x' % (val, vm)
    if kind == 'methtype':
        return 'type "%s" @%#x' % (val, vm)
    if kind == 'ivar':
        return 'ivar "%s" @%#x' % (val, vm)
    if kind == 'const':
        return 'const %s @%#x' % (' / '.join(val), vm)
    if kind == 'ptr':
        return 'ptr %#x @%#x' % (val, vm)
    return '%s' % (mm,)
