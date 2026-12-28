# which functions the accelerator family calls when it looks for framebuffers: names and vtable offsets only
import struct,sys,bisect,capstone
f=open(sys.argv[1],'rb').read()
def cmds(o):
    m,ct,cs,ft,n,sz,fl,_=struct.unpack_from('<8I',f,o); p=o+32
    for _ in range(n):
        c,s=struct.unpack_from('<2I',f,p); yield c,p,s; p+=s
ent={}; segs=[]
for c,p,s in cmds(0):
    if c==0x80000035:
        va,fo,no,_=struct.unpack_from('<QQII',f,p+8); ent[f[p+no:f.index(b'\0',p+no)].decode()]=(va,fo)
    if c==0x19:
        va,vs,fo,fs=struct.unpack_from('<4Q',f,p+24); segs.append((va,vs,fo,fs))
def off(va):
    for a,vs,fo,fs in segs:
        if a<=va<a+fs: return fo+va-a
def syms(fo):
    r={}
    for c,p,s in cmds(fo):
        if c==2:
            so,n,st,ss=struct.unpack_from('<4I',f,p+8)
            for i in range(n):
                sx,t,sect,d,v=struct.unpack_from('<IBBHQ',f,so+16*i)
                if v and not t&0xe0 and t&0xe==0xe: r[v]=f[st+sx:f.index(b'\0',st+sx)].decode()
    return r
base=min(a for a,*_ in segs)
K='com.apple.iokit.IOAcceleratorFamily2'; print(sorted(ent)[:3],K in ent)
S=syms(ent[K][1]); al=dict(S)
for k in ('com.apple.iokit.IOGraphicsFamily',):
    if k in ent: al.update(syms(ent[k][1]))
print(len(S),'symbols')
A=sorted(S); md=capstone.Cs(capstone.CS_ARCH_X86,capstone.CS_MODE_64); md.detail=True
def cstr(va):
    o=off(va)
    if o is None: return
    b=f[o:o+90].split(b'\0')[0]
    return b.decode() if len(b)>3 and all(32<=c<127 or c in(10,9) for c in b) else None
want=[a for a in A if 'IOAccelDisplayMachine' in S[a] and any(w in S[a] for w in ('5start','found_framebuffer','framebuffer_not','fb_','otif','ublish','init_framebuffer','add_frame','getFramebufferCount','probe','will_change','did_change','sweep','terminat'))]
print([S[a] for a in A if 'IOAccelDisplayMachine' in S[a]])
want+=[a for a in A if 'requestProbe' in S[a]]
for a in want:
    i=bisect.bisect(A,a); end=A[i] if i<len(A) else a+0x800; end=min(end,a+0x900)
    print('\n==',S[a],hex(a),end-a)
    o=off(a)
    for x in md.disasm(f[o:o+end-a],a):
        if x.mnemonic=='call' or x.mnemonic=='jmp' and x.op_str.startswith('0x') and not a<=int(x.op_str,16)<end:
            try: t=int(x.op_str,16); nme=al.get(t) or hex(t)
            except ValueError: nme=x.op_str
            print('  +%x %s %s'%(x.address-a,x.mnemonic,nme))
        elif 'rip' in x.op_str:
            t=x.address+x.size+x.disp
            q=cstr(t) if x.mnemonic=='lea' else None
            print('  +%x %s %s'%(x.address-a,x.mnemonic,repr(q) if q else al.get(t) or x.op_str))
        elif x.mnemonic[0]=='j' or x.mnemonic in('test','cmp'): print('  +%x %s %s'%(x.address-a,x.mnemonic,x.op_str))

print('\nFULL')
for n in ('__ZN21IOAccelDisplayMachine5startEP11IOPCIDevice','__ZN21IOAccelDisplayMachine17found_framebufferEP13IOFramebuffer'):
    a=[k for k in A if S[k]==n][0]; i=bisect.bisect(A,a); o=off(a)
    for x in md.disasm(f[o:o+A[i]-a],a): print('  +%x %s %s'%(x.address-a,x.mnemonic,x.op_str))
def ptr(va):
    v=struct.unpack_from('<Q',f,off(va))[0]; t=v&0x3fffffff; return al.get(base+t) or al.get(t) or hex(v)
G={}
for k in ent: 
    try: G.update(syms(ent[k][1]))
    except Exception: pass
al.update(G)
print(hex(base))

# every place in the family that uses the IOFramebuffer notification or found_framebuffer's slot
for a,b in zip(A,A[1:]):
    if b-a>0x4000 or not S[a].startswith('__ZN'): continue
    o=off(a)
    if o is None or not any(w in S[a] for w in ('Framebuffer','framebuffer','Display','GraphicsAccelerator2')): continue
    hit=[x for x in md.disasm(f[o:o+b-a],a) if x.mnemonic in('call','jmp') and '+ 0x8d8]' in x.op_str or x.mnemonic=='call' and x.op_str.startswith('0x') and al.get(int(x.op_str,16))=='__ZN21IOAccelDisplayMachine17found_framebufferEP13IOFramebuffer']
    if hit: print('uses 8d8:',S[a],[hex(h.address-a) for h in hit])
print([v for v in S.values() if 'otif' in v][:60])
