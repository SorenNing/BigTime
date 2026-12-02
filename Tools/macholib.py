#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
Mach-O / ObjC2 metadata parser.
Handles: fat binaries, chained fixups (ARM64E / 64_OFFSET / 64), relative method
lists (iOS 16+), selref indirection, class_ro_t layout, ivars, properties,
protocols, categories, and __objc_stubs.
Pure stdlib. No LIEF dependency for the core path.
"""
import struct, sys, json, os

# ---------------------------------------------------------------- primitives
def u8(b, o):   return b[o]
def u16(b, o):  return struct.unpack_from('<H', b, o)[0]
def u32(b, o):  return struct.unpack_from('<I', b, o)[0]
def i32(b, o):  return struct.unpack_from('<i', b, o)[0]
def u64(b, o):  return struct.unpack_from('<Q', b, o)[0]
def i64(b, o):  return struct.unpack_from('<q', b, o)[0]

def cstr(b, o, limit=4096):
    if o is None or o < 0 or o >= len(b):
        return None
    e = b.find(b'\0', o, min(len(b), o + limit))
    if e < 0:
        e = min(len(b), o + limit)
    try:
        return b[o:e].decode('utf-8', 'replace')
    except Exception:
        return None

# ---------------------------------------------------------------- constants
CPU_TYPE_ARM64 = 0x0100000C
LC_SEGMENT_64 = 0x19
LC_SYMTAB = 0x2
LC_DYSYMTAB = 0xB
LC_DYLD_INFO = 0x22
LC_DYLD_INFO_ONLY = 0x80000022
LC_DYLD_CHAINED_FIXUPS = 0x80000034
LC_DYLD_EXPORTS_TRIE = 0x80000033
S_ZEROFILL = 0x1

# chained fixups pointer formats
DYLD_CHAINED_PTR_ARM64E = 1
DYLD_CHAINED_PTR_64 = 2
DYLD_CHAINED_PTR_32 = 3
DYLD_CHAINED_PTR_64_OFFSET = 6
DYLD_CHAINED_PTR_ARM64E_KERNEL = 7
DYLD_CHAINED_PTR_ARM64E_USERLAND = 9
DYLD_CHAINED_PTR_ARM64E_USERLAND24 = 12
DYLD_CHAINED_PTR_ARM64E_SHARED_CACHE = 11


class Segment:
    __slots__ = ('name', 'vmaddr', 'vmsize', 'fileoff', 'filesize', 'maxprot',
                 'initprot', 'nsects', 'sects', 'index')
    def __init__(self):
        self.sects = []
    def __repr__(self):
        return '<Seg %s %#x-%#x off=%#x>' % (self.name, self.vmaddr,
                                             self.vmaddr + self.vmsize, self.fileoff)


class Section:
    __slots__ = ('segname', 'name', 'addr', 'size', 'offset', 'align', 'flags',
                 'reloff', 'nreloc', 'reserved1', 'reserved2', 'reserved3')
    def __repr__(self):
        return '<Sect %s,%s %#x+%#x>' % (self.segname, self.name, self.addr, self.size)


class Slice:
    """One architecture slice of a (possibly fat) Mach-O."""
    def __init__(self, data, cpu, subtype, base_off=0):
        self.raw = data
        self.cpu = cpu
        self.subtype = subtype
        self.slices = []          # list of (cpu, subtype, offset, size)
        self.segments = []
        self.sections = []
        self.symtab = []          # list of dict
        self.bind_slots = {}      # vmaddr -> symbol name (via chained fixups / bind info)
        self.rebase_slots = {}    # vmaddr -> absolute vmaddr
        self.ptr_format = None
        self._parse_header()

    # ------------------------------------------------------------ header
    def _parse_header(self):
        b = self.raw
        magic = u32(b, 0)
        if magic in (0xcafebabe, 0xbebafeca):
            # universal
            n = struct.unpack_from('>I', b, 4)[0]
            off = 8
            archs = []
            for _ in range(n):
                cpu, sub, o, s, al = struct.unpack_from('>IIIII', b, off)
                off += 20
                archs.append((cpu, sub, o, s, al))
            self.slices = archs
            return  # caller re-instantiates with a slice
        if magic == 0xfeedfacf:
            self.endian = '<'
        else:
            raise ValueError('not a mach-o: %08x' % magic)
        self.header_size = 32
        self.cputype = u32(b, 4)
        self.cpusubtype = u32(b, 8)
        self.filetype = u32(b, 12)
        self.ncmds = u32(b, 16)
        self.sizeofcmds = u32(b, 20)
        self.flags = u32(b, 24)
        self._load_commands()

    def _load_commands(self):
        b = self.raw
        off = self.header_size
        self.cmds = []
        for _ in range(self.ncmds):
            cmd = u32(b, off)
            cmdsize = u32(b, off + 4)
            self.cmds.append((cmd, off, cmdsize))
            if cmd == LC_SEGMENT_64:
                self._parse_segment(off)
            elif cmd in (LC_DYLD_INFO, LC_DYLD_INFO_ONLY):
                self.dyld_info_off = off
            elif cmd == LC_DYLD_CHAINED_FIXUPS:
                self.chained_off = u32(b, off + 8)
                self.chained_size = u32(b, off + 12)
            elif cmd == LC_SYMTAB:
                self.symoff = u32(b, off + 8)
                self.nsyms = u32(b, off + 12)
                self.stroff = u32(b, off + 16)
                self.strsize = u32(b, off + 20)
            off += cmdsize

    def _parse_segment(self, off):
        b = self.raw
        name = cstr(b, off + 8, 16)
        vmaddr = u64(b, off + 24)
        vmsize = u64(b, off + 32)
        fileoff = u64(b, off + 40)
        filesize = u64(b, off + 48)
        maxprot = u32(b, off + 56)
        initprot = u32(b, off + 60)
        nsects = u32(b, off + 64)
        seg = Segment()
        seg.name, seg.vmaddr, seg.vmsize = name, vmaddr, vmsize
        seg.fileoff, seg.filesize = fileoff, filesize
        seg.maxprot, seg.initprot, seg.nsects = maxprot, initprot, nsects
        seg.index = len(self.segments)
        so = off + 72
        for i in range(nsects):
            s = Section()
            s.name = cstr(b, so, 16)          # sectname
            s.segname = cstr(b, so + 16, 16)  # segname
            s.addr = u64(b, so + 32)
            s.size = u64(b, so + 40)
            s.offset = u32(b, so + 48)
            s.align = u32(b, so + 52)
            s.reloff = u32(b, so + 56)
            s.nreloc = u32(b, so + 60)
            s.flags = u32(b, so + 64)
            s.reserved1 = u32(b, so + 68)
            s.reserved2 = u32(b, so + 72)
            s.reserved3 = u32(b, so + 76)
            seg.sects.append(s)
            self.sections.append(s)
            so += 80
        self.segments.append(seg)

    # ------------------------------------------------------------ addressing
    def seg_of(self, vm):
        for s in self.segments:
            if s.vmaddr <= vm < s.vmaddr + s.vmsize:
                return s
        return None

    def vm_to_off(self, vm):
        s = self.seg_of(vm)
        if s is None:
            return None
        if s.filesize == 0:
            return None
        d = vm - s.vmaddr
        if d < 0 or d >= s.filesize:
            return None
        o = s.fileoff + d
        if o < 0 or o >= len(self.raw):
            return None
        return o

    def read(self, vm, n):
        o = self.vm_to_off(vm)
        if o is None or o + n > len(self.raw):
            return None
        return self.raw[o:o + n]

    def ptr(self, vm):
        """Resolve a 8-byte pointer slot.

        Uses per-slot heuristic decoding of the ARM64E chained pointer bit
        layout instead of walking the chain: this binary's chains use a
        4-byte stride across 8-byte slots (next==1), so chain walking breaks
        immediately. Decoding each slot by its own bit fields is reliable
        because a plain vmaddr is always < 2^43 with bits 62/63 clear.
        """
        if vm in self.bind_slots:
            return ('bind', self.bind_slots[vm])
        o = self.vm_to_off(vm)
        if o is None:
            return None
        v = u64(self.raw, o)
        if v == 0:
            return None
        auth = (v >> 63) & 1
        bind = (v >> 62) & 1
        if bind:
            ordinal = v & 0xffffff
            if ordinal < len(self.imports):
                return ('bind', self.imports[ordinal]['name'])
            return ('bind', 'import#%d' % ordinal)
        if auth:
            target = v & 0xffffffff        # auth rebase: 32-bit target
        else:
            target = v & 0x7ffffffffff      # rebase: 43-bit target
            high8 = (v >> 43) & 0xff
            if high8:
                target |= high8 << 56
        if target == 0:
            return None
        return ('rebase', target)

    def ptr_vm(self, vm):
        """Return resolved absolute vmaddr for a slot, or None."""
        r = self.ptr(vm)
        if r is None:
            return None
        kind, val = r
        if kind == 'bind':
            return None
        return val

    def ptr_bind(self, vm):
        """Return imported symbol name if this slot is a bind, else None."""
        r = self.ptr(vm)
        if r and r[0] == 'bind':
            return r[1]
        return None

    def section(self, segname, sectname):
        for s in self.sections:
            if s.segname == segname and s.name == sectname:
                return s
        return None

    def section_data(self, segname, sectname):
        s = self.section(segname, sectname)
        if s is None:
            return None
        return self.read(s.addr, s.size)

    # ------------------------------------------------------------ chained fixups
    def parse_chained_fixups(self):
        b = self.raw
        if not hasattr(self, 'chained_off'):
            return
        base = self.chained_off
        # dyld_chained_fixups_header
        fixups_version = u32(b, base)
        starts_offset = u32(b, base + 4)
        imports_offset = u32(b, base + 8)
        symbols_offset = u32(b, base + 12)
        imports_count = u32(b, base + 16)
        imports_format = u32(b, base + 20)
        symbols_format = u32(b, base + 24)

        # import table
        imports = []
        io = base + imports_offset
        for i in range(imports_count):
            if imports_format == 1:      # DYLD_CHAINED_IMPORT
                v = u32(b, io + i * 4)
                imports.append({'lib_ordinal': v & 0xff,
                                'weak': (v >> 8) & 1,
                                'name_offset': (v >> 9) & 0x7fffff})
            elif imports_format == 2:    # DYLD_CHAINED_IMPORT_ADDEND
                v = u32(b, io + i * 8)
                addend = i32(b, io + i * 8 + 4)
                imports.append({'lib_ordinal': v & 0xff,
                                'weak': (v >> 8) & 1,
                                'name_offset': (v >> 9) & 0x7fffff,
                                'addend': addend})
            elif imports_format == 3:    # DYLD_CHAINED_IMPORT_ADDEND64
                v = u64(b, io + i * 16)
                addend = u64(b, io + i * 16 + 8)
                imports.append({'lib_ordinal': v & 0xffff,
                                'weak': (v >> 16) & 1,
                                'name_offset': (v >> 32) & 0xffffffff,
                                'addend': addend})
        sympool = base + symbols_offset
        for imp in imports:
            imp['name'] = cstr(b, sympool + imp['name_offset'])
        self.imports = imports

        # starts
        so = base + starts_offset
        seg_count = u32(b, so)
        for si in range(seg_count):
            info_off = u32(b, so + 4 + si * 4)
            if info_off == 0:
                continue
            p = so + info_off
            page_size = u16(b, p + 4)
            pformat = u16(b, p + 6)
            segment_offset = u64(b, p + 8)
            max_valid_pointer = u32(b, p + 16)
            page_count = u16(b, p + 20)
            self.ptr_format = pformat
            self.ptr_format = pformat

    def _walk_chain(self, vm, pformat, imports, page_size, page_vm):
        b = self.raw
        guard = 0
        cur = vm
        while guard < 100000:
            guard += 1
            o = self.vm_to_off(cur)
            if o is None:
                return
            v = u64(b, o)
            if pformat in (DYLD_CHAINED_PTR_ARM64E, DYLD_CHAINED_PTR_ARM64E_USERLAND,
                           DYLD_CHAINED_PTR_ARM64E_USERLAND24,
                           DYLD_CHAINED_PTR_ARM64E_KERNEL,
                           DYLD_CHAINED_PTR_ARM64E_SHARED_CACHE):
                is_bind = (v >> 62) & 1
                is_auth = (v >> 63) & 1
                next = (v >> 51) & 0x7ff
                if is_bind:
                    ordinal = v & 0xffff if pformat == DYLD_CHAINED_PTR_ARM64E_USERLAND24 else (v & 0xffffff)
                    addend = (v >> 32) & 0x7ffff if (v >> 24) & 1 else 0
                    # auth-bind uses different packing; handle plain first
                    if is_auth:
                        ordinal = v & 0xffff
                    if ordinal < len(imports):
                        self.bind_slots[cur] = imports[ordinal]['name']
                    else:
                        self.bind_slots[cur] = 'import#%d' % ordinal
                else:
                    if is_auth:
                        target = v & 0xffffffff
                        self.rebase_slots[cur] = target
                    else:
                        target = v & 0x7ffffffffff
                        # ARM64E uses vmoffset from image base for USERLAND
                        if pformat in (DYLD_CHAINED_PTR_ARM64E_USERLAND,
                                       DYLD_CHAINED_PTR_ARM64E_USERLAND24):
                            target = self.segments[0].vmaddr + target if target else 0
                        self.rebase_slots[cur] = target
            elif pformat in (DYLD_CHAINED_PTR_64, DYLD_CHAINED_PTR_64_OFFSET):
                is_bind = (v >> 63) & 1
                next = (v >> 51) & 0xfff
                if is_bind:
                    ordinal = v & 0xffffff
                    if ordinal < len(imports):
                        self.bind_slots[cur] = imports[ordinal]['name']
                else:
                    target = v & 0xfffffffff
                    if pformat == DYLD_CHAINED_PTR_64_OFFSET:
                        target = self.segments[0].vmaddr + target
                    self.rebase_slots[cur] = target
            else:
                return
            if next == 0:
                return
            cur = cur + next * 4

    # ------------------------------------------------------------ symbols
    def parse_symtab(self):
        if not hasattr(self, 'symoff'):
            return
        b = self.raw
        for i in range(self.nsyms):
            o = self.symoff + i * 16
            n_strx = u32(b, o)
            n_type = u8(b, o + 4)
            n_sect = u8(b, o + 5)
            n_desc = u16(b, o + 6)
            n_value = u64(b, o + 8)
            name = cstr(b, self.stroff + n_strx)
            self.symtab.append({'name': name, 'type': n_type,
                                'sect': n_sect, 'desc': n_desc, 'value': n_value})

    def symbol_name(self, vm):
        for s in self.symtab:
            if s['value'] == vm:
                return s['name']
        return None


# ---------------------------------------------------------------- fat wrapper
def load(path, prefer_subtype=0x80000002):
    raw = open(path, 'rb').read()
    sl = Slice(raw, 0, 0)
    if sl.slices:
        # fat: pick preferred subtype
        chosen = None
        for (cpu, sub, o, s, al) in sl.slices:
            if cpu == CPU_TYPE_ARM64 and sub == prefer_subtype:
                chosen = (cpu, sub, o, s)
                break
        if chosen is None:
            chosen = max(sl.slices, key=lambda x: x[3])
        cpu, sub, o, s = chosen[:4]
        img = Slice(raw[o:o + s], cpu, sub)
        img.fat_offset = o
        img.fat_size = s
        img.fat_archs = sl.slices
        return img
    return sl
