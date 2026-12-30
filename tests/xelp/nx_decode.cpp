// SPDX-License-Identifier: BSD-2-Clause
// Decodes the output of nx_dump with Mesa's own batch decoder and fails on anything the
// hardware description does not know or that breaks an Xe-LP addressing rule.
#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <map>
#include <string>
#include <vector>

#include "dev/intel_device_info.h"
#include "decoder/intel_decoder.h"

int main(int argc, char **argv)
{
    const int pci = argc > 1 ? (int)strtoul(argv[1], NULL, 16) : 0xa7a1;
    const bool verbose = argc > 2 && !strcmp(argv[2], "-v");
    const int only = argc > 3 ? atoi(argv[3]) : -1;
    struct intel_device_info info;
    memset(&info, 0, sizeof(info));
    if (!intel_get_device_info_from_pci_id(pci, &info))
        return 2;
    struct intel_spec *spec = intel_spec_load(&info);
    char line[4096];
    std::string name;
    std::vector<uint32_t> dw;
    std::map<std::string, unsigned long> count;
    unsigned long bad = 0, batches = 0;
    struct Bo { uint64_t va; uint64_t size; std::map<uint64_t, uint32_t> words; };
    std::vector<Bo> bos;   /* only in dumps of the driver itself (nx_backend_null) */
    unsigned long addresses = 0, surfaces = 0;
    auto find_bo = [&](uint64_t a) -> Bo * {
        for (Bo &b : bos)
            if (a >= b.va && a < b.va + b.size)
                return &b;
        return nullptr;
    };
    auto word = [&](uint64_t a) -> uint32_t {
        Bo *b = find_bo(a);
        if (!b)
            return 0;
        auto it = b->words.find(a - b->va);
        return it == b->words.end() ? 0 : it->second;
    };
    auto finish = [&]() {
        if (name.empty())
            return;
        uint64_t surface_base = 0;
        std::map<std::string, uint32_t> bt_ptr, bt_count;
        batches++;
        const bool blt = name.compare(0, 3, "blt") == 0;
        const enum intel_engine_class engine = blt ? INTEL_ENGINE_CLASS_COPY : INTEL_ENGINE_CLASS_RENDER;
        const char *pipeline = "";
        const int id = atoi(name.c_str() + name.find('#') + 1);
        for (size_t i = 0; i < dw.size();) {
            const struct intel_group *g = intel_spec_find_instruction(spec, engine, &dw[i]);
            const int len = g ? intel_group_get_length(g, &dw[i]) : -1;
            if (!g || len <= 0 || i + (size_t)len > dw.size()) {
                printf("BAD %s dw[%zu]=%08x (%s len %d)\n", name.c_str(), i, dw[i],
                       g ? intel_group_get_name(g) : "unknown", len);
                bad++;
                break;
            }
            const char *n = intel_group_get_name(g);
            count[n]++;
            if (!strcmp(n, "PIPELINE_SELECT"))
                pipeline = (dw[i] & 3) == 2 ? "gpgpu" : "3d";
            /* Non-pipelined base addresses must latch in 3D mode (Wa_1607854226). */
            if (!strcmp(n, "STATE_BASE_ADDRESS") && info.verx10 == 120 && !strcmp(pipeline, "gpgpu")) {
                printf("BAD %s STATE_BASE_ADDRESS while in GPGPU mode\n", name.c_str());
                bad++;
            }
            if (!bos.empty()) {
                struct intel_field_iterator it;
                intel_field_iterator_init(&it, g, &dw[i], 0, false);
                bool post_sync = strcmp(n, "PIPE_CONTROL") != 0;
                while (intel_field_iterator_next(&it)) {
                    if (!strcmp(it.name, "Post Sync Operation") && it.raw_value)
                        post_sync = true;
                    if (!strcmp(it.name, "Surface State Base Address"))
                        surface_base = it.raw_value & ~0xfffull;
                    if (strstr(it.name, "Binding Table") && strstr(it.name, "Pointer"))
                        bt_ptr[strrchr(n, 0x5f) + 1] = (uint32_t)it.raw_value;
                    if (!strcmp(it.name, "Binding Table Entry Count"))
                        bt_count[n + 8] = (uint32_t)it.raw_value;
                    if (it.field->type.kind != intel_type::INTEL_TYPE_ADDRESS || !it.raw_value)
                        continue;
                    if (!post_sync || !strcmp(it.name, "Scratch Space Base Pointer"))
                        continue;
                    addresses++;
                    if (!find_bo(it.raw_value)) {
                        printf("BAD %s %s.%s = %llx is in no submitted buffer\n", name.c_str(), n, it.name,
                               (unsigned long long)it.raw_value);
                        bad++;
                    }
                }
            }
            if (!strcmp(n, "3DPRIMITIVE"))
                for (const char *stage : { "VS", "PS" })
                    for (uint32_t e = 0; e < bt_count[stage]; e++) {
                        const uint32_t ss = word(surface_base + bt_ptr[stage] + e * 4);
                        if (!ss && !(e == 0 && *stage == 'P'))
                            continue;
                        uint32_t d[16];
                        for (int q = 0; q < 16; q++)
                            d[q] = word(surface_base + ss + q * 4);
                        const uint32_t type = d[0] >> 29;
                        const uint64_t base = d[8] | (uint64_t)d[9] << 32;
                        surfaces++;
                        if (type == 7)
                            continue;
                        const uint64_t rows = (d[2] >> 16 & 0x3fff) + 1, pitch = (d[3] & 0x3ffff) + 1;
                        const uint32_t tile = d[0] >> 12 & 3;
                        const Bo *b = find_bo(base);
                        const uint64_t aligned = tile == 3 ? (rows + 31) & ~31ull : rows;
                        /* the last row of a linear surface may end before its pitch does */
                        const uint64_t need = type == 4 ? 1 : aligned * pitch - (tile ? 0 : pitch - 1);
                        if (!b || base + need > b->va + b->size) {
                            printf("BAD %s %s surface %u: type %u base %llx rows %llu pitch %llu tile %u outside its buffer\n",
                                   name.c_str(), stage, e, type, (unsigned long long)base,
                                   (unsigned long long)rows, (unsigned long long)pitch, tile);
                            bad++;
                        }
                    }
            if (verbose && (only < 0 || only == id)) {
                printf("%s:\n", n);
                struct intel_field_iterator it;
                intel_field_iterator_init(&it, g, &dw[i], 0, false);
                while (intel_field_iterator_next(&it)) {
                    if (it.start_bit < 32 && it.field->has_default)
                        continue;
                    printf("    %s: %s\n", it.name, it.value);
                }
            }
            i += (size_t)len;
        }
    };
    while (fgets(line, sizeof(line), stdin)) {
        if (!strncmp(line, "== ", 3)) {
            finish();
            name = line + 3;
            if (!name.empty() && name.back() == '\n')
                name.pop_back();
            dw.clear();
            bos.clear();
        } else if (!strncmp(line, "#bo ", 4)) {
            unsigned long long va = 0, size = 0;
            sscanf(line + 4, "%llx %llx", &va, &size);
            bos.push_back({ va, size, {} });
        } else if (line[0] == '@' && !bos.empty()) {
            char *p = line + 1, *end = NULL;
            uint64_t at = strtoull(p, &end, 16);
            for (p = end; bos.back().words.size() < 4000000;) {
                const unsigned long v = strtoul(p, &end, 16);
                if (end == p)
                    break;
                if (v)
                    bos.back().words[at] = (uint32_t)v;
                at += 4;
                p = end;
            }
        } else if (line[0] != '@' && strncmp(line, "bt", 2)) {
            char *p = line;
            char *end = NULL;
            for (;;) {
                const unsigned long v = strtoul(p, &end, 16);
                if (end == p)
                    break;
                dw.push_back((uint32_t)v);
                p = end;
            }
        }
    }
    finish();
    if (!verbose)
        for (auto &c : count)
            printf("%8lu %s\n", c.second, c.first.c_str());
    printf("batches=%lu addresses=%lu surfaces=%lu bad=%lu\n", batches, addresses, surfaces, bad);
    return bad ? 1 : 0;
}
