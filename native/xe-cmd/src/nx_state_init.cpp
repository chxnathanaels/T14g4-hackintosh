// SPDX-License-Identifier: BSD-2-Clause
// NativeXe - one-time hardware setup for a new render context.
//
// Xe-LP (gfx 12.0) only.  Mirrors what ANV programs once per queue
// (genX_init_state.c: init_render_queue_state / init_common_queue_state), because a
// fresh i915 context leaves several of these at values the hardware docs forbid.
// On 12.5+ this file emits nothing, so that path stays exactly as it was.

#include "nx_cmd.h"
#include "nx_devinfo.h"

#include <assert.h>
#include <errno.h>
#include <stdint.h>
#include <string.h>

#include "dev/intel_device_info.h"
extern "C" {
#include "intel/common/intel_l3_config.h"
#include "intel/common/intel_pixel_hash.h"
#include "intel/common/intel_sample_positions.h"
}

struct NxInitGenUserData {
    int unused;
};

#define __gen_user_data struct NxInitGenUserData
#define __gen_address_type uint64_t

static uint64_t nx_init_combine_address(struct NxInitGenUserData *data, void *location,
                                        uint64_t addr, uint32_t delta)
{
    (void)data;
    (void)location;
    return addr + delta;
}

#define __gen_combine_address nx_init_combine_address

#include "genxml/gen_macros.h"
#include "genxml/genX_pack.h"

