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
def dump(n,full):
    a=[k for k in A if S[k]==n]
    if not a: print('no',n); return
    a=a[0]; i=bisect.bisect(A,a); o=off(a); print('\n==',n)
    for x in md.disasm(f[o:o+A[i]-a],a):
        if full or x.mnemonic in('call','jmp','je','jne','test','cmp'):
            t=''
            if x.op_str.startswith('0x'): t=al.get(int(x.op_str,16),'')
            print('  +%x %s %s %s'%(x.address-a,x.mnemonic,x.op_str,t))
dump('__ZN22IOGraphicsAccelerator212requestProbeEj',True)
V={}
for k in A:
    if S[k].startswith('__ZTV') and ('IOAccelDisplayMachine' in S[k] or 'IOGraphicsAccelerator2' in S[k] and '9MetaClass' not in S[k] or S[k]=='__ZTV18IOAccelDisplayPipe'):
        o=off(k); print(S[k])
        for j in range(2,340):
            v=struct.unpack_from('<Q',f,o+8*j)[0]&0x3fffffff
            for c in (v,base+v):
                if c in al: print('   %x %s'%(8*(j-2),al[c])) if 8*(j-2)>=0x840 or 'Client' in al[c] or 'getChildIterator' in al[c] or 'Category' in al[c] else None; break
print([S[k] for k in A if 'IOAccelDisplayPipe' in S[k] and 'Transaction' not in S[k] and 'UserClient' not in S[k]])
for k in A:
    if S[k].startswith('__ZN18IOAccelDisplayPipe') and any(w in S[k] for w in ('4init','5start','display_mode','framebuffer','otification','cache')): dump(S[k],False)
