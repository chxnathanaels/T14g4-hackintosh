# uuid.py <dylib>            prints its LC_UUID
# uuid.py <dylib> <hex>      gives it that one (sign it again after)
import struct, sys
b = bytearray(open(sys.argv[1], 'rb').read()); assert struct.unpack_from('<I', b, 0)[0] == 0xfeedfacf
n, = struct.unpack_from('<I', b, 16); o = 32; at = []
for _ in range(n):
    c, s = struct.unpack_from('<II', b, o)
    if c == 0x1b: at.append(o + 8)
    o += s
assert len(at) == 1
if len(sys.argv) > 2: b[at[0]:at[0] + 16] = bytes.fromhex(sys.argv[2]); open(sys.argv[1], 'wb').write(b)
print(b[at[0]:at[0] + 16].hex())
