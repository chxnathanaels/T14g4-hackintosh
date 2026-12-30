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
    auto finish = [&]() {
        if (name.empty())
            return;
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
    printf("batches=%lu bad=%lu\n", batches, bad);
    return bad ? 1 : 0;
}
