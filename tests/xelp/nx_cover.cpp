// SPDX-License-Identifier: BSD-2-Clause
// Compile every entry point of the given .metallib files for one GPU and count what works.
//   nx_cover [-pci a7a1] [-v] [-asm dir] file.metallib...
#include "air_to_nir/air_to_nir_cabi.h"
#include "nx_air.h"
#include "nx_compile.h"

#include <algorithm>
#include <chrono>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <map>
#include <string>
#include <vector>

int main(int argc, char **argv)
{
    nx_devinfo dev;
    uint32_t pci = 0xa7a1;
    bool verbose = false;
    std::string out;
    std::vector<std::string> files;
    for (int i = 1; i < argc; i++) {
        if (!strcmp(argv[i], "-pci")) pci = (uint32_t)strtoul(argv[++i], NULL, 16);
        else if (!strcmp(argv[i], "-v")) verbose = true;
        else if (!strcmp(argv[i], "-asm")) out = argv[++i];
        else files.push_back(argv[i]);
    }
    if (nx_devinfo_init_from_pci(&dev, pci) != 0) { fprintf(stderr, "device %04x not in this build\n", pci); return 2; }
    nx_compile_set_target(&dev);
    unsigned total = 0, good = 0, simd[4] = {}, spilled = 0, fc = 0;
    double ms = 0;
    std::map<std::string, unsigned> why;
    for (const std::string &path : files) {
        FILE *f = fopen(path.c_str(), "rb");
        if (!f) continue;
        std::vector<unsigned char> buf;
        unsigned char tmp[65536];
        for (size_t n; (n = fread(tmp, 1, sizeof(tmp), f)) > 0;) buf.insert(buf.end(), tmp, tmp + n);
        fclose(f);
        char err[512] = {};
        nx_air_module *m = nx_air_parse(buf.data(), buf.size(), err, sizeof(err));
        if (!m) { why[std::string("parse: ") + err]++; continue; }
        unsigned ft = 0, fg = 0;
        for (size_t i = 0; i < nx_air_function_count(m); i++) {
            const nx_air_stage st = nx_air_function_stage(m, i);
            const char *name = nx_air_function_name(m, i);
            total++; ft++;
            /* Function constants: give every required one a zero. */
            nx_air_func_constant_info info[64];
            const size_t nfc = nx_air_function_constant_list(m, i, info, 64);
            std::vector<nx_air_func_constant> vals;
            for (size_t k = 0; k < nfc && k < 64; k++) {
                nx_air_func_constant v{};
                v.index = info[k].index; v.type = info[k].type; v.size = 16;
                vals.push_back(v);
            }
            if (nfc) fc++;
            nx_air_options o{};
            NmAirInlineSamplerInfo samplers[NX_AIR_MAX_INLINE_SAMPLERS] = {};
            o.inline_samplers = samplers;
            o.func_constants = vals.data();
            o.func_constant_count = (uint32_t)vals.size();
            if (st == NX_AIR_STAGE_KERNEL) { o.local_size[0] = 8; o.local_size[1] = 8; o.local_size[2] = 1; }
            const auto t0 = std::chrono::steady_clock::now();
            struct nir_shader *nir = nx_air_to_nir_ex(m, i, nx_compile_nir_options(st), &o, err, sizeof(err));
            nx_shader_bin bin{};
            int r = -1;
            if (nir) { r = nx_compile(st, &dev, nir, &bin, err, sizeof(err)); nx_nir_destroy(nir); }
            ms += std::chrono::duration<double, std::milli>(std::chrono::steady_clock::now() - t0).count();
            if (r != 0) {
                std::string w = err;
                for (char &c : w) if (c >= '0' && c <= '9') c = '#';
                why[(nir ? "isa: " : "air: ") + w.substr(0, 110)]++;
                if (verbose) printf("  FAIL %s: %s\n", name, err);
                continue;
            }
            good++; fg++;
            simd[bin.simd == 8 ? 0 : bin.simd == 16 ? 1 : 2]++;
            if (bin.scratch_bytes) spilled++;
            if (verbose)
                printf("  ok %-14s stage=%d simd=%u size=%zu thr=%u push=%u+%u scratch=%u x %u slm=%u bar=%u surf=%u\n",
                       name, st, bin.simd, bin.size, bin.threads, bin.cs_push_cross_regs,
                       bin.cs_push_per_thread_regs, bin.scratch_bytes, bin.scratch_threads, bin.slm_size,
                       bin.uses_barrier, bin.surface_count);
            if (!out.empty()) {
                FILE *g = fopen((out + "/" + name + ".bin").c_str(), "wb");
                if (g) { fwrite(bin.code, 1, bin.size, g); fclose(g); }
            }
            nx_shader_bin_destroy(&bin);
        }
        nx_air_module_destroy(m);
        printf("%-90s %4u / %4u\n", path.size() > 90 ? path.c_str() + path.size() - 90 : path.c_str(), fg, ft);
    }
    printf("TOTAL %u of %u compile (%.1f%%), simd8=%u simd16=%u simd32=%u, spill=%u, with constants=%u, %.1f ms each\n",
           good, total, total ? 100.0 * good / total : 0.0, simd[0], simd[1], simd[2], spilled, fc, total ? ms / total : 0.0);
    std::vector<std::pair<unsigned, std::string>> w;
    for (auto &k : why) w.push_back({ k.second, k.first });
    std::sort(w.rbegin(), w.rend());
    for (size_t i = 0; i < w.size() && i < 40; i++) printf("%6u  %s\n", w[i].first, w[i].second.c_str());
    return 0;
}
