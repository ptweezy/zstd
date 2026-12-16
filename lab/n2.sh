#!/bin/bash
# which source detail is gcc's parser sensitive to on Neoverse N2 ?
lscpu | grep "Model name"; if ! lscpu | grep -q "Neoverse-N2"; then echo "not an N2, nothing to do"; exit 0; fi
$CC --version | head -1; sudo sysctl -w kernel.perf_event_paranoid=-1 > /dev/null
mkdir -p dl c && cd dl
for f in mozilla samba dickens; do curl -sSLf --retry 5 -o $f.zip https://raw.githubusercontent.com/MiloszKrajewski/SilesiaCorpus/master/$f.zip; python3 -m zipfile -e $f.zip . && rm $f.zip; head -c 262144 $f > ../c/$f.q; tail -c +3000001 $f | head -c 262144 > ../c/$f.r; done
cd ..; mkdir -p src; for v in base bst fin fns n18 fno; do mkdir src/$v && cp -r lib src/$v/lib; if [ $v != base ]; then patch -s -p1 -d src/$v < lab/$v.patch; fi; done
python3 lab/lay2.py build bin 8 base:src/base bst:src/bst fin:src/fin fns:src/fns n18:src/n18 fno:src/fno
python3 lab/lay2.py run bin 8 3 "base bst fin fns n18 fno" c/mozilla.r:13:262144:6 c/mozilla.q:13:262144:6 c/samba.q:13:262144:4 c/samba.r:13:262144:4 c/dickens.q:13:262144:3 c/mozilla.r:14:262144:4 c/mozilla.r:15:262144:4 c/samba.q:15:262144:3 c/mozilla.r:16:262144:2 c/samba.q:16:262144:2 c/dickens.q:16:262144:2 c/samba.q:19:262144:1 c/mozilla.r:13:131072:6 c/samba.q:13:131072:4
for v in base bst fin fns fno; do echo "######## callee $v"; awk '/^ZSTD_btGetAllMatches_noDict_4:/{p=1} p{print} /\.cfi_endproc/{if(p) exit}' bin/$v/zstd_opt.s | grep -v "^\s*\.\(cfi\|loc\|file\)" | sed 's/\.L[A-Za-z]*[0-9]*/.L/g' | md5sum; done
echo "######## asm"; awk '/^ZSTD_btGetAllMatches_noDict_4:/{p=1} p{print} /\.cfi_endproc/{if(p) exit}' bin/base/zstd_opt.s | grep -v "^\s*\.\(cfi\|loc\|file\)"
