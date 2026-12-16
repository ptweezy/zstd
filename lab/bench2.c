/* bench2 LEVEL CHUNK PASSES FILE : best pass of each counter. prints: cpu_ns cycles instructions branch_misses csize hash */
#if defined(__linux__)
#  define _GNU_SOURCE
#  include <linux/perf_event.h>
#  include <sys/syscall.h>
#  include <unistd.h>
#elif defined(__APPLE__)
#  include <libproc.h>
#  include <unistd.h>
#endif
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>
#define ZSTD_STATIC_LINKING_ONLY
#include "zstd.h"
#define XXH_STATIC_LINKING_ONLY
#include "common/xxhash.h"
typedef unsigned long long u64;
static int fd[3] = {-1,-1,-1};
static void setup(void)
{
#if defined(__linux__)
    static const u64 ev[3] = { PERF_COUNT_HW_CPU_CYCLES, PERF_COUNT_HW_INSTRUCTIONS, PERF_COUNT_HW_BRANCH_MISSES };
    int i;
    for (i = 0; i < 3; i++) {
        struct perf_event_attr a; memset(&a, 0, sizeof(a));
        a.type = PERF_TYPE_HARDWARE; a.size = sizeof(a); a.config = ev[i]; a.exclude_kernel = 1; a.exclude_hv = 1;
        fd[i] = (int)syscall(SYS_perf_event_open, &a, 0, -1, -1, 0);
    }
#endif
}
static void sample(u64 v[4])
{
    struct timespec t; v[1] = v[2] = v[3] = 0;
#if defined(_WIN32)
    timespec_get(&t, TIME_UTC);
#else
    clock_gettime(CLOCK_PROCESS_CPUTIME_ID, &t);
#endif
    v[0] = (u64)t.tv_sec * 1000000000ULL + (u64)t.tv_nsec;
#if defined(__linux__)
    { int i; for (i = 0; i < 3; i++) if (fd[i] >= 0 && read(fd[i], &v[1+i], 8) != 8) v[1+i] = 0; }
#elif defined(__APPLE__)
    { struct rusage_info_v4 r; if (proc_pid_rusage(getpid(), RUSAGE_INFO_V4, (rusage_info_t*)&r) == 0) { v[1] = r.ri_cycles; v[2] = r.ri_instructions; } }
#endif
}
/* streaming, without announcing the input size : zstd then uses its largest tables */
static size_t compressUnknownSize(ZSTD_CCtx* cctx, void* dst, size_t cap, const void* src, size_t len)
{
    ZSTD_inBuffer in = { src, len, 0 }; ZSTD_outBuffer out = { dst, cap, 0 }; size_t r;
    ZSTD_CCtx_reset(cctx, ZSTD_reset_session_only);
    r = ZSTD_compressStream2(cctx, &out, &in, ZSTD_e_continue); if (ZSTD_isError(r) || in.pos != len) return (size_t)-1;
    r = ZSTD_compressStream2(cctx, &out, &in, ZSTD_e_end); if (r != 0) return (size_t)-1;
    return out.pos;
}
int main(int argc, char** argv)
{
    int const stream = getenv("BENCH_STREAM") != NULL;
    int const level = atoi(argv[1]), passes = atoi(argv[3]);
    size_t const chunk = (size_t)atol(argv[2]);
    FILE* const in = fopen(argv[4], "rb");
    size_t n, cs = 0, step, cap, p; int r, i;
    u64 best[4] = { ~0ULL, ~0ULL, ~0ULL, ~0ULL }, hash = 0;
    char *src, *dst; ZSTD_CCtx* const cctx = ZSTD_createCCtx();
    if (!in || argc < 5) return 1;
    fseek(in, 0, SEEK_END); n = (size_t)ftell(in); rewind(in);
    src = (char*)malloc(n + 1); if (fread(src, 1, n, in) != n) return 1;
    step = chunk ? chunk : n; cap = ZSTD_compressBound(step);
    dst = (char*)malloc(cap); memset(dst, 1, cap);
    ZSTD_CCtx_setParameter(cctx, ZSTD_c_compressionLevel, level);
    if (getenv("BENCH_DICT") != NULL) {   /* digested dictionary, attached to small inputs, copied for the others */
        FILE* const df = fopen(getenv("BENCH_DICT"), "rb"); size_t dn; char* dict; ZSTD_CDict* cdict;
        if (!df) return 1;
        fseek(df, 0, SEEK_END); dn = (size_t)ftell(df); rewind(df);
        dict = (char*)malloc(dn); if (fread(dict, 1, dn, df) != dn) return 1;
        cdict = ZSTD_createCDict(dict, dn, level);
        if (!cdict || ZSTD_isError(ZSTD_CCtx_refCDict(cctx, cdict))) return 1;
    }
    setup();
    for (r = 0; r < passes; r++) {
        u64 a[4], b[4];
        cs = 0; sample(a);
        for (p = 0; p < n; p += step) {
            size_t const len = n - p < step ? n - p : step;
            size_t const c = stream ? compressUnknownSize(cctx, dst, cap, src + p, len) : ZSTD_compress2(cctx, dst, cap, src + p, len);
            if (ZSTD_isError(c)) return 2;
            cs += c; if (r == 0) hash = hash * 31 + XXH64(dst, c, 0);
        }
        sample(b);
        for (i = 0; i < 4; i++) if (b[i] - a[i] < best[i]) best[i] = b[i] - a[i];
    }
    printf("%llu %llu %llu %llu %lu %016llx\n", best[0], best[1], best[2], best[3], (unsigned long)cs, hash);
    return 0;
}
