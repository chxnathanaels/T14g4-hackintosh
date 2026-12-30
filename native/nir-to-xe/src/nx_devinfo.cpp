// SPDX-License-Identifier: BSD-2-Clause
// NativeXe - Mesa device description corrected with what the kernel reports.
//
// Mesa itself does this in intel_get_device_info_from_fd(), which needs libdrm; the steps
// for i915 on gfx12 are repeated here on top of the PCI id table.

#include "nx_devinfo.h"

#include <errno.h>
#include <string.h>

#include <map>
#include <mutex>

#include "dev/intel_device_info.h"

namespace {
std::mutex g_mu;
std::map<uint32_t, intel_device_info> g_info; /* node addresses stay valid */

void set_scratch_ids(intel_device_info *info)
{
    /* init_max_scratch_ids(): thread ids are counted as 8 per EU and 16 EUs per dual
     * subslice, up to the highest enabled one. */
    const unsigned compute = 16 * 8 * intel_device_info_dual_subslice_id_bound(info);
    if (info->verx10 >= 125) {
        for (unsigned i = MESA_SHADER_VERTEX; i <= MESA_SHADER_COMPUTE; i++)
            info->max_scratch_ids[i] = compute;
        return;
    }
    info->max_scratch_ids[MESA_SHADER_VERTEX] = info->max_vs_threads;
    info->max_scratch_ids[MESA_SHADER_TESS_CTRL] = info->max_tcs_threads;
    info->max_scratch_ids[MESA_SHADER_TESS_EVAL] = info->max_tes_threads;
    info->max_scratch_ids[MESA_SHADER_GEOMETRY] = info->max_gs_threads;
    info->max_scratch_ids[MESA_SHADER_FRAGMENT] = info->max_wm_threads;
    info->max_scratch_ids[MESA_SHADER_COMPUTE] = compute;
}

intel_device_info *lookup(uint32_t pci)
{
    auto it = g_info.find(pci);
    if (it != g_info.end())
        return &it->second;
    intel_device_info info;
    memset(&info, 0, sizeof(info));
    if (!intel_get_device_info_from_pci_id((int)pci, &info))
        return nullptr;
    set_scratch_ids(&info);
    return &(g_info[pci] = info);
}
} // namespace

extern "C" const struct intel_device_info *nx_intel_info(uint32_t pci_device)
{
    std::lock_guard<std::mutex> lock(g_mu);
    return lookup(pci_device);
}

extern "C" int nx_devinfo_set_topology(uint32_t pci_device, const nx_topology *t)
{
    if (!t || !t->max_slices || t->max_slices > 8 || !t->max_subslices || !t->max_eus_per_subslice)
        return -EINVAL;
    std::lock_guard<std::mutex> lock(g_mu);
    intel_device_info *info = lookup(pci_device);
    if (!info)
        return -ENODEV;
    const unsigned eu_bytes = DIV_ROUND_UP(t->max_eus_per_subslice, 8u);
    const unsigned ss_len = t->max_slices * t->subslice_stride;
    const unsigned eu_len = t->eu_stride * t->max_subslices * t->max_slices;
    if (t->data_len > sizeof(t->data) || t->subslice_offset + ss_len > t->data_len ||
        t->eu_offset + eu_len > t->data_len || ss_len > sizeof(info->subslice_masks) ||
        eu_len > sizeof(info->eu_masks) || t->eu_stride != eu_bytes)
        return -EINVAL;
    if (!(t->data[0] & ((1u << t->max_slices) - 1)))
        return -EINVAL;

    intel_device_info_topology_reset_masks(info);
    info->subslice_slice_stride = t->subslice_stride;
    info->eu_subslice_stride = eu_bytes;
    info->eu_slice_stride = t->max_subslices * eu_bytes;
    memcpy(&info->slice_masks, t->data, DIV_ROUND_UP(t->max_slices, 8u));
    info->max_slices = t->max_slices;
    info->max_subslices_per_slice = t->max_subslices;
    info->max_eus_per_subslice = t->max_eus_per_subslice;
    memcpy(info->subslice_masks, &t->data[t->subslice_offset], ss_len);
    memcpy(info->eu_masks, &t->data[t->eu_offset], eu_len);
    intel_device_info_topology_update_counts(info);
    if (!info->subslice_total) {
        g_info.erase(pci_device);
        return -EINVAL;
    }
    intel_device_info_update_pixel_pipes(info, info->subslice_masks);
    intel_device_info_update_l3_banks(info);
    set_scratch_ids(info);
    return 0;
}
