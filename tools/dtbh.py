#!/usr/bin/env python3
"""Samsung Exynos DTBH v2 dt image (boot.img 'dt' section): unpack / pack.

Layout (hardware/samsung/dtbhtool): "DTBH", version, count, then per entry 8 x u32
(chip, platform, subtype, hw_rev, hw_rev_end, offset, size incl. padding, space=0x20),
u32 end marker 0, header padded to page size, then each dtb padded to page size.

  unpack <dt.img> <outdir>                       -> entry_N.dtb + entries.json
  pack <outdir|entries.json> <dt.img> [pagesize] -> rebuilds from entries.json (+ its dtb files)
  pack-dtbs <dt.img> <platform> <subtype> <chip> <dtb>... (hw_rev range read from model_info-*)
"""
import json, os, struct, sys

ENT = '<8I'

def unpack(img, out):
    d = open(img, 'rb').read()
    magic, ver, n = struct.unpack_from('<4sII', d, 0)
    assert magic == b'DTBH' and ver == 2, (magic, ver)
    os.makedirs(out, exist_ok=True)
    ents = []
    for i in range(n):
        chip, plat, sub, rev, rev_end, off, size, space = struct.unpack_from(ENT, d, 12 + 32 * i)
        blob = d[off:off + size]
        real = struct.unpack_from('>I', blob, 4)[0]  # fdt totalsize
        name = f'entry_{i}.dtb'
        open(os.path.join(out, name), 'wb').write(blob[:real])
        ents.append(dict(file=name, chip=chip, platform=hex(plat), subtype=hex(sub),
                         hw_rev=rev, hw_rev_end=rev_end, offset=off, size=size, space=space))
    json.dump(dict(page_size=guess_page(ents), entries=ents), open(os.path.join(out, 'entries.json'), 'w'), indent=1)
    for e in ents: print(e)

def guess_page(ents):
    for ps in (2048, 4096):
        if all(e['offset'] % ps == 0 for e in ents): return ps
    return 2048

def build(blobs_meta, ps, blob_order=None):
    """Entries are written in list order; blobs in blob_order (indexes), default = list order."""
    n = len(blobs_meta)
    hdr = 12 + 32 * n + 4
    hdr = (hdr + ps - 1) // ps * ps
    off, offs, payload = hdr, {}, b''
    for i in (blob_order or range(n)):
        blob = blobs_meta[i][1]
        size = (len(blob) + ps - 1) // ps * ps
        offs[i] = (off, size)
        payload += blob + b'\0' * (size - len(blob))
        off += size
    ents = []
    for i, (m, blob) in enumerate(blobs_meta):
        o, size = offs[i]
        ents.append(struct.pack(ENT, m['chip'], m['platform'], m['subtype'], m['hw_rev'], m['hw_rev_end'], o, size, 0x20))
    head = struct.pack('<4sII', b'DTBH', 2, n) + b''.join(ents) + struct.pack('<I', 0)
    return head + b'\0' * (hdr - len(head)) + payload

def pack(src, img, ps=None):
    j = src if src.endswith('.json') else os.path.join(src, 'entries.json')
    meta = json.load(open(j)); base = os.path.dirname(j)
    ps = int(ps or meta.get('page_size', 2048))
    bm = []
    for e in meta['entries']:
        m = dict(e, platform=int(str(e['platform']), 0), subtype=int(str(e['subtype']), 0))
        bm.append((m, open(os.path.join(base, e['file']), 'rb').read()))
    order = sorted(range(len(bm)), key=lambda i: meta['entries'][i].get('offset', i))
    open(img, 'wb').write(build(bm, ps, order))

def fdt_prop_u32(blob, name):
    """Minimal FDT walk: u32 property `name` of the root node."""
    off_struct, off_strings = struct.unpack_from('>II', blob, 8)
    p, depth = off_struct, 0
    while True:
        tok = struct.unpack_from('>I', blob, p)[0]; p += 4
        if tok == 1:  # BEGIN_NODE
            e = blob.index(b'\0', p); p = (e + 4) & ~3; depth += 1
        elif tok == 2: depth -= 1
        elif tok == 3:
            ln, no = struct.unpack_from('>II', blob, p); p += 8
            nm = blob[off_strings + no: blob.index(b'\0', off_strings + no)].decode()
            val = blob[p:p + ln]; p = (p + ln + 3) & ~3
            if depth == 1 and nm == name: return struct.unpack('>I', val[:4])[0]
        elif tok == 4: continue
        elif tok == 9: return None

def pack_dtbs(img, plat, sub, chip, dtbs, ps=2048):
    bm = []
    for f in dtbs:
        blob = open(f, 'rb').read()
        rev, rev_end = fdt_prop_u32(blob, 'model_info-hw_rev'), fdt_prop_u32(blob, 'model_info-hw_rev_end')
        assert rev is not None and rev_end is not None, f'{f}: no model_info-hw_rev*'
        bm.append((dict(chip=int(chip, 0), platform=int(plat, 0), subtype=int(sub, 0), hw_rev=rev, hw_rev_end=rev_end), blob))
        print(f'{f}: hw_rev {rev}..{rev_end}, {len(blob)} bytes')
    bm.sort(key=lambda t: (t[0]['chip'], t[0]['hw_rev']))
    open(img, 'wb').write(build(bm, ps))

if __name__ == '__main__':
    c = sys.argv[1]
    if c == 'unpack': unpack(sys.argv[2], sys.argv[3])
    elif c == 'pack': pack(sys.argv[2], sys.argv[3], *sys.argv[4:5])
    elif c == 'pack-dtbs': pack_dtbs(sys.argv[2], sys.argv[3], sys.argv[4], sys.argv[5], sys.argv[6:])
    else: sys.exit(__doc__)
