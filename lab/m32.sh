#!/bin/bash
# targets without a prefetch instruction : 32-bit x86 without SSE. The prefetch compiles to nothing there.
set -e
sudo sysctl -w kernel.perf_event_paranoid=-1 > /dev/null; lscpu | grep "Model name"
sudo apt-get update > /dev/null; sudo apt-get install -y gcc-multilib > /dev/null 2>&1; $CC --version | head -1
mkdir -p dl c && cd dl
for f in dickens mozilla samba webster osdb; do curl -sSLf --retry 5 -o $f.zip https://raw.githubusercontent.com/MiloszKrajewski/SilesiaCorpus/master/$f.zip; python3 -m zipfile -e $f.zip . && rm $f.zip; head -c 8388608 $f > ../c/$f; head -c 1048576 $f > ../c/$f.1m; done
cd ..; mkdir -p src; for v in base fin pad; do mkdir src/$v && cp -r lib src/$v/lib; if [ $v != base ]; then patch -s -p1 -d src/$v < lab/$v.patch; fi; done
set +e
for A in "-m32 -march=i686" "-m32 -march=i686 -msse"; do
  echo "#### $CC $A : $(echo 'int x;' | $CC $A -dM -E -x c - | grep -c __SSE__) SSE macros"
  d=b$(echo "$A" | tr -dc 'a-z0-9'); CF="-O3 $A" python3 lab/lay2.py build $d 12 base:src/base fin:src/fin pad:src/pad || continue
  python3 lab/lay2.py run $d 12 2 "base fin pad" c/samba:13:0:1 c/mozilla:13:0:1 c/samba:16:0:1 c/webster:16:0:1 c/osdb:16:0:1 c/dickens:17:0:1 c/samba:19:0:1 c/mozilla:19:0:1 c/mozilla:22:0:1 c/samba.1m:16:300000:2 c/mozilla.1m:22:300000:1 c/samba.1m:16:4096:2
done
echo "#### the generated wrapper, no SSE"; awk '/^ZSTD_btGetAllMatches_prefetch_noDict_3:/{p=1} p{print} /\.cfi_endproc/{if(p) exit}' bm32marchi686/fin/zstd_opt.s | grep -v "^\s*\.\(cfi\|loc\|file\)" | head -60
