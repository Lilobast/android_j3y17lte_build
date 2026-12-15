#!/usr/bin/env python3
"""Detect AArch64 objects whose code is out of sync with their relocations.

Every R_AARCH64_CALL26 (283) / R_AARCH64_JUMP26 (282) relocation must point at a BL/B
instruction. clang 22 (r584948) mis-lays-out some kernel 4.19 objects: code is shifted
against symbols and relocations, so relocations land on other instructions.

Usage: check_call26.py <dir-or-.o> [...]   -> prints bad objects, exit 1 if any
"""
import os, struct, sys

def check(path):
    d = open(path, 'rb').read()
    if d[:4] != b'\x7fELF' or d[4] != 2 or d[18] != 183:  # ELF64, EM_AARCH64
        return None
    e_shoff, = struct.unpack_from('<Q', d, 0x28)
    e_shentsize, e_shnum = struct.unpack_from('<HH', d, 0x3A)
    sh = [struct.unpack_from('<IIQQQQIIQQ', d, e_shoff + i * e_shentsize) for i in range(e_shnum)]
    total = bad = 0
    for (name, typ, flags, addr, off, size, link, info, align, entsize) in sh:
        if typ != 4:  # SHT_RELA
            continue
        tgt = sh[info]
        if tgt[1] != 1 or not (tgt[2] & 0x4):  # PROGBITS + EXECINSTR
            continue
        toff = tgt[4]
        for i in range(size // 24):
            r_off, r_info, _ = struct.unpack_from('<QQq', d, off + i * 24)
            if (r_info & 0xffffffff) not in (282, 283):
                continue
            total += 1
            w, = struct.unpack_from('<I', d, toff + r_off)
            if (w >> 26) not in (0b100101, 0b000101):  # BL / B
                bad += 1
    return total, bad

def main(args):
    nbad = nobj = 0
    for a in args:
        files = [a] if os.path.isfile(a) else [os.path.join(r, f) for r, _, fs in os.walk(a) for f in fs if f.endswith('.o')]
        for f in sorted(files):
            if os.path.basename(f).startswith('.tmp_') or 'built-in' in f:
                continue
            res = check(f)
            if res is None:
                continue
            nobj += 1
            total, bad = res
            if bad:
                nbad += 1
                print(f'BAD {bad}/{total} {f}')
            elif len(args) == 1 and os.path.isfile(args[0]):
                print(f'OK {total} branch relocations on BL/B in {f}')
    print(f'{nobj} objects checked, {nbad} bad')
    return 1 if nbad else 0

if __name__ == '__main__':
    sys.exit(main(sys.argv[1:]))
