# Decompress every *.ssz_snappy (raw snappy block format) under a directory into a sibling *.ssz file.
import os, sys
def varint(b, i):
    r = s = 0
    while True:
        c = b[i]; i += 1; r |= (c & 0x7f) << s; s += 7
        if c < 0x80: return r, i
def unsnap(b):
    n, i = varint(b, 0); out = bytearray()
    while i < len(b):
        t = b[i]; i += 1; k = t & 3
        if k == 0:
            ln = t >> 2
            if ln >= 60:
                nb = ln - 59; ln = int.from_bytes(b[i:i+nb], 'little'); i += nb
            ln += 1; out += b[i:i+ln]; i += ln
        else:
            if k == 1: ln = ((t >> 2) & 7) + 4; off = ((t >> 5) << 8) | b[i]; i += 1
            elif k == 2: ln = (t >> 2) + 1; off = int.from_bytes(b[i:i+2], 'little'); i += 2
            else: ln = (t >> 2) + 1; off = int.from_bytes(b[i:i+4], 'little'); i += 4
            for _ in range(ln): out.append(out[-off])
    assert len(out) == n
    return bytes(out)
cnt = 0
for root, _, files in os.walk(sys.argv[1]):
    for f in files:
        if f.endswith('.ssz_snappy'):
            p = os.path.join(root, f)
            open(p[:-len('_snappy')], 'wb').write(unsnap(open(p, 'rb').read())); cnt += 1
print('decompressed', cnt)
