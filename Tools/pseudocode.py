#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""Pseudo-code recovery: register dataflow over a linear sweep."""
import sys, os, json
from capstone import Cs, CS_ARCH_ARM64, CS_MODE_ARM, CS_OP_IMM, CS_OP_REG, CS_OP_MEM
from capstone.arm64 import *

from macholib import load, u32, u64, i32

# expression kinds: tuples
# ('self',) ('arg', n) ('obj', desc) ('const', int) ('float', f)
# ('str', s) ('class', n) ('sel', n) ('addr', vm) ('page', vm)
# ('ivar', desc, off) ('call', desc) ('unk',) ('stack', off) ('ptr', vm)

def fmt(e):
    if e is None:
        return '?'
    k = e[0]
    if k == 'self':  return 'self'
    if k == 'arg':   return 'arg%d' % e[1]
    if k == 'obj':   return e[1]
    if k == 'const': return str(e[1])
    if k == 'float': return ('%g' % e[1])
    if k == 'str':   return '@' + json.dumps(e[1], ensure_ascii=False)
    if k == 'class': return '[%s class]' % e[1]
    if k == 'sel':   return '@selector(%s)' % e[1]
    if k == 'addr':  return '%#x' % e[1]
    if k == 'ivar':  return '(%s)->%s' % (e[1], e[2])
    if k == 'call':  return e[1]
    if k == 'stack': return 'sp+%#x' % e[1]
    if k == 'ptr':   return '*%#x' % e[1]
    if k == 'unk':   return e[1] if len(e) > 1 else '?'
    return str(e)