#if GFX_VERx10 < 125
namespace {

template <typename T, typename Pack>
int emit(nx_cmd_buf *c, size_t length, const T &st, Pack pack)
{
    uint32_t dw[64] = {};
    assert(length <= 64);
    pack(nullptr, dw, &st);
    return nx_cmd_emit_array(c, dw, length);
}

template <typename T, typename Pack>
int emit_reg(nx_cmd_buf *c, uint32_t reg, const T &st, Pack pack)
{
    uint32_t dw = 0;
    pack(nullptr, &dw, &st);
    struct GENX(MI_LOAD_REGISTER_IMM) lri = { GENX(MI_LOAD_REGISTER_IMM_header) };
    lri.RegisterOffset = reg;
    lri.DataDWord = dw;
    return emit(c, GENX(MI_LOAD_REGISTER_IMM_length), lri, GENX(MI_LOAD_REGISTER_IMM_pack));
}

#define NX_EMIT(cmd, st) \
    do { \
        const int nx_ret = emit(c, GENX(cmd##_length), st, GENX(cmd##_pack)); \
        if (nx_ret) \
            return nx_ret; \
    } while (0)
#define NX_REG(reg, st) \
    do { \
        const int nx_ret = emit_reg(c, GENX(reg##_num), st, GENX(reg##_pack)); \
        if (nx_ret) \
            return nx_ret; \
    } while (0)

/* Spread pixels over the pixel pipes in proportion to their dual subslices.  Parts
 * with an uneven split (a Raptor Lake-U with 80 EUs has 2+2+1) lose fill rate
 * without this, because the default hash treats all three pipes as equal. */
int emit_pixel_hashing(nx_cmd_buf *c, const struct intel_device_info *info)
{
    unsigned ppipes_of[3] = {};
    for (unsigned n = 0; n < 3; n++)
        for (unsigned p = 0; p < 3; p++)
            ppipes_of[n] += info->ppipe_subslices[p] == n;
    if (ppipes_of[2] == 3 || ppipes_of[0] == 2)
        return 0;

    struct GENX(3DSTATE_SUBSLICE_HASH_TABLE) t = { GENX(3DSTATE_SUBSLICE_HASH_TABLE_header) };
    t.SliceHashControl[0] = TABLE_0;
    if (ppipes_of[2] == 2 && ppipes_of[0] == 1)
        intel_compute_pixel_hash_table_3way(8, 16, 2, 2, 0, t.TwoWayTableEntry[0]);
    else if (ppipes_of[2] == 1 && ppipes_of[1] == 1 && ppipes_of[0] == 1)
        intel_compute_pixel_hash_table_3way(8, 16, 3, 3, 0, t.TwoWayTableEntry[0]);

    if (ppipes_of[2] == 2 && ppipes_of[1] == 1)
        intel_compute_pixel_hash_table_3way(8, 16, 5, 4, 0, t.ThreeWayTableEntry[0]);
    else if (ppipes_of[2] == 2 && ppipes_of[0] == 1)
        intel_compute_pixel_hash_table_3way(8, 16, 2, 2, 0, t.ThreeWayTableEntry[0]);
    else if (ppipes_of[2] == 1 && ppipes_of[1] == 1 && ppipes_of[0] == 1)
        intel_compute_pixel_hash_table_3way(8, 16, 3, 3, 0, t.ThreeWayTableEntry[0]);
    else
        return 0; /* a split the tables do not describe: keep the default hash */
    NX_EMIT(3DSTATE_SUBSLICE_HASH_TABLE, t);

    struct GENX(3DSTATE_3D_MODE) mode = { GENX(3DSTATE_3D_MODE_header) };
    mode.SubsliceHashingTableEnable = true;
    mode.SubsliceHashingTableEnableMask = true;
    NX_EMIT(3DSTATE_3D_MODE, mode);
    return 0;
}

} // namespace
#endif /* GFX_VERx10 < 125 */

extern "C" int nx_cmd_emit_context_init(nx_cmd_buf *c, uint32_t pci_device, uint64_t scratch_addr)
{
    if (!c)
        return -EINVAL;
#if GFX_VERx10 >= 125
    (void)pci_device;
    (void)scratch_addr;
    return 0;
#else
    if (!scratch_addr || (scratch_addr & 7u))
        return -EINVAL;
    const struct intel_device_info *known = nx_intel_info(pci_device);
    if (!known || known->verx10 != GFX_VERx10)
        return -ENODEV;
    const struct intel_device_info &info = *known;

    {
        struct GENX(PIPE_CONTROL) pc = { GENX(PIPE_CONTROL_header) };
        pc.CommandStreamerStallEnable = true;
        pc.HDCPipelineFlushEnable = true;
        pc.RenderTargetCacheFlushEnable = true;
        pc.DepthCacheFlushEnable = true;
        pc.DepthStallEnable = true;
        pc.PostSyncOperation = WriteImmediateData;
        pc.Address = scratch_addr;
        NX_EMIT(PIPE_CONTROL, pc);

        struct GENX(PIPELINE_SELECT) ps = { GENX(PIPELINE_SELECT_header) };
        ps.MaskBits = 0x13;
        ps.MediaSamplerDOPClockGateEnable = true;
        ps.PipelineSelection = _3D;
        NX_EMIT(PIPELINE_SELECT, ps);
    }

    struct GENX(3DSTATE_AA_LINE_PARAMETERS) aa = { GENX(3DSTATE_AA_LINE_PARAMETERS_header) };
    NX_EMIT(3DSTATE_AA_LINE_PARAMETERS, aa);
    struct GENX(3DSTATE_DRAWING_RECTANGLE) rect = { GENX(3DSTATE_DRAWING_RECTANGLE_header) };
    rect.ClippedDrawingRectangleXMax = UINT16_MAX;
    rect.ClippedDrawingRectangleYMax = UINT16_MAX;
    NX_EMIT(3DSTATE_DRAWING_RECTANGLE, rect);
    struct GENX(3DSTATE_WM_CHROMAKEY) ck = { GENX(3DSTATE_WM_CHROMAKEY_header) };
    NX_EMIT(3DSTATE_WM_CHROMAKEY, ck);
    struct GENX(3DSTATE_RASTER) rast = { GENX(3DSTATE_RASTER_header) };
    rast.APIMode = DX101;
    NX_EMIT(3DSTATE_RASTER, rast);
    struct GENX(3DSTATE_MULTISAMPLE) ms = { GENX(3DSTATE_MULTISAMPLE_header) };
    NX_EMIT(3DSTATE_MULTISAMPLE, ms);
    struct GENX(3DSTATE_WM_HZ_OP) hz = { GENX(3DSTATE_WM_HZ_OP_header) };
    NX_EMIT(3DSTATE_WM_HZ_OP, hz);

    struct GENX(3DSTATE_SAMPLE_PATTERN) sp = { GENX(3DSTATE_SAMPLE_PATTERN_header) };
    INTEL_SAMPLE_POS_1X(sp._1xSample);
    INTEL_SAMPLE_POS_2X(sp._2xSample);
    INTEL_SAMPLE_POS_4X(sp._4xSample);
    INTEL_SAMPLE_POS_8X(sp._8xSample);
    INTEL_SAMPLE_POS_16X(sp._16xSample);
    NX_EMIT(3DSTATE_SAMPLE_PATTERN, sp);

    const int hash = emit_pixel_hashing(c, &info);
    if (hash)
        return hash;

    if (info.disable_ccs_repack) {
        struct GENX(CACHE_MODE_0) cm0{};
        cm0.DisableRepackingforCompression = true;
        cm0.DisableRepackingforCompressionMask = true;
        NX_REG(CACHE_MODE_0, cm0);
    }
    struct GENX(CS_CHICKEN1) cc1{};
    cc1.ReplayMode = MidcmdbufferPreemption;
    cc1.ReplayModeMask = true;
    cc1.DisablePreemptionandHighPriorityPausingdueto3DPRIMITIVECommand = true;
    cc1.DisablePreemptionandHighPriorityPausingdueto3DPRIMITIVECommandMask = true;
    NX_REG(CS_CHICKEN1, cc1);

    /* Wa_1806527549 */
    struct GENX(HIZ_CHICKEN) hiz{};
    hiz.HZDepthTestLEGEOptimizationDisable = true;
    hiz.HZDepthTestLEGEOptimizationDisableMask = true;
    NX_REG(HIZ_CHICKEN, hiz);

    /* Wa_16011163337: GS and HS timers must be 224 on every gfx12 part. */
    struct GENX(FF_MODE2) ff{};
    ff.GSTimerValue = 224;
    ff.HSTimerValue = 224;
    ff.TDSTimerValue = 4;
    ff.VSTimerValue = 0;
    NX_REG(FF_MODE2, ff);

    /* Wa_1508744258 */
    struct GENX(COMMON_SLICE_CHICKEN1) c1{};
    c1.RCCRHWOOptimizationDisable = true;
    c1.RCCRHWOOptimizationDisableMask = true;
    NX_REG(COMMON_SLICE_CHICKEN1, c1);

    struct GENX(3D_CHICKEN3) c3{};
    c3.AALineQualityFix = true;
    c3.AALineQualityFixMask = true;
    NX_REG(3D_CHICKEN3, c3);

    /* Gather push constants when 3DSTATE_CONSTANT_* is parsed, as ANV sets it up. */
    struct GENX(3DSTATE_BINDING_TABLE_POINTERS_VS) btv = {
        GENX(3DSTATE_BINDING_TABLE_POINTERS_VS_header)
    };
    NX_EMIT(3DSTATE_BINDING_TABLE_POINTERS_VS, btv);
    struct GENX(3DSTATE_BINDING_TABLE_POINTERS_HS) bth = {
        GENX(3DSTATE_BINDING_TABLE_POINTERS_HS_header)
    };
    NX_EMIT(3DSTATE_BINDING_TABLE_POINTERS_HS, bth);
    struct GENX(3DSTATE_BINDING_TABLE_POINTERS_DS) btd = {
        GENX(3DSTATE_BINDING_TABLE_POINTERS_DS_header)
    };
    NX_EMIT(3DSTATE_BINDING_TABLE_POINTERS_DS, btd);
    struct GENX(3DSTATE_BINDING_TABLE_POINTERS_GS) btg = {
        GENX(3DSTATE_BINDING_TABLE_POINTERS_GS_header)
    };
    NX_EMIT(3DSTATE_BINDING_TABLE_POINTERS_GS, btg);
    struct GENX(3DSTATE_BINDING_TABLE_POINTERS_PS) btp = {
        GENX(3DSTATE_BINDING_TABLE_POINTERS_PS_header)
    };
    NX_EMIT(3DSTATE_BINDING_TABLE_POINTERS_PS, btp);

    struct GENX(CS_DEBUG_MODE2) csdm2{};
    csdm2.CONSTANT_BUFFERAddressOffsetDisable = true;
    csdm2.CONSTANT_BUFFERAddressOffsetDisableMask = true;
    NX_REG(CS_DEBUG_MODE2, csdm2);

    /* Compute batches never program the L3 split, so do it here for both kinds. */
    const struct intel_l3_config *cfg =
        intel_get_l3_config(&info, intel_get_default_l3_weights(&info, true, false));
    struct GENX(L3ALLOC) l3{};
    if (!cfg || cfg->n[INTEL_L3P_ALL] > 126) {
        l3.L3FullWayAllocationEnable = true;
    } else {
        l3.URBAllocation = cfg->n[INTEL_L3P_URB];
        l3.ROAllocation = cfg->n[INTEL_L3P_RO];
        l3.DCAllocation = cfg->n[INTEL_L3P_DC];
        l3.AllAllocation = cfg->n[INTEL_L3P_ALL];
    }
    NX_REG(L3ALLOC, l3);

    /* Split the part of the URB that intel_get_urb_config() leaves for push constants:
     * an even share per stage, the pixel shader gets the rest. */
    for (uint32_t s = 0; s < 5; s++) {
        const uint32_t total = info.max_constant_urb_size_kb, each = total / 5 & ~1u;
        struct GENX(3DSTATE_PUSH_CONSTANT_ALLOC_VS) pca = {
            GENX(3DSTATE_PUSH_CONSTANT_ALLOC_VS_header)
        };
        pca._3DCommandSubOpcode += s;
        pca.ConstantBufferOffset = s * each;
        pca.ConstantBufferSize = s < 4 ? each : total - 4 * each;
        NX_EMIT(3DSTATE_PUSH_CONSTANT_ALLOC_VS, pca);
    }

    /* ANV finishes its init with this one; the two CS_CHICKEN1 writes touch
     * different masked bits. */
    struct GENX(CS_CHICKEN1) cc2{};
    cc2.MediaAndGPGPUPreemptionControl = ThreadGroupPreemption;
    cc2.MediaAndGPGPUPreemptionControlMask = 0x3;
    NX_REG(CS_CHICKEN1, cc2);

    struct GENX(PIPE_CONTROL) end = { GENX(PIPE_CONTROL_header) };
    end.CommandStreamerStallEnable = true;
    NX_EMIT(PIPE_CONTROL, end);
    return 0;
#endif
}
