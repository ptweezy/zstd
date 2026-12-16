#!/bin/bash
# where do the extra cycles go ? only useful on Neoverse N2
lscpu | grep "Model name"; if ! lscpu | grep -q "Neoverse-N2"; then echo "not an N2, nothing to do"; exit 0; fi
$CC --version | head -1; sudo sysctl -w kernel.perf_event_paranoid=-1 > /dev/null
sudo apt-get update > /dev/null; sudo apt-get install -y linux-tools-common linux-tools-$(uname -r) > /dev/null 2>&1; P=$(command -v perf || ls /usr/lib/linux-tools/*/perf | head -1); $P --version
mkdir -p dl c && cd dl
for f in mozilla samba; do curl -sSLf --retry 5 -o $f.zip https://raw.githubusercontent.com/MiloszKrajewski/SilesiaCorpus/master/$f.zip; python3 -m zipfile -e $f.zip . && rm $f.zip; head -c 262144 $f > ../c/$f.q; tail -c +3000001 $f | head -c 262144 > ../c/$f.r; done
cd ..; mkdir -p src; for v in base fin pad; do mkdir src/$v && cp -r lib src/$v/lib; if [ $v != base ]; then patch -s -p1 -d src/$v < lab/$v.patch; fi; done
python3 lab/lay2.py build bin 6 base:src/base fin:src/fin pad:src/pad
python3 lab/lay2.py run bin 6 2 "base fin pad" c/mozilla.r:13:262144:8
$P list 2>/dev/null | grep -oE "^ +(stall[a-z_0-9]*|[a-z0-9_]*(refill|align_lat|walk|forward|replay|flush)[a-z_0-9]*)" | sort -u | tr '\n' ' '; echo
for E in "cycles,instructions,stall_backend,stall_frontend,stall_backend_mem" "cycles,l1d_cache_refill,l2d_cache_refill,l1d_tlb_refill,l2d_tlb_refill" "cycles,dtlb_walk,unaligned_ldst_spec,op_spec,op_retired" "cycles,ld_align_lat,st_align_lat,l3d_cache_refill,bus_access" "cycles,inst_spec,br_mis_pred_retired,ld_spec,st_spec"; do
  for k in 0 3; do for v in base fin; do $P stat -x, -e $E ./bin/$v/x$k 13 262144 60 c/mozilla.r 2>&1 >/dev/null | awk -F, -v n="$v x$k" 'BEGIN{printf "%-9s",n} {printf "  %s=%.1fM",$3,$1/1e6} END{print ""}'; done; done
done
for k in 0 3; do for v in base fin; do $P record -e cycles -F 8000 -o $v$k.data ./bin/$v/x$k 13 262144 200 c/mozilla.r > /dev/null 2>&1; echo "== $v layout $k"; $P report -i $v$k.data --stdio --sort symbol -n 2>/dev/null | grep -E "^ +[0-9]" | head -5; done; done
for v in base fin; do for f in ZSTD_compressBlock_opt0 ZSTD_btGetAllMatches_noDict_4 ZSTD_insertBt1.constprop; do s=$($P report -i ${v}0.data --stdio --sort symbol 2>/dev/null | grep -oE "ZSTD_[A-Za-z0-9_.]+" | grep "^$f" | head -1); echo "######## annotate $v $s"; $P annotate -i ${v}0.data --stdio -s $s 2>/dev/null | grep -vE "^\s*$" | grep -E "^ +[0-9]+\.[0-9]+ " | sort -rn | head -28; done; done
for v in base fin; do echo "######## asm $v"; awk '/^ZSTD_compressBlock_opt0:/{p=1} p{print} /\.cfi_endproc/{if(p) exit}' bin/$v/zstd_opt.s | grep -v "^\s*\.\(cfi\|loc\|file\)"; done
