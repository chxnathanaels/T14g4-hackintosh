/* SPDX-License-Identifier: BSD-2-Clause */
/* NativeXe - Mesa device description corrected with what the kernel reports. */
#pragma once

#include <stdint.h>

struct intel_device_info;

#ifdef __cplusplus
extern "C" {
#endif

/* drm_i915_query_topology_info without its variable length tail. */
typedef struct nx_topology {
    uint16_t max_slices, max_subslices, max_eus_per_subslice;
    uint16_t subslice_offset, subslice_stride, eu_offset, eu_stride;
    uint16_t data_len;
    uint8_t data[256];
} nx_topology;

/* Remember which units are really enabled.  Without it Mesa's table describes the full
 * chip: wrong thread limits, L3 size, URB size and pixel pipe balance on parts with
 * units fused off (an 80 EU Raptor Lake-U has 5 of 6 dual subslices). */
int nx_devinfo_set_topology(uint32_t pci_device, const nx_topology *t);

/* Corrected description, or NULL for an unknown id.  Valid for the process lifetime. */
const struct intel_device_info *nx_intel_info(uint32_t pci_device);

#ifdef __cplusplus
}
#endif
