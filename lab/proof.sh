#!/bin/bash
# proof.sh "compilers" : does the change leave small inputs alone ? machine code per function, code size, exact instruction counts
T="c/tiny.bin:16:200:1 c/tiny.bin:19:1000:1 c/samba.q:13:4096:1 c/dickens.q:16:4096:1 c/samba.q:19:4096:1 c/mozilla.q:22:4096:1 c/webster.q:10:16384:1 c/mozilla.q:13:16384:1 c/samba.q:17:16384:1 c/dickens.q:19:16384:1 c/samba.q:12:131072:1 c/webster.q:15:131072:1 c/dickens.q:19:131072:1 c/samba.q:13:262144:1 c/mozilla.q:16:262144:1 c/dickens.q:19:262144:1 c/nci.q:22:262144:1 c/samba.q:5:16384:1 c/samba.q:6:16384:1 c/samba.q:8:16384:1 c/samba.q:7:262144:1 c/samba.q:9:262144:1"
for cc in $1; do for O in ${2:--O3}; do
  echo; echo "######## $cc $O : $($cc --version | head -1)"; R=bin-$cc$O
  CC=$cc CF=$O python3 lab/lay2.py build $R 1 base:src/base f1:src/f1 f1s:src/f1s f2:src/f2 || { echo "BUILD FAILED"; continue; }
  for f in zstd_opt zstd_lazy; do echo "-- $f, f2 vs base"; python3 lab/samecode.py $R/base/$f.s $R/f2/$f.s | cut -c1-230; done
  python3 lab/count.py $R "base f1 f1s f2" $T
done; done
