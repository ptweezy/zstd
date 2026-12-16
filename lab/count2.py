#!/usr/bin/env python3
"""Exact instruction counts under valgrind: count.py ROOT "names" "file:level:chunk:passes" ...   (first name = baseline, layout 0 only)"""
import subprocess,sys,os,re,concurrent.futures as cf
root,names,specs=sys.argv[1],sys.argv[2].split(),sys.argv[3:]
def ir(job):
    b,s=job; f,l,c,p=s.split(':')
    n=[]   # instructions of p passes, without the setup : count p+1 passes, and subtract 1 pass
    for q in ('1',str(int(p)+1)):
        r=subprocess.run(['valgrind','--tool=callgrind','--callgrind-out-file=/dev/null',f'{root}/{b}/x0',l,c,q,f],capture_output=True,text=True)
        m=re.search(r'Collected : (\d+)',r.stderr)
        if not m: sys.exit(r.stderr[-1500:])
        n.append(int(m.group(1)))
    return job,n[1]-n[0],tuple(r.stdout.split()[4:6])
with cf.ThreadPoolExecutor(os.cpu_count()) as ex: R={j:(n,o) for j,n,o in ex.map(ir,[(b,s) for s in specs for b in names])}
print(f"{'instructions vs '+names[0]:34s}"+''.join(f'{n:>9s}' for n in names[1:])); bad=0
for s in specs:
    f,l,c,p=s.split(':'); n0,o0=R[(names[0],s)]; row=f'{os.path.basename(f):12s} L{l:>2s} {int(c)/1024:8.1f} KB {n0/1e6:7.0f}M '
    for b in names[1:]:
        n,o=R[(b,s)]; bad+=o!=o0; row+=f'{100*(n/n0-1):+8.2f}%'+('!' if o!=o0 else '')
    print(row,flush=True)
print('output:', 'identical everywhere' if not bad else f'{bad} DIFFERENCES'); sys.exit(bad>0)
