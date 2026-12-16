#!/usr/bin/env python3
"""Layout-averaged comparison. Every variant is built in K random code layouts (random gaps after each function of
zstd_opt.c and zstd_lazy.c), all do the same fixed work, runs are interleaved, the best of R runs counts per layout.
  lay2.py build ROOT K "name:srcdir:defines" ...      (CC from the environment)
  lay2.py run   ROOT K R "names" "file:level:chunk:passes" ...     (first name = baseline)"""
import subprocess,sys,os,random,re,statistics as st,concurrent.futures as cf,platform
CC=os.environ.get('CC','cc'); MAC=sys.platform=='darwin'; CF=os.environ.get('CF','-O3').split(); HERE=os.path.dirname(os.path.abspath(__file__))
def sh(a):
    r=subprocess.run(a,capture_output=True,text=True)
    if r.returncode: sys.exit(' '.join(a)+'\n'+r.stderr[-3000:])
    return r.stdout
import shutil
LINK=os.path.join(os.path.dirname(shutil.which('cl') or ''),'link.exe')
def build_msvc(root,K,spec):
    """no assembly to edit here : link the same objects in K random orders"""
    name,src,defs=(spec.split(':')+[''])[:3]; d=f'{root}/{name}'; os.makedirs(d,exist_ok=True); base=f'{src}/lib/'
    fs=[base+sub+'/'+f for sub in ('common','compress','decompress') for f in sorted(os.listdir(base+sub)) if f.endswith('.c')]
    sh(['cl','/nologo','/O2','/DNDEBUG','/DZSTD_DISABLE_ASM','/c',*[x.replace('-D','/D') for x in defs.split()],'/I'+src+'/lib',f'/Fo{d}/',HERE+'/bench2.c',*fs])
    objs=sorted(f'{d}/{f}' for f in os.listdir(d) if f.endswith('.obj'))
    for k in range(K):
        o=objs[:]
        if k: random.Random(1000+k).shuffle(o)
        sh([LINK,'/nologo',f'/OUT:{d}/x{k}.exe',*o])
    return name
def build(root,K,spec):
    name,src,defs=(spec.split(':')+[''])[:3]; d=f'{root}/{name}'; os.makedirs(d,exist_ok=True); base=f'{src}/lib/'; inc=['-I'+src+'/lib']; objs=[]
    for sub in ('common','compress','decompress'):
        for f in sorted(os.listdir(base+sub)):
            if f.endswith(('.c','.S')) and f not in('zstd_opt.c','zstd_lazy.c'):
                o=f'{d}/{f}.o'; objs.append(o); sh([CC,*CF,'-DNDEBUG',*defs.split(),*inc,'-c',base+sub+'/'+f,'-o',o])
    sh([CC,*CF,*inc,'-c',HERE+'/bench2.c','-o',d+'/bench.o']); asm={}
    for f in ('zstd_opt','zstd_lazy'):
        sh([CC,*CF,'-DNDEBUG',*defs.split(),*inc,'-S',base+'compress/'+f+'.c','-o',f'{d}/{f}.s']); asm[f]=open(f'{d}/{f}.s').read()
    unit=4 if platform.machine() in('arm64','aarch64') else 16; rng=int(os.environ.get('GAP','4096'))//unit   # bytes
    pat=r'(\t\.cfi_endproc[^\n]*\n|\nLFE\d+:\n)' if MAC else r'(\t\.cfi_endproc\n(?:(?:\.L\w+:\n)*\t\.size\t[^\n]*\n)?)'   # gcc writes .size after .cfi_endproc, clang before
    for k in range(K):
        rnd=random.Random(1000+k); o2=[]
        for f in asm:
            t,n=re.subn(pat,lambda m:m.group(1)+(f'\t.space\t{unit*rnd.randrange(rng)}\n' if k else ''),asm[f])
            if n<20: sys.exit(f'{name}/{f}: only {n} places for random gaps')
            p=f'{d}/{f}.{k}.s'; open(p,'w').write(t); sh([CC,'-c',p,'-o',p[:-2]+'.o']); o2.append(p[:-2]+'.o'); os.remove(p)
        sh([CC,*CF,d+'/bench.o',*objs,*o2,'-o',f'{d}/x{k}'])
    return name
def size(root,name):
    tot=0
    for f in('zstd_opt','zstd_lazy'):
        out=sh(['size',f'{root}/{name}/{f}.0.o']).splitlines(); c=out[1].split(); tot+=int(c[0])+int(c[1]) if not MAC else int(c[0])+int(c[1])+int(c[3] if len(c)>3 else 0)*0
    return tot
def once(exe,f,l,c,p):
    v=subprocess.run([exe,l,c,p,f],capture_output=True,text=True,check=True).stdout.split(); return [int(x) for x in v[:4]],(v[4],v[5])
if sys.argv[1]=='build':
    root,K,specs=sys.argv[2],int(sys.argv[3]),sys.argv[4:]
    with cf.ThreadPoolExecutor(os.cpu_count()) as ex: names=list(ex.map(lambda s:build_msvc(root,K,s) if CC=='cl' else build(root,K,s),specs))
    if CC!='cl': b=size(root,names[0]); print('code size, zstd_opt.o + zstd_lazy.o:',b,' '.join(f'{n}:{size(root,n)-b:+d}' for n in names[1:]),flush=True)
else:
    root,K,R,names=sys.argv[2],int(sys.argv[3]),int(sys.argv[4]),sys.argv[5].split(); bad=0
    for spec in sys.argv[6:]:
        f,l,c,p=spec.split(':'); n=os.path.getsize(f); T={b:[] for b in names}; X={b:[[],[],[]] for b in names}; out={}
        for k in range(K):
            m={b:[] for b in names}
            for r in range(R):
                for b in (names if (r+k)%2==0 else names[::-1]):
                    v,o=once(f'{root}/{b}/x{k}',f,l,c,p); m[b].append(v); out.setdefault(b,o); bad+=o!=out[names[0]]
            for b in names:
                T[b].append(min(v[0] for v in m[b])/n)
                for i in range(3): X[b][i].append(min(v[i+1] for v in m[b])/n)
        b0=names[0]; hw=st.mean(X[b0][0])>0; key=(lambda b:X[b][0]) if hw else (lambda b:T[b]); mb=st.mean(key(b0))
        print(f"{os.path.basename(f):10s} L{l:>2s} {'whole' if c=='0' else str(int(c)//1024)+'K':>6s} {b0}: {1000/st.mean(T[b0]):7.2f} MB/s, {mb:.1f} {'cycles' if hw else 'ns'}/B, layouts {100*(min(key(b0))/mb-1):+.1f}..{100*(max(key(b0))/mb-1):+.1f}%",flush=True)
        for b in names[1:]:
            q=[y/x for x,y in zip(key(b0),key(b))]; g=100*(mb/st.mean(key(b))-1); se=100*((st.variance(key(b))+st.variance(key(b0)))/K)**.5/mb if K>1 else 0
            ex=''.join(f"  {nm} {100*(st.mean(X[b][i])/st.mean(X[b0][i])-1):+6.2f}%" for i,nm in ((1,'instr'),(2,'br-miss')) if st.mean(X[b0][i])>0)
            print(f"      {b:7s} speed {g:+6.2f}% +-{se:.2f}{ex}{'' if out[b]==out[b0] else '   OUTPUT DIFFERS'}",flush=True)
    print('compressed output:', 'identical everywhere' if not bad else f'{bad} DIFFERENCES'); sys.exit(bad>0)
