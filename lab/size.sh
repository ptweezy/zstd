#!/bin/bash
# exact sizes of the library, several builds, every version
V="base cand new n2"; J=$(nproc)
for v in $V; do mkdir -p src/$v; git archive HEAD lib | tar x -C src/$v; if [ $v != base ]; then patch -s -p1 -d src/$v < lab/$v.patch; fi; done
row() { # title, then the make arguments
  t="$1"; shift; l=""; b=0
  for v in $V; do
    make -C src/$v/lib clean > /dev/null 2>&1; rm -rf src/$v/lib/obj
    if ! make -C src/$v/lib -j$J libzstd "$@" > log.$v 2>&1; then echo "BUILD FAILED: $t $v"; tail -5 log.$v; return; fi
    so=$(ls src/$v/lib/libzstd.so.*.*.* | head -1); cp $so t.so; strip --strip-unneeded t.so; s=$(size t.so | awk 'NR==2{print $1+$2+$3}'); f=$(stat -c %s t.so)
    if [ $v = base ]; then b=$s; bf=$f; l="base $s bytes (file $f)"; else l="$l  $v $(printf %+d $((s-b))) ($(awk "BEGIN{printf \"%+.3f%%\",100*($s-$b)/$b}"), file $(printf %+d $((f-bf))))"; fi
  done
  printf "%-46s %s\n" "$t" "$l"
}
for cc in $1; do
  echo "#### $cc: $($cc --version | head -1)"
  row "default" CC=$cc
  row "-O2" CC=$cc CFLAGS=-O2
  row "-Os" CC=$cc CFLAGS=-Os
  row "ZSTD_LIB_MINIFY=1" CC=$cc ZSTD_LIB_MINIFY=1
  row "no compressor above fast" CC=$cc ZSTD_LIB_EXCLUDE_COMPRESSORS_DFAST_AND_UP=1
  row "no compressor above dfast" CC=$cc ZSTD_LIB_EXCLUDE_COMPRESSORS_GREEDY_AND_UP=1
done
echo "#### warnings as errors, with parts switched off"
for cc in $1; do for v in new n2; do for d in "" -DNO_PREFETCH -DZSTD_NO_INLINE -DZSTD_EXCLUDE_BTLAZY2_BLOCK_COMPRESSOR -DZSTD_EXCLUDE_BTOPT_BLOCK_COMPRESSOR -DZSTD_EXCLUDE_BTULTRA_BLOCK_COMPRESSOR "-DZSTD_EXCLUDE_BTOPT_BLOCK_COMPRESSOR -DZSTD_EXCLUDE_BTULTRA_BLOCK_COMPRESSOR" "-DZSTD_EXCLUDE_BTOPT_BLOCK_COMPRESSOR -DZSTD_EXCLUDE_BTULTRA_BLOCK_COMPRESSOR -DZSTD_EXCLUDE_BTLAZY2_BLOCK_COMPRESSOR" "-DDEBUGLEVEL=2" "-std=c99 -pedantic" "-std=gnu90 -Wdeclaration-after-statement -Wno-long-long"; do
  r=""; for f in zstd_opt zstd_lazy; do $cc -O2 -Wall -Wextra -Wundef -Wshadow -Wstrict-prototypes -Wpointer-arith -Wunused -Werror $d -Isrc/$v/lib -c src/$v/lib/compress/$f.c -o /dev/null 2> err.txt || r="$r $f FAILED: $(grep -m2 error err.txt)"; done; echo "$cc $v [$d] ${r:-ok}"
done; done; done
