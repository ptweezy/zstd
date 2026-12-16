#!/bin/bash
# exact instruction counts on small inputs, for several ways to write the selection
N="new n2 n3 n4 n5 n6"
T="c/tiny.bin:16:200:1 c/samba.q:13:4096:1 c/dickens.q:16:4096:1 c/samba.q:19:4096:1 c/samba.q:11:16384:1 c/samba.q:12:16384:1 c/samba.q:13:16384:1 c/dickens.q:17:16384:1 c/mozilla.q:20:16384:1 c/dickens.q:19:131072:1 c/mozilla.q:13:262144:1 c/mozilla.q:15:262144:1 c/samba.q:16:262144:1 c/mozilla.q:18:262144:1 c/mozilla.q:22:262144:1 c/samba.q:8:16384:1"
for cc in $1; do for O in ${2:--O3}; do
  echo; echo "######## $cc $O : $($cc --version | head -1)"; R=bin-$cc$O; B="base:src/base"; for v in $N; do B="$B $v:src/$v"; done
  CC=$cc CF=$O python3 lab/lay2.py build $R 1 $B || { echo "BUILD FAILED"; continue; }
  python3 lab/count.py $R "base $N" $T
done; done
