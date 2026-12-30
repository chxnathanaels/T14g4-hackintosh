#!/usr/bin/env python3
# SPDX-License-Identifier: BSD-2-Clause
"""Field by field difference between NativeXe's packets and ANV's for the same work.

  compare.py anv.txt nativexe.txt     (INTEL_DEBUG=bat output, nx_decode -v output)

ANV programs some state in its queue setup batch, so for every packet type the last value
before the draw or dispatch is compared, which is what the hardware sees."""
import re, sys

SKIP = {'DWord Length', 'Statistics Enable'}
def norm(v):
    v = v.strip()
    m = re.match(r'^(0x[0-9a-f]+|-?\d+)\b', v)
    if m:
        try: return int(m.group(1), 0)
        except ValueError: pass
    try: return float(v)
    except ValueError: return v

def packets(path):
    out = []
    for line in open(path, errors='replace'):
        line = re.sub(r'\x1b\[[0-9;]*m', '', line).rstrip('\n')
        m = re.match(r'^0x[0-9a-f]+:\s+0x[0-9a-f]+:\s+(\S+)', line) or re.match(r'^([A-Z0-9][A-Z0-9_]+):$', line)
        if m:
            out.append((m.group(1), {})); body = True; continue
        if re.match(r'^0x[0-9a-f]+:\s+0x[0-9a-f]+ : Dword', line):
            continue
        m = re.match(r'^    ([A-Za-z0-9_].*?): (.*)$', line)
        if m and out and body:
            out[-1][1].setdefault(m.group(1).strip(), norm(m.group(2)))
        elif line and not line.startswith('    '):
            body = False    # decoded shaders and indirect state follow; not part of the packet
    return out

def state(pk):
    end = max([i for i, (n, _) in enumerate(pk) if n in ('3DPRIMITIVE', '3DPRIMITIVE_EXTENDED', 'GPGPU_WALKER')] or [len(pk) - 1])
    last = {}
    for n, f in pk[:end + 1]:
        key = n
        if n == 'MI_LOAD_REGISTER_IMM': key += ' ' + str(f.get('Register Offset'))
        if n == '3DSTATE_VF_INSTANCING': key += ' ' + str(f.get('Vertex Element Index'))
        last[key] = f
    return last

a, b = state(packets(sys.argv[1])), state(packets(sys.argv[2]))
same = 0
for n in sorted(set(a) | set(b)):
    if n not in b: print(f'- only ANV: {n}', {k: v for k, v in a[n].items() if v not in (0, 0.0, 'false') and k not in SKIP}); continue
    if n not in a: print(f'+ only NX:  {n}', {k: v for k, v in b[n].items() if v not in (0, 0.0, 'false') and k not in SKIP}); continue
    d = []
    for k in sorted(set(a[n]) & set(b[n])):
        if k in SKIP or 'Address' in k and 'Enable' not in k and 'Mode' not in k: continue
        if a[n][k] != b[n][k]: d.append(f'{k}: ANV {a[n][k]} NX {b[n][k]}')
    if d: print(f'~ {n}: ' + '; '.join(d))
    else: same += 1
print(f'{same} packet types identical')
