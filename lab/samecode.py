#!/usr/bin/env python3
"""samecode.py A.s B.s [-d function]... : which functions compile to the same instructions?
Comments, directives and label names are ignored; numbered local labels and clone numbers are renamed in order of appearance."""
import re,sys,difflib
def funcs(p):
    out={};cur=None
    for l in open(p,encoding='utf-8',errors='replace'):
        m=re.match(r'^"?(_?(?:ZSTD|MEM|COVER|HUF|FSE)\w*(?:\.\w+)*)"?:',l)
        if m: cur=m.group(1); out[cur]=[]; continue
        if cur is None: continue
        if '.cfi_endproc' in l: cur=None; continue
        s=re.sub(r'\s+(?://|##|#|;|@)\s.*$','',l.rstrip()).strip()
        if not s or re.match(r'^(//|##|#|;|@)\s?',s) and not re.match(r'^#\S*:',s) or re.match(r'^\.(cfi|p2align|align|balign|loc|file|size|type|loh|text|section|data_region|end_data_region|const|literal)',s): continue
        if re.match(r'^\.?L(loh|tmp|func|FB|FE|VL|CFI|BB|BE|HOTB|COLDB)\w*:',s,re.I) and not re.match(r'^\.?LBB\d+_\d+:',s): continue
        out[cur].append(s)
    res={}
    for f,b in out.items():
        ids={}
        def ren(m): return ids.setdefault(m.group(0),f'L{len(ids)}')
        r=[]
        for x in b:
            x=re.sub(r'(getAllMatchesFns|CSWTCH|getAllMatchesFns\w*)\.\d+',r'\1',x)
            x=re.sub(r'\.?LANCHOR\d+(?:\s*\+\s*\d+)?','ANCHOR',x)
            x=re.sub(r'(?<![\w$])\.?[lL](?:BB|CPI|JTI|C|rtx|loh|_\.str|switch\.table\.)?[\w.]*\d[\w.]*',ren,x)
            r.append(re.sub(r'\s+',' ',x))
        res[f]=r
    return res
def main():
    a,b=funcs(sys.argv[1]),funcs(sys.argv[2]); show=sys.argv[4:] if '-d' in sys.argv else []
    diff=[f for f in a if f in b and a[f]!=b[f]]; same=len([f for f in a if f in b])-len(diff); new=[f for f in b if f not in a]; gone=[f for f in a if f not in b]
    noL=lambda L:[re.sub(r'\bL\d+\b','L',x) for x in L]
    print(f'{same} functions identical, {len(diff)} differ, {len(new)} new, {len(gone)} gone')
    for f in diff:
        d=[x for x in difflib.unified_diff(noL(a[f]),noL(b[f]),lineterm='',n=0) if x[0] in '+-' and x[:3] not in('+++','---')]
        print(f'   differs: {f}  {len(a[f])} -> {len(b[f])} lines, {sum(x[0]=="-" for x in d)} removed, {sum(x[0]=="+" for x in d)} added')
        if f in show or f.lstrip('_') in show: print('\n'.join('        '+x for x in d[:90]))
    if new: print('   new:',', '.join(f'{f} ({len(b[f])})' for f in new))
    if gone: print('   gone:',', '.join(gone))
main()
