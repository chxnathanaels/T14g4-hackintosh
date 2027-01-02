#!/usr/bin/env python3
"""rebind.py <in.dylib> <out.dylib> <library to add> <symbol>...: the named imports come from another library than before. One load command is
added in the free room after the others, and those imports' library number in the chained-fixups table is changed. No code is touched.
Also lowers the minimum macOS version written in the file to 13.0. The signature has to be made again afterwards."""
import struct, sys
src, out, lib, want = sys.argv[1], sys.argv[2], sys.argv[3].encode(), set(sys.argv[4:])
d = bytearray(open(src, 'rb').read()); assert d[:4] == b'\xcf\xfa\xed\xfe', 'thin 64-bit file expected'
ncmds, size = struct.unpack_from('<II', d, 16); p = 32; libs = 0; first = None; fix = None; lastlib = None
for _ in range(ncmds):
    c, z = struct.unpack_from('<II', d, p); k = c & 0x7fffffff
    if k in (0xc, 0x18, 0x1f, 0x20, 0x23): libs += 1; lastlib = p + z
    if c == 0x19:
        n, = struct.unpack_from('<I', d, p + 64)
        for i in range(n):
            o, = struct.unpack_from('<I', d, p + 72 + 80 * i + 48); flags, = struct.unpack_from('<I', d, p + 72 + 80 * i + 64)
            if o and flags & 0xff != 1: first = min(first or o, o)
    if k == 0x34: fix = struct.unpack_from('<II', d, p + 8)
    if c == 0x32: struct.pack_into('<I', d, p + 12, 13 << 16)
    p += z
done = set()
if want:
    name = lib + b'\0'; z = (24 + len(name) + 7) & ~7; assert p + z <= first, f'no room: {first - p} bytes free, {z} needed'
    cmd = struct.pack('<IIIIII', 0xc, z, 24, 2, 0x10000, 0x10000) + name; cmd += b'\0' * (z - len(cmd)); assert not any(d[p:p + z])
    d[lastlib + z:p + z] = d[lastlib:p]; d[lastlib:lastlib + z] = cmd                # right after the other libraries, so it is the last number
    struct.pack_into('<II', d, 16, ncmds + 1, size + z); libs += 1
    assert fix, 'chained fixups expected'; o = fix[0]
    ver, starts, imp, sym, cnt, fmt, sfmt = struct.unpack_from('<IIIIIII', d, o); assert fmt == 1 and sfmt == 0 and libs < 0xf0, (fmt, sfmt, libs)
    for i in range(cnt):
        q = o + imp + 4 * i; v, = struct.unpack_from('<I', d, q); a = o + sym + (v >> 9); n = bytes(d[a:d.index(b'\0', a)]).decode()
        if n in want: struct.pack_into('<I', d, q, (v & ~0xff) | libs); done.add(n)
    assert done == want, f'not imported: {want - done}'
open(out, 'wb').write(d); print(f'{src.split("/")[-1]}: {len(done)} imports now from {lib.decode()}' if want else f'{src.split("/")[-1]}: minimum version 13.0')
