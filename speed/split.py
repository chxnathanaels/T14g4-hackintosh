# split.py <file.metallib> <out folder> [every nth]: each function's bitcode as <name>.air
import sys, struct, os, re, hashlib
b = open(sys.argv[1], 'rb').read(); out = sys.argv[2]; nth = int(sys.argv[3]) if len(sys.argv) > 3 else 1
os.makedirs(out, exist_ok=True)
def lib(b, tag):
    if b[:4] != b'MTLB': return 0
    fl, _ = struct.unpack_from('<QQ', b, 24); bc, _ = struct.unpack_from('<QQ', b, 72)
    n, = struct.unpack_from('<I', b, fl); o = fl + 4; got = 0; seen = set()
    for i in range(n):
        size, = struct.unpack_from('<I', b, o); p = o + 4; e = {}
        while b[p:p+4] != b'ENDT':
            t = b[p:p+4]; l, = struct.unpack_from('<H', b, p + 4); e[t] = b[p+6:p+6+l]; p += 6 + l
        o += size
        if i % nth or b'OFFT' not in e: continue
        off = struct.unpack('<QQQ', e[b'OFFT'])[2]; sz, = struct.unpack('<Q', e[b'MDSZ'])
        a = b[bc+off:bc+off+sz]; h = hashlib.sha1(a).hexdigest()[:8]
        if h in seen: continue
        seen.add(h); nm = re.sub(r'[^A-Za-z0-9_]', '_', e[b'NAME'].rstrip(b'\0').decode())[:60]
        open(f'{out}/{tag}{nm}-{h}.air', 'wb').write(a); got += 1
    return got
g = 0
if b[:4] in (b'\xcb\xfe\xba\xbe', b'\xca\xfe\xba\xbe', b'\xca\xfe\xba\xbf', b'\xcb\xfe\xba\xbf'):
    le = b[0] == 0xcb; e = '<' if le else '>'; n, = struct.unpack_from(e + 'I', b, 4); w = b[3] == 0xbf or b[0:4] == b'\xcb\xfe\xba\xbf'
    s = []
    for i in range(n):
        if w: _, _, off, sz, _, _ = struct.unpack_from(e + 'IIQQII', b, 8 + 32 * i)
        else: _, _, off, sz, _ = struct.unpack_from(e + 'IIIII', b, 8 + 20 * i)
        s.append(b[off:off+sz])
    m = [x for x in s if x[:4] == b'MTLB']; print('slices', n, [len(x) for x in m])
    if m: g = lib(m[-1], '')
else: g = lib(b, '')
print(sys.argv[1].split('/')[-1], 'functions written', g)
