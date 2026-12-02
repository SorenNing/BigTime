#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""ObjC2 metadata extraction on top of macholib."""
import struct, json, sys, os
from macholib import (load, u8, u16, u32, i32, u64, i64, cstr)

# class_ro_t flag bits (low 3 bits of class_t.data)
RO_META = 0x1
RO_ROOT = 0x2
RO_HAS_CXX_DTOR = 0x10000
RO_HAS_CXX_IVARS = 0x20000

METHOD_LIST_FLAG_REL = 0x80000000
METHOD_LIST_FLAG_DIRECT = 0x40000000


class ObjCImage:
    def __init__(self, path):
        self.path = path
        self.m = load(path)
        self.m.parse_chained_fixups()
        self.m.parse_symtab()
        self.base = self.m.segments[0].vmaddr
        self.classes = {}
        self.categories = []
        self.protocols = {}
        self.selref_range = self._rng('__DATA_CONST', '__objc_selrefs') or self._rng('__DATA', '__objc_selrefs')
        self.methname_range = self._rng('__TEXT', '__objc_methname')
        self._sel_cache = {}

    def _rng(self, seg, sect):
        s = self.m.section(seg, sect)
        if s is None:
            return None
        return (s.addr, s.addr + s.size)

    def _in(self, rng, vm):
        return rng is not None and rng[0] <= vm < rng[1]

    # -------------------------------------------------------------- strings
    def str_at(self, vm):
        if vm is None:
            return None
        o = self.m.vm_to_off(vm)
        if o is None:
            return None
        return cstr(self.m.raw, o)

    def selname(self, entry_vm, name_off):
        """Resolve a relative method entry's name field (may be selref-indirect)."""
        target = entry_vm + name_off
        if target in self._sel_cache:
            return self._sel_cache[target]
        res = None
        if self._in(self.selref_range, target):
            r = self.m.ptr(target)
            if r:
                kind, val = r
                if kind != 'bind':
                    res = self.str_at(val)
                else:
                    res = val            # bound symbol name
        else:
            res = self.str_at(target)
        if res is None:
            # last resort: try reading the slot as a pointer anyway
            r = self.m.ptr(target)
            if r and r[0] != 'bind':
                res = self.str_at(r[1])
        self._sel_cache[target] = res
        return res

    # -------------------------------------------------------------- lists
    def read_method_list(self, vm, force_rel=None):
        """Return list of {name, types, imp_vm, entry_vm}."""
        if vm is None:
            return []
        h = self.m.read(vm, 8)
        if h is None:
            return []
        entsize_flags = u32(h, 0)
        count = u32(h, 4)
        if count > 100000:
            return []
        rel = bool(entsize_flags & METHOD_LIST_FLAG_REL) if force_rel is None else force_rel
        entsize = entsize_flags & 0xffff
        out = []
        if rel:
            step = entsize if 8 <= entsize <= 64 else 12
            if step < 12:
                step = 12
            for i in range(count):
                e_vm = vm + 8 + i * step
                eb = self.m.read(e_vm, 12)
                if eb is None:
                    break
                name_off = i32(eb, 0)
                types_off = i32(eb, 4)
                imp_off = i32(eb, 8)
                # Each field's offset is relative to THAT FIELD, not the entry.
                name = self.selname(e_vm, name_off)
                types = self.str_at(e_vm + 4 + types_off)
                imp = e_vm + 8 + imp_off
                out.append({'name': name, 'types': types, 'imp': imp,
                            'entry': e_vm, 'rel': True})
        else:
            step = entsize if 16 <= entsize <= 64 else 24
            for i in range(count):
                e_vm = vm + 8 + i * step
                eb = self.m.read(e_vm, 24)
                if eb is None:
                    break
                selp = self.m.ptr_vm(e_vm)
                typ = self.m.ptr_vm(e_vm + 8)
                imp = self.m.ptr_vm(e_vm + 16)
                name = self.str_at(selp) if selp else None
                types = self.str_at(typ) if typ else None
                out.append({'name': name, 'types': types, 'imp': imp,
                            'entry': e_vm, 'rel': False})
        return out

    def read_ivar_list(self, vm):
        if vm is None:
            return []
        h = self.m.read(vm, 8)
        if h is None:
            return []
        entsize = u32(h, 0) & 0xffff
        count = u32(h, 4)
        if count > 20000:
            return []
        step = entsize if entsize >= 32 else 32
        out = []
        for i in range(count):
            e_vm = vm + 8 + i * step
            eb = self.m.read(e_vm, 32)
            if eb is None:
                break
            off_ptr = self.m.ptr_vm(e_vm)
            name_ptr = self.m.ptr_vm(e_vm + 8)
            type_ptr = self.m.ptr_vm(e_vm + 16)
            align = u32(eb, 24)
            size = u32(eb, 28)
            offset = None
            if off_ptr:
                ob = self.m.read(off_ptr, 4)
                if ob:
                    offset = u32(ob, 0)
            if offset is None:
                offset = u32(eb, 0)   # some toolchains store inline
            out.append({'name': self.str_at(name_ptr),
                        'type': self.str_at(type_ptr),
                        'offset': offset, 'alignment': align, 'size': size,
                        'entry': e_vm})
        return out

    def read_property_list(self, vm):
        if vm is None:
            return []
        h = self.m.read(vm, 8)
        if h is None:
            return []
        entsize = u32(h, 0) & 0xffff
        count = u32(h, 4)
        if count > 20000:
            return []
        step = entsize if entsize >= 16 else 16
        out = []
        for i in range(count):
            e_vm = vm + 8 + i * step
            name_ptr = self.m.ptr_vm(e_vm)
            attr_ptr = self.m.ptr_vm(e_vm + 8)
            out.append({'name': self.str_at(name_ptr),
                        'attributes': self.str_at(attr_ptr),
                        'entry': e_vm})
        return out

    def read_protocol_list(self, vm):
        if vm is None:
            return []
        h = self.m.read(vm, 8)
        if h is None:
            return []
        count = u64(h, 0)
        if count > 20000:
            return []
        out = []
        for i in range(count):
            p = self.m.ptr_vm(vm + 8 + i * 8)
            out.append(self.read_protocol(p))
        return out

    def read_protocol(self, vm):
        if vm is None:
            return None
        # protocol_t: isa, name, protocols, instanceMethods, classMethods,
        #             optionalInstanceMethods, optionalClassMethods, instanceProperties,
        #             size, flags, extendedMethodTypes, demangledName, classProperties
        name_ptr = self.m.ptr_vm(vm + 8)
        protos_ptr = self.m.ptr_vm(vm + 16)
        im = self.m.ptr_vm(vm + 24)
        cm = self.m.ptr_vm(vm + 32)
        oim = self.m.ptr_vm(vm + 40)
        ocm = self.m.ptr_vm(vm + 48)
        ip = self.m.ptr_vm(vm + 56)
        name = self.str_at(name_ptr) or '?'
        d = {'name': name, 'vm': vm,
             'protocols': [p['name'] for p in (self.read_protocol_list(protos_ptr) or []) if p],
             'instanceMethods': self.read_method_list(im),
             'classMethods': self.read_method_list(cm),
             'optionalInstanceMethods': self.read_method_list(oim),
             'optionalClassMethods': self.read_method_list(ocm),
             'instanceProperties': self.read_property_list(ip)}
        return d

    def read_class_ro(self, ro_vm):
        b = self.m.read(ro_vm, 72)
        if b is None:
            return None
        flags = u32(b, 0)
        # Detect layout: iOS 15+ has reserved at +12 and ivarLayout at +16.
        instanceStart = u32(b, 4)
        instanceSize = u32(b, 8)
        name_ptr = self.m.ptr_vm(ro_vm + 24)
        baseMethods = self.m.ptr_vm(ro_vm + 32)
        baseProtocols = self.m.ptr_vm(ro_vm + 40)
        ivars = self.m.ptr_vm(ro_vm + 48)
        weakIvar = self.m.ptr_vm(ro_vm + 56)
        baseProps = self.m.ptr_vm(ro_vm + 64)
        return {'flags': flags, 'instanceStart': instanceStart,
                'instanceSize': instanceSize, 'name': self.str_at(name_ptr),
                'baseMethods': baseMethods, 'baseProtocols': baseProtocols,
                'ivars': ivars, 'weakIvarLayout': weakIvar, 'baseProperties': baseProps,
                'ro_vm': ro_vm}

    def read_class(self, cls_vm):
        b = self.m.read(cls_vm, 40)
        if b is None:
            return None
        isa = self.m.ptr_vm(cls_vm)
        supercls = self.m.ptr_vm(cls_vm + 8)
        data = self.m.ptr_vm(cls_vm + 32)
        if data is None:
            # data is a raw pointer with low flag bits
            o = self.m.vm_to_off(cls_vm + 32)
            if o is None:
                return None
            raw = u64(self.m.raw, o)
            data = raw & ~0x7
        name = self.m.symbol_name(cls_vm)
        # superclass may be an external bind (system class)
        if supercls is None:
            sym = self.m.ptr_bind(cls_vm + 8)
            if sym:
                if sym.startswith('_OBJC_CLASS_$_'):
                    sup_name = sym[len('_OBJC_CLASS_$_'):]
                elif sym.startswith('_OBJC_METACLASS_$_'):
                    sup_name = sym[len('_OBJC_METACLASS_$_'):]
                else:
                    sup_name = sym
                supercls = None
            else:
                sup_name = None
        else:
            sup_name = None
        ro = self.read_class_ro(data)
        if ro is None:
            return None
        if supercls:
            sup_ro = self.m.ptr_vm(supercls + 32)
            if sup_ro:
                sup_ro &= ~0x7
                sp = self.m.ptr_vm(sup_ro + 24)
                sup_name = self.str_at(sp)
            if sup_name is None:
                sup_name = self.m.symbol_name(supercls)
        # metaclass -> class methods
        class_methods = []
        isa_vm = isa
        if isa_vm:
            try:
                mro = self.m.ptr_vm(isa_vm + 32)
                if mro is None:
                    o = self.m.vm_to_off(isa_vm + 32)
                    if o is not None:
                        mro = u64(self.m.raw, o) & ~0x7
                if mro:
                    mro = mro & ~0x7
                    mh = self.m.read(mro, 72)
                    if mh:
                        m_methods = self.m.ptr_vm(mro + 32)
                        class_methods = self.read_method_list(m_methods)
            except Exception:
                pass
        return {
            'vm': cls_vm, 'name': ro['name'] or name,
            'classMethods': class_methods,
            'superclass_vm': supercls, 'superclass': sup_name,
            'ro': ro,
            'isMeta': bool(data & 0x1) if data else False,
            'instanceSize': ro['instanceSize'],
            'instanceStart': ro['instanceStart'],
            'methods': self.read_method_list(ro['baseMethods']),
            'ivars': self.read_ivar_list(ro['ivars']),
            'properties': self.read_property_list(ro['baseProperties']),
            'protocols': [p['name'] for p in (self.read_protocol_list(ro['baseProtocols']) or []) if p],
        }

    def read_category(self, cat_vm):
        b = self.m.read(cat_vm, 56)
        if b is None:
            return None
        name_ptr = self.m.ptr_vm(cat_vm)
        cls = self.m.ptr_vm(cat_vm + 8)
        im = self.m.ptr_vm(cat_vm + 16)
        cm = self.m.ptr_vm(cat_vm + 24)
        protos = self.m.ptr_vm(cat_vm + 32)
        ip = self.m.ptr_vm(cat_vm + 40)
        cp = self.m.ptr_vm(cat_vm + 48)
        cls_name = None
        if cls:
            ro = self.m.ptr_vm(cls + 32)
            if ro:
                cls_name = self.str_at(self.m.ptr_vm((ro & ~0x7) + 24))
            if cls_name is None:
                cls_name = self.m.symbol_name(cls)
        return {
            'name': self.str_at(name_ptr), 'class': cls_name, 'class_vm': cls,
            'instanceMethods': self.read_method_list(im),
            'classMethods': self.read_method_list(cm),
            'protocols': [p['name'] for p in (self.read_protocol_list(protos) or []) if p],
            'instanceProperties': self.read_property_list(ip),
            'classProperties': self.read_property_list(cp),
        }

    # -------------------------------------------------------------- top level
    def collect(self):
        m = self.m
        out = {'path': os.path.basename(self.path), 'base': self.base,
               'cpu': m.cpu, 'subtype': m.subtype, 'classes': [],
               'categories': [], 'protocols': [], 'selrefs': [], 'stubs': []}

        cs = m.section('__DATA_CONST', '__objc_classlist') or m.section('__DATA', '__objc_classlist')
        if cs:
            n = cs.size // 8
            for i in range(n):
                p = m.ptr_vm(cs.addr + i * 8)
                if not p:
                    continue
                c = self.read_class(p)
                if c:
                    out['classes'].append(c)

        cats = m.section('__DATA_CONST', '__objc_catlist') or m.section('__DATA', '__objc_catlist')
        if cats:
            for i in range(cats.size // 8):
                p = m.ptr_vm(cats.addr + i * 8)
                if p:
                    c = self.read_category(p)
                    if c:
                        out['categories'].append(c)

        prots = m.section('__DATA_CONST', '__objc_protolist') or m.section('__DATA', '__objc_protolist')
        if prots:
            for i in range(prots.size // 8):
                p = m.ptr_vm(prots.addr + i * 8)
                if p:
                    pr = self.read_protocol(p)
                    if pr:
                        out['protocols'].append(pr)

        # selrefs table (vmaddr -> selector string)
        if self.selref_range:
            n = (self.selref_range[1] - self.selref_range[0]) // 8
            for i in range(min(n, 200000)):
                vm = self.selref_range[0] + i * 8
                r = m.ptr(vm)
                if r and r[0] != 'bind':
                    s = self.str_at(r[1])
                    if s:
                        out['selrefs'].append({'vm': vm, 'name': s})

        # __objc_stubs
        st = m.section('__TEXT', '__objc_stubs')
        if st:
            out['stub_section'] = {'addr': st.addr, 'size': st.size,
                                   'reserved1': st.reserved1}
        return out


if __name__ == '__main__':
    img = ObjCImage(sys.argv[1])
    d = img.collect()
    print(json.dumps(d, ensure_ascii=False, default=str)[:4000])
    print('classes:', len(d['classes']),
          'methods:', sum(len(c['methods']) for c in d['classes']))