class Emu:
    def __init__(self, dis, res, stubs, objc, is_method, argc=0):
        self.argc = argc
        self._lastflag = None
        self.dis = dis
        self.res = res
        self.stubs = stubs
        self.objc = objc
        self.regs = {}
        self.stack = {}
        self.out = []
        self.is_method = is_method
        self.tmp = 0
        self.ret = None

    def newtmp(self, p='t'):
        self.tmp += 1
        return '%s%d' % (p, self.tmp)

    def emit(self, s):
        if not self.out or self.out[-1] != s:
            self.out.append(s)

    def rn(self, reg):
        try:
            return reg
        except Exception:
            return None

    def reg(self, name):
        return self.regs.get(name)

    # -------------------------------------------------- instruction handlers
    def run(self, start, maxins=4000):
        ins = self.dis.func_range(start, maxins)
        self.regs['x0'] = ('self',) if self.is_method else ('arg', 0)
        for n in range(1, 8):
            self.regs['x%d' % n] = None
        if self.is_method:
            self.regs['x1'] = ('sel', '_cmd')
            for n in range(2, 2 + self.argc):
                self.regs['x%d' % n] = ('arg', n - 1)
        else:
            for n in range(1, min(8, self.argc + 1)):
                self.regs['x%d' % n] = ('arg', n)
        for i in ins:
            try:
                self.step(i)
            except Exception as ex:
                self.emit('// <decode error at %#x: %s>' % (i.address, ex))
        return self.out

    def step(self, i):
        mn = i.mnemonic
        ops = i.operands
        # PAC epilogue check sequence - not source-level logic
        if mn == 'eor' and i.op_str.startswith('x16, x30, x30'):
            return
        if mn == 'tbz' and i.op_str.startswith('x16, #0x3e'):
            return
        if mn == 'adrp':
            self.regs[self.regname(ops[0])] = ('page', ops[1].imm)
            return
        if mn == 'add':
            self._add(ops)
            return
        if mn == 'sub':
            self._sub(ops)
            return
        if mn in ('mov', 'movz', 'movk', 'movn'):
            self._mov(i, ops)
            return
        if mn in ('ldr', 'ldur', 'ldrb', 'ldrh', 'ldrsw', 'ldrsb', 'ldrsh'):
            self._ldr(i, ops)
            return
        if mn in ('str', 'stur', 'strb', 'strh'):
            self._str(i, ops)
            return
        if mn in ('stp', 'stnp'):
            self._stp(i, ops)
            return
        if mn in ('ldp', 'ldnp'):
            self._ldp(i, ops)
            return
        if mn in ('fmov', 'fadd', 'fsub', 'fmul', 'fdiv', 'fabs', 'fneg', 'fcmp'):
            self._float(i)
            return
        if mn in ('bl', 'b', 'blr', 'braa', 'braaz', 'blraa', 'blraaz'):
            self._call(i)
            return
        if mn in ('cbz', 'cbnz', 'tbz', 'tbnz'):
            self._cond(i)
            return
        if mn in ('cmp', 'cmn', 'tst'):
            self._cmp(i)
            return
        if mn.startswith('b.'):
            self.emit('if (%s) goto %#x;' % (self._lastflag or 'cond', i.operands[0].imm))
            return
        if mn in ('ret', 'retab'):
            if self.ret:
                self.emit('return %s;' % self.ret)
            else:
                self.emit('return;')
            return
        if mn == 'eor' and 'x16, x30, x30' in i.op_str:
            return
        if mn == 'tbz' and 'x16' in i.op_str:
            return
        if mn == 'brk':
            return
        if mn in ('sxtw', 'uxtw', 'sxtb', 'uxtb', 'sxth', 'uxth', 'mul', 'madd', 'and', 'orr', 'eor', 'lsl', 'lsr', 'asr', 'csel', 'cset', 'neg', 'mvn', 'ubfx', 'sbfx', 'extr', 'smull', 'umull'):
            self._alu(i)
            return

    def regname(self, o):
        if isinstance(o, int):
            nm = self.dis.md.reg_name(o) or 'x?'
        else:
            nm = self.dis.md.reg_name(o.reg) or 'x?'
        if nm.startswith('w') and nm[1:].isdigit():
            return 'x' + nm[1:]
        if nm.startswith('b') and nm[1:].isdigit():
            return 'x' + nm[1:]
        if nm in ('fp',): return 'x29'
        if nm in ('lr',): return 'x30'
        if nm in ('sp',): return 'sp'
        return nm

    def _add(self, ops):
        if len(ops) < 3:
            return
        d = self.regname(ops[0])
        if ops[1].type == CS_OP_REG and ops[2].type == CS_OP_IMM:
            s = self.regname(ops[1])
            base = self.reg(s)
            if base and base[0] == 'page':
                vm = base[1] + ops[2].imm
                self.regs[d] = self.resolve(vm)
            elif base and base[0] == 'addr':
                self.regs[d] = ('addr', base[1] + ops[2].imm)
            elif s == 'sp':
                self.regs[d] = ('stack', ops[2].imm)
            elif base and base[0] == 'stack':
                self.regs[d] = ('stack', base[1] + ops[2].imm)
            elif base and base[0] == 'ivar':
                self.regs[d] = ('ivar', base[1], '%s+%#x' % (base[2], ops[2].imm))
            elif base and base[0] == 'const':
                self.regs[d] = ('const', base[1] + ops[2].imm)
            else:
                self.regs[d] = ('unk', '%s+%d' % (fmt(base), ops[2].imm))

    def _sub(self, ops):
        d = self.regname(ops[0])
        if ops[1].type == CS_OP_REG and ops[2].type == CS_OP_IMM:
            if self.regname(ops[1]) == 'sp':
                self.emit('// sp -= %#x' % ops[2].imm)
                return
            base = self.reg(self.regname(ops[1]))
            if base and base[0] == 'const':
                self.regs[d] = ('const', base[1] - ops[2].imm)

    def _mov(self, i, ops):
        if len(ops) < 2:
            return
        d = self.regname(ops[0])
        if ops[1].type == CS_OP_IMM:
            self.regs[d] = ('const', ops[1].imm)
            return
        if ops[1].type == CS_OP_REG:
            s = self.regname(ops[1])
            self.regs[d] = self.reg(s)
            return

    def _ldr(self, i, ops):
        if len(ops) < 2 or ops[1].type != CS_OP_MEM:
            return
        d = self.regname(ops[0])
        m = ops[1].mem
        base = self.regname(m.base) if m.base else 'x?'
        disp = m.disp
        b = self.reg(base)
        if b and b[0] == 'page':
            vm = b[1] + disp
            self.regs[d] = self.resolve(vm)
            return
        if b and b[0] == 'addr':
            vm = b[1] + disp
            self.regs[d] = self.resolve(vm)
            return
        if base == 'sp':
            self.regs[d] = self.stack.get(disp, ('unk', 'sp+%#x' % disp))
            return
        if base == 'x29':
            self.regs[d] = self.stack.get('fp%+d' % disp, ('unk', 'fp%+d' % disp))
            return
        if b and b[0] == 'stack':
            self.regs[d] = self.stack.get(b[1] + disp, ('unk', 'sp+%#x' % (b[1] + disp)))
            return
        if b and b[0] in ('self', 'obj', 'arg', 'call'):
            self.regs[d] = ('ivar', fmt(b), '%#x' % disp)
            return
        if b and b[0] == 'ivar':
            self.regs[d] = ('ivar', b[1], '%s/%#x' % (b[2], disp))
            return
        if b and b[0] == 'ptr':
            self.regs[d] = ('ptr', b[1] + disp)
            return
        if b:
            self.regs[d] = ('mem', fmt(b), disp)
            return
        self.regs[d] = ('unk', 'mem')

    def resolve(self, vm):
        mm = self.res.meaning(vm)
        if mm is None:
            p = self.dis.m.ptr_vm(vm)
            if p:
                return ('ptr', p)
            return ('addr', vm)
        k, v = mm
        if k == 'cfstring':
            return ('str', v)
        if k == 'classref':
            return ('class', v)
        if k == 'selref':
            return ('sel', v)
        if k == 'cstring':
            return ('str', v)
        if k in ('methname', 'classname', 'methtype'):
            return ('str', v)
        if k == 'const':
            return ('const', 0)
        if k == 'ptr':
            return ('ptr', v)
        return ('addr', vm)

    def _str(self, i, ops):
        if len(ops) < 2 or ops[1].type != CS_OP_MEM:
            return
        m = ops[1].mem
        s = self.reg(self.regname(ops[0]))
        base = self.regname(m.base) if m.base else None
        if base == 'sp':
            self.stack[m.disp] = s
        elif base == 'x29':
            self.stack['fp%+d' % m.disp] = s

    def _stp(self, i, ops):
        if len(ops) < 2 or ops[1].type != CS_OP_MEM:
            return
        m = ops[1].mem
        base = self.regname(m.base) if m.base else None
        r1 = self.reg(self.regname(ops[0]))
        r2 = self.reg(self.regname(ops[1])) if len(ops) > 1 else None
        if base == 'sp':
            self.stack[m.disp] = r1
            self.stack[m.disp + 8] = r2
        elif base == 'x29':
            self.stack['fp%+d' % m.disp] = r1
            self.stack['fp%+d' % (m.disp + 8)] = r2
        self._spadjust(i, m)

    def _ldp(self, i, ops):
        if len(ops) < 3 or ops[1].type != CS_OP_MEM:
            return
        m = ops[1].mem
        base = self.regname(m.base) if m.base else None
        d1 = self.regname(ops[0])
        d2 = self.regname(ops[1])
        key1 = key2 = None
        if base == 'sp':
            key1, key2 = m.disp, m.disp + 8
        elif base == 'x29':
            key1, key2 = 'fp%+d' % m.disp, 'fp%+d' % (m.disp + 8)
        if key1 is not None:
            self.regs[d1] = self.stack.get(key1, self.regs.get(d1))
            self.regs[d2] = self.stack.get(key2, self.regs.get(d2))
        self._spadjust(i, m)

    def _spadjust(self, i, m):
        # writeback forms: [sp, #-N]!  or [sp], #N
        if ']!' in i.op_str or (']' in i.op_str and ', #' in i.op_str):
            pass

    def _float(self, i):
        d = self.regname(i.operands[0])
        if i.mnemonic == 'fmov' and len(i.operands) > 1 and i.operands[1].type == CS_OP_IMM:
            self.regs[d] = ('float', float(i.operands[1].imm))
        elif i.mnemonic == 'fmov' and len(i.operands) > 1 and i.operands[1].type == CS_OP_REG:
            self.regs[d] = self.reg(self.regname(i.operands[1]))

    def _cmp(self, i):
        a = fmt(self.reg(self.regname(i.operands[0]))) if i.operands else '?'
        b = fmt(self.reg(self.regname(i.operands[1]))) if len(i.operands) > 1 else '0'
        self._lastflag = 'cmp(%s, %s)' % (a, b)

    def _cond(self, i):
        r = fmt(self.reg(self.regname(i.operands[0]))) if i.operands else '?'
        tgt = i.operands[-1].imm if i.operands else 0
        if i.mnemonic == 'cbz':
            self.emit('if (%s == 0) goto %#x;' % (r, tgt))
        elif i.mnemonic == 'cbnz':
            self.emit('if (%s != 0) goto %#x;' % (r, tgt))
        else:
            self.emit('if (bitfield(%s)) goto %#x;' % (r, tgt))

    def _alu(self, i):
        d = self.regname(i.operands[0])
        if len(i.operands) >= 3 and i.operands[1].type == CS_OP_REG:
            a = fmt(self.reg(self.regname(i.operands[1])))
            if i.operands[2].type == CS_OP_REG:
                b = fmt(self.reg(self.regname(i.operands[2])))
            elif i.operands[2].type == CS_OP_IMM:
                b = str(i.operands[2].imm)
            else:
                b = '?'
            self.regs[d] = ('unk', '(%s %s %s)' % (a, i.mnemonic, b))

    def deref(self, e):
        if e and e[0] == 'page':
            return self.resolve(e[1])
        return e

    def _call(self, i):
        br = self.dis.classify_branch(i)
        for r in list(self.regs):
            self.regs[r] = self.deref(self.regs[r])
        tail = i.mnemonic in ('b', 'braa', 'braaz')
        if br is None:
            if not tail:
                self.emit('// call %s' % i.op_str)
            return
        kind = br[0]
        if kind == 'objc':
            recv = fmt(self.reg('x0'))
            args = []
            for n in range(2, 8):
                v = self.reg('x%d' % n)
                args.append(fmt(v) if v else '?')
            while args and args[-1] == '?':
                args.pop()
            sel = br[1]
            parts = sel.split(':')
            if len(parts) == 1:
                expr = '[%s %s]' % (recv, sel)
            else:
                segs = []
                ai = 0
                for p in parts[:-1]:
                    segs.append('%s:%s' % (p, args[ai] if ai < len(args) else '?'))
                    ai += 1
                expr = '[%s %s]' % (recv, ''.join(segs))
            if tail:
                self.ret = expr
                self.emit('return %s;' % expr)
            else:
                tmp = self.newtmp()
                self.emit('%s = %s;' % (tmp, expr))
                self.regs['x0'] = ('call', tmp)
        elif kind == 'c':
            sym = br[1]
            args = []
            for n in range(0, 8):
                v = self.reg('x%d' % n)
                if v and v[0] == 'sel':
                    break
                args.append(fmt(v) if v else '?')
            while args and args[-1] == '?':
                args.pop()
            if sym in ('_objc_retain', '_objc_release', '_objc_retainAutoreleasedReturnValue',
                       '_objc_storeStrong', '_objc_autoreleaseReturnValue', '_objc_autorelease',
                       '_objc_retainAutorelease', '_objc_retainBlock', '_objc_begin_catch',
                       '_objc_end_catch', '_objc_sync_enter', '_objc_sync_exit',
                       '_swift_retain', '_swift_release'):
                return
            if tail:
                self.ret = '%s(%s)' % (sym.lstrip('_'), ', '.join(args))
                self.emit('return %s(%s);' % (sym.lstrip('_'), ', '.join(args)))
            else:
                tmp = self.newtmp()
                self.emit('%s = %s(%s);' % (tmp, sym.lstrip('_'), ', '.join(args)))
                self.regs['x0'] = ('call', tmp)
        elif kind == 'local':
            args = []
            for n in range(0, 8):
                v = self.reg('x%d' % n)
                if v and v[0] == 'sel':
                    break
                args.append(fmt(v) if v else '?')
            while args and args[-1] == '?':
                args.pop()
            if tail:
                self.ret = 'sub_%x(%s)' % (br[1], ', '.join(args))
                self.emit('return sub_%x(%s);' % (br[1], ', '.join(args)))
            else:
                tmp = self.newtmp()
                self.emit('%s = sub_%x(%s);' % (tmp, br[1], ', '.join(args)))
                self.regs['x0'] = ('call', tmp)


def recover(dis, res, stubs, objc, start, is_method, argc=0):
    e = Emu(dis, res, stubs, objc, is_method, argc)
    stmts = e.run(start)
    return stmts


if __name__ == '__main__':
    sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
    from objc import ObjCImage
    from disasm import Stubs, Disasm
    from annotate import Resolver
    oi = ObjCImage(sys.argv[1])
    st = Stubs(oi.m, oi)
    dis = Disasm(oi.m, st, oi)
    res = Resolver(oi.m, oi)
    from export_all import collect_func_entries
    starts, imps, _ = collect_func_entries(oi, st, dis)
    dis.set_starts(starts)
    target = int(sys.argv[2], 0)
    for s in recover(dis, res, st, oi, target, True):
        print(s)
