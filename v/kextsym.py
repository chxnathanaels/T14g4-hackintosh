#!/usr/bin/env python3
"""kextsym.py <kext binary> <old import> <new import>: one undefined symbol of a kext is asked for under another name the binary already has in its
string table. For XeGfx on macOS 13, whose kernel has PE_parse_boot_arg_str but gives it to no kext. The signature has to be made again."""
import struct, sys
f, old, new = sys.argv[1], sys.argv[2].encode(), sys.argv[3].encode(); d = bytearray(open(f, 'rb').read()); assert d[:4] == b'\xcf\xfa\xed\xfe'
n, = struct.unpack_from('<I', d, 16); p = 32; hit = 0; have = None; todo = []
for _ in range(n):
    c, z = struct.unpack_from('<II', d, p)
    if c == 2:
        so, ns, st, ss = struct.unpack_from('<IIII', d, p + 8)
        for i in range(ns):
            q = so + 16 * i; x, t = struct.unpack_from('<IB', d, q); a = st + x; s = bytes(d[a:d.index(b'\0', a)])
            if t & 0xe or t & 0xe0 or not t & 1: continue
            if s == new: have = x
            if s == old: todo.append(q)
    p += z
assert have is not None and len(todo) == 1, (have, todo)
struct.pack_into('<I', d, todo[0], have); open(f, 'wb').write(d); print(f'{old.decode()} -> {new.decode()}')
