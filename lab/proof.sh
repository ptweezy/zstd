#!/bin/bash
# proof.sh "compilers" : does the final version leave small inputs alone ? machine code per function, code size, exact instruction counts
T="c/tiny.bin:16:200:1 c/tiny.bin:19:1000:1 c/samba.q:13:4096:1 c/dickens.q:16:4096:1 c/samba.q:19:4096:1 c/mozilla.q:22:4096:1 c/samba.q:12:131072:1 c/webster.q:15:131072:1 c/dickens.q:19:131072:1 c/dickens.q:19:262144:1"
for l in $(seq 1 22); do T="$T c/samba.q:$l:16384:1 c/mozilla.q:$l:262144:1"; done
for cc in $1; do for O in ${2:--O3}; do
  echo; echo "######## $cc $O : $($cc --version | head -1)"; R=bin-$cc$O
  CC=$cc CF=$O python3 lab/lay2.py build $R 1 base:src/base cand:src/cand fin:src/fin || { echo "BUILD FAILED"; continue; }
  for f in zstd_opt zstd_lazy; do echo "-- $f, fin vs base"; python3 lab/samecode.py $R/base/$f.s $R/fin/$f.s | cut -c1-230; done
  python3 lab/count.py $R "base cand fin" $T
  echo "-- with a 512 KB dictionary"; BENCH_DICT=c/dict512k python3 lab/count2.py $R "base cand fin" c/samba.d:13:4096:1 c/samba.d:14:4096:1 c/samba.d:15:4096:1 c/samba.d:16:4096:1 c/samba.d:19:4096:1 c/samba.d:13:16384:1 c/samba.d:15:16384:1 c/samba.d:16:16384:1 c/samba.d:13:32768:1
  echo "-- with a 100 KB dictionary"; BENCH_DICT=c/dict100k python3 lab/count2.py $R "base cand fin" c/samba.d:13:4096:1 c/samba.d:16:4096:1 c/samba.d:19:4096:1
done; done
