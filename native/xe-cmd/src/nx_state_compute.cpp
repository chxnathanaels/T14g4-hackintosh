// SPDX-License-Identifier: BSD-2-Clause
// NativeXe — Xe-LPG (GFX 12.7 / 0x7D51) compute 状态包。
//
// 直接使用 Mesa 构建目录生成的 gen125_pack.h 打命令流；命令顺序对照 ANV：
//   PIPE_CONTROL(pre flush) -> STATE_BASE_ADDRESS -> PIPELINE_SELECT(GPGPU) ->
//   CFE_STATE -> COMPUTE_WALKER -> PIPE_CONTROL(post: HDC/Untyped flush)。
//
// Xe-LP (gfx 12.0: Tiger/Alder/Raptor Lake) has no CFE_STATE / COMPUTE_WALKER.
// Built with -DGFX_VERx10=120 this file emits the older media path instead:
//   PIPELINE_SELECT(3D) -> STATE_BASE_ADDRESS (Wa_1607854226) ->
//   PIPELINE_SELECT(GPGPU) -> MEDIA_VFE_STATE -> MEDIA_CURBE_LOAD ->
//   MEDIA_INTERFACE_DESCRIPTOR_LOAD -> GPGPU_WALKER -> MEDIA_STATE_FLUSH.
//
// 与旧文档的 GFX<12.5 路径（MEDIA_VFE_STATE / MEDIA_CURBE_LOAD /
// MEDIA_INTERFACE_DESCRIPTOR_LOAD / GPGPU_WALKER）不同，Xe-LPG 用
// CFE_STATE + COMPUTE_WALKER（见 Mesa gen125.xml）。

#include "nx_cmd.h"

#include <assert.h>
#include <errno.h>
#include <stdint.h>
#include <string.h>

#include "util/macros.h"

/* gen125_pack.h 需要的最小 genxml 用户数据/地址钩子；本文件只发线性命令，
 * 地址已经回填为最终 GPU VA。 */
struct NxGenUserData {
    int unused;
};

#define __gen_user_data struct NxGenUserData
#define __gen_address_type uint64_t

static uint64_t nx_gen_combine_address(struct NxGenUserData *data, void *location,
                                       uint64_t addr, uint32_t delta)
{
    (void)data;
    (void)location;
    return addr + delta;
}

#define __gen_combine_address nx_gen_combine_address

#include "genxml/gen_macros.h"
#include "genxml/genX_pack.h"

namespace {

uint32_t div_round_up_u32(uint32_t a, uint32_t b)
{
    return (a + b - 1) / b;
}

int emit_pipe_control(nx_cmd_buf *c, bool pre_gpgpu)
{
    struct GENX(PIPE_CONTROL) pc;
    memset(&pc, 0, sizeof(pc));
    pc.DWordLength = GENX(PIPE_CONTROL_length) - 2;
    pc._3DCommandSubOpcode = 0;
    pc._3DCommandOpcode = 2;
    pc.CommandSubType = 3;
    pc.CommandType = 3;

    /* GFX12 PIPELINE_SELECT 前必须带 stalling PIPE_CONTROL：HDC + RT + Depth +
     * Untyped dataport flush；冷上下文还要清一次 untyped dataport cache。 */
    pc.CommandStreamerStallEnable = true;
    pc.HDCPipelineFlushEnable = true;
#if GFX_VERx10 < 125
    /* HDC pipeline flush covers every dataport write on Xe-LP; there is no
     * separate untyped cache.  Wa_1409600907: depth flush needs depth stall.
     * After GPGPU_WALKER the 3D-only bits must stay clear (Wa_1606932921). */
    if (pre_gpgpu) {
        pc.RenderTargetCacheFlushEnable = true;
        pc.DepthCacheFlushEnable = true;
        pc.DepthStallEnable = true;
    }
#else
    if (pre_gpgpu) {
        pc.RenderTargetCacheFlushEnable = true;
        pc.DepthCacheFlushEnable = true;
        pc.UntypedDataPortCacheFlushEnable = true;
    } else {
        /* compute 只做 flat global store：把 HDC/Untyped dataport 写缓存刷到 LLC，
         * CPU 在 GEM_WAIT 后读回即可看到。 */
        pc.UntypedDataPortCacheFlushEnable = true;
    }
#endif
    pc.PostSyncOperation = NoWrite;
    pc.Address = 0;
    pc.ImmediateData = 0;

    uint32_t dwords[GENX(PIPE_CONTROL_length)] = {};
    GENX(PIPE_CONTROL_pack)(nullptr, dwords, &pc);
    return nx_cmd_emit_array(c, dwords, GENX(PIPE_CONTROL_length));
}

int emit_pipeline_select(nx_cmd_buf *c, bool gpgpu)
{
    struct GENX(PIPELINE_SELECT) ps;
    memset(&ps, 0, sizeof(ps));
    ps._3DCommandSubOpcode = 4;
    ps._3DCommandOpcode = 1;
    ps.CommandSubType = 1;
    ps.CommandType = 3;
    /* Bspec: GFX12.5+ 的 mask 是 0x93；GFX12 同时置 MediaSamplerDOPClockGate。 */
    ps.MaskBits = GFX_VERx10 >= 125 ? 0x93 : 0x13;
    ps.MediaSamplerDOPClockGateEnable = true;
    if (gpgpu)
        ps.PipelineSelection = GPGPU;
    else
        ps.PipelineSelection = _3D;

    uint32_t dwords[GENX(PIPELINE_SELECT_length)] = {};
    GENX(PIPELINE_SELECT_pack)(nullptr, dwords, &ps);
    return nx_cmd_emit_array(c, dwords, GENX(PIPELINE_SELECT_length));
}

int emit_state_base_address(nx_cmd_buf *c, const nx_cmd_compute *s)
{
    struct GENX(STATE_BASE_ADDRESS) sba;
    memset(&sba, 0, sizeof(sba));
    sba.DWordLength = GENX(STATE_BASE_ADDRESS_length) - 2;
    sba._3DCommandSubOpcode = 1;
    sba._3DCommandOpcode = 1;
    sba.CommandSubType = 0;
    sba.CommandType = 3;

    const uint32_t mocs = s->mocs ? s->mocs : 1;
    const uint32_t code_pages = s->code_size ?
        div_round_up_u32((uint32_t)s->code_size, 4096) : 1;

    /* 不用的池也给 0 基址 + 1 页 + modify-enable，避免继承上下文里的旧值；MOCS
     * 字段在 genxml packer 里是非零断言，全部填有效 MOCS。 */
    sba.GeneralStateBaseAddressModifyEnable = true;
    sba.GeneralStateMOCS = mocs;
    sba.GeneralStateBaseAddress = 0;
    sba.GeneralStateBufferSizeModifyEnable = true;
    /* Xe-LP scratch is addressed from GeneralStateBaseAddress (low 4 GiB). */
    sba.GeneralStateBufferSize = GFX_VERx10 >= 125 ? 1 : 0xfffff;

    sba.StatelessDataPortAccessMOCS = mocs;
#if GFX_VERx10 >= 125
    sba.L1CacheControl = L1CC_WB;
#endif

    sba.SurfaceStateBaseAddressModifyEnable = true;
    sba.SurfaceStateMOCS = mocs;
    sba.SurfaceStateBaseAddress = s->state_addr;

    sba.DynamicStateBaseAddressModifyEnable = true;
    sba.DynamicStateMOCS = mocs;
    sba.DynamicStateBaseAddress = s->state_addr;
    sba.DynamicStateBufferSizeModifyEnable = true;
    sba.DynamicStateBufferSize = s->state_addr ? (NX_CMD_STATE_MEM_SIZE / 4096) : 1;

    sba.IndirectObjectBaseAddressModifyEnable = true;
    sba.IndirectObjectMOCS = mocs;
    sba.IndirectObjectBaseAddress = 0;
    sba.IndirectObjectBufferSizeModifyEnable = true;
    sba.IndirectObjectBufferSize = 1;

    sba.InstructionBaseAddressModifyEnable = true;
    sba.InstructionMOCS = mocs;
    sba.InstructionBaseAddress = s->code_addr;
    sba.InstructionBuffersizeModifyEnable = true;
    sba.InstructionBufferSize = code_pages;

    sba.BindlessSurfaceStateBaseAddressModifyEnable = true;
    sba.BindlessSurfaceStateMOCS = mocs;
    sba.BindlessSurfaceStateBaseAddress = 0;
    sba.BindlessSurfaceStateSize = 0;

    sba.BindlessSamplerStateBaseAddressModifyEnable = true;
    sba.BindlessSamplerStateMOCS = mocs;
    sba.BindlessSamplerStateBaseAddress = 0;
    sba.BindlessSamplerStateBufferSize = 0;

    uint32_t dwords[GENX(STATE_BASE_ADDRESS_length)] = {};
    GENX(STATE_BASE_ADDRESS_pack)(nullptr, dwords, &sba);
    return nx_cmd_emit_array(c, dwords, GENX(STATE_BASE_ADDRESS_length));
}

int emit_state_invalidate(nx_cmd_buf *c)
{
    struct GENX(PIPE_CONTROL) pc = { GENX(PIPE_CONTROL_header) };
    pc.CommandStreamerStallEnable = true;
    pc.StateCacheInvalidationEnable = true;
    pc.ConstantCacheInvalidationEnable = true;
    pc.TextureCacheInvalidationEnable = true;
    pc.PostSyncOperation = NoWrite;
    uint32_t dwords[GENX(PIPE_CONTROL_length)] = {};
    GENX(PIPE_CONTROL_pack)(nullptr, dwords, &pc);
    return nx_cmd_emit_array(c, dwords, GENX(PIPE_CONTROL_length));
}

int emit_binding_table_pool_alloc(nx_cmd_buf *c, const nx_cmd_compute *s)
{
    struct GENX(3DSTATE_BINDING_TABLE_POOL_ALLOC) btpa = {
        GENX(3DSTATE_BINDING_TABLE_POOL_ALLOC_header)
    };
    btpa.MOCS = s->mocs ? s->mocs : 1;
#if GFX_VERx10 < 125
    btpa.BindingTablePoolEnable = false; /* tables are relative to surface state, as in ANV */
#else
    btpa.BindingTablePoolBaseAddress = s->state_addr;
    btpa.BindingTablePoolBufferSize = NX_CMD_STATE_MEM_SIZE / 4096;
#endif
    uint32_t dwords[GENX(3DSTATE_BINDING_TABLE_POOL_ALLOC_length)] = {};
    GENX(3DSTATE_BINDING_TABLE_POOL_ALLOC_pack)(nullptr, dwords, &btpa);
    return nx_cmd_emit_array(c, dwords, GENX(3DSTATE_BINDING_TABLE_POOL_ALLOC_length));
}

#if GFX_VERx10 >= 125
int emit_cfe_state(nx_cmd_buf *c, const nx_cmd_compute *s)
{
    struct GENX(CFE_STATE) cfe;
    memset(&cfe, 0, sizeof(cfe));
    cfe.DWordLength = GENX(CFE_STATE_length) - 2;
    cfe.CFESubOpcodeVariant = 0;
    cfe.CFESubOpcode = 0;
    cfe.ComputeCommandOpcode = 2;
    cfe.Pipeline = 2;
    cfe.CommandType = 3;
    cfe.MaximumNumberofThreads = s->max_threads;
    cfe.OverDispatchControl = OverDispatchNormal; /* 50% overdispatch，同 ANV */
    /* ScratchSpaceBuffer = 0：M0 shader 无 spill / scratch。 */

    uint32_t dwords[GENX(CFE_STATE_length)] = {};
    GENX(CFE_STATE_pack)(nullptr, dwords, &cfe);
    return nx_cmd_emit_array(c, dwords, GENX(CFE_STATE_length));
}

int emit_compute_walker(nx_cmd_buf *c, const nx_cmd_compute *s)
{
    struct GENX(COMPUTE_WALKER) w;
    memset(&w, 0, sizeof(w));
    w.DWordLength = GENX(COMPUTE_WALKER_length) - 2;
    w.CFESubOpcodeVariant = 0;
    w.CFESubOpcode = 2;
    w.ComputeCommandOpcode = 2;
    w.Pipeline = 2;
    w.CommandType = 3;

    const uint32_t simd_index = s->simd == 8 ? SIMD8 :
                                s->simd == 16 ? SIMD16 :
                                s->simd == 32 ? SIMD32 : 0;
    w.body.SIMDSize = simd_index;
    w.body.MessageSIMD = simd_index;
    w.body.WalkOrder = s->walk_order;
    w.body.GenerateLocalID = s->generate_local_id != 0;
    w.body.EmitLocal = s->generate_local_id;
    w.body.LocalXMaximum = s->local_size[0] - 1;
    w.body.LocalYMaximum = s->local_size[1] - 1;
    w.body.LocalZMaximum = s->local_size[2] - 1;
    w.body.ThreadGroupIDXDimension = s->num_groups[0];
    w.body.ThreadGroupIDYDimension = s->num_groups[1];
    w.body.ThreadGroupIDZDimension = s->num_groups[2];
    w.body.ExecutionMask = s->right_mask;

    /* 代码 BO 起始地址即 InstructionBaseAddress（KernelStartPointer 相对值 0）。
     * 如果以后 shader heap 里有非零偏移，改这里即可。 */
    w.body.InterfaceDescriptor.KernelStartPointer = 0;
    if (s->state_addr) {
        w.body.InterfaceDescriptor.SamplerCount =
            s->sampler_slots == 0 ? Nosamplersused :
            s->sampler_slots <= 4 ? Between1and4samplersused :
            s->sampler_slots <= 8 ? Between5and8samplersused :
            s->sampler_slots <= 12 ? Between9and12samplersused :
                                     Between13and16samplersused;
        w.body.InterfaceDescriptor.SamplerStatePointer = NX_CMD_OFF_SAMPLERS;
        w.body.InterfaceDescriptor.BindingTableEntryCount = s->binding_entries;
        w.body.InterfaceDescriptor.BindingTablePointer = NX_CMD_OFF_BIND_TABLE;
    } else {
        w.body.InterfaceDescriptor.SamplerCount = Nosamplersused;
        w.body.InterfaceDescriptor.BindingTableEntryCount = 0;
    }
    w.body.InterfaceDescriptor.NumberofThreadsinGPGPUThreadGroup = s->threads;
    uint32_t slm_enc = Encodes0K;
    if (s->slm_bytes > 0) {
        if (s->slm_bytes <= 1024u) slm_enc = Encodes1K;
        else if (s->slm_bytes <= 2048u) slm_enc = Encodes2K;
        else if (s->slm_bytes <= 4096u) slm_enc = Encodes4K;
        else if (s->slm_bytes <= 8192u) slm_enc = Encodes8K;
        else if (s->slm_bytes <= 16384u) slm_enc = Encodes16K;
        else if (s->slm_bytes <= 32768u) slm_enc = Encodes32K;
        else slm_enc = Encodes64K;
    }
    w.body.InterfaceDescriptor.SharedLocalMemorySize = slm_enc;
    w.body.InterfaceDescriptor.BarrierEnable = false;
    w.body.InterfaceDescriptor.NumberOfBarriers =
        s->uses_barrier ? BARRIER_SIZE_B1 : BARRIER_SIZE_NONE;
    w.body.InterfaceDescriptor.PreferredSLMAllocationSize = 0;
    w.body.InterfaceDescriptor.RoundingMode = RTNE;

    w.body.PostSync.MOCS = s->mocs ? s->mocs : 1;
    w.body.EmitInlineParameter = s->inline_dwords > 0;
    const uint32_t n_inline = s->inline_dwords < 8 ? s->inline_dwords : 8;
    for (uint32_t i = 0; i < n_inline; i++)
        w.body.InlineData[i] = s->inline_data[i];

    uint32_t dwords[GENX(COMPUTE_WALKER_length)] = {};
    GENX(COMPUTE_WALKER_pack)(nullptr, dwords, &w);
    return nx_cmd_emit_array(c, dwords, GENX(COMPUTE_WALKER_length));
}
#else /* GFX_VERx10 < 125 */

template <typename T, typename Pack>
int pack_emit(nx_cmd_buf *c, size_t length, const T &st, Pack pack)
{
    uint32_t dw[32] = {};
    assert(length <= 32);
    pack(nullptr, dw, &st);
    return nx_cmd_emit_array(c, dw, length);
}

uint32_t log2_u32(uint32_t v)
{
    return v ? 31u - (uint32_t)__builtin_clz(v) : 0u;
}

/* Push data as brw lays it out: one block shared by every thread, then one
 * register per thread that carries the subgroup id (nx_shader_bin.cs_push_*). */
size_t curbe_bytes(const nx_cmd_compute *s)
{
    return (size_t)s->push_cross_regs * 32u +
           (size_t)s->push_per_thread_regs * 32u * s->threads;
}

int fill_curbe_and_idd(const nx_cmd_compute *s)
{
    const size_t bytes = curbe_bytes(s);
    if (bytes > NX_CMD_CURBE_MAX || s->push_cross_regs > 1 || s->push_per_thread_regs > 1)
        return -EINVAL;
    uint8_t *curbe = s->state_map + NX_CMD_OFF_CURBE;
    memset(curbe, 0, (bytes + 63u) & ~(size_t)63u);
    if (s->push_cross_regs)
        memcpy(curbe, s->inline_data, 32);
    for (uint32_t t = 0; s->push_per_thread_regs && t < s->threads; t++)
        memcpy(curbe + s->push_cross_regs * 32u + t * 32u, &t, sizeof(t));

    struct GENX(INTERFACE_DESCRIPTOR_DATA) idd{};
    idd.KernelStartPointer = 0;
    idd.SamplerCount = DIV_ROUND_UP(s->sampler_slots, 4);
    idd.SamplerStatePointer = NX_CMD_OFF_SAMPLERS;
    idd.BindingTableEntryCount = s->binding_entries;
    idd.BindingTablePointer = NX_CMD_OFF_BIND_TABLE;
    idd.BarrierEnable = s->uses_barrier != 0;
    if (s->slm_bytes) {
        /* 1K = 1, 2K = 2 ... 64K = 7, rounded up to a power of two. */
        const uint32_t kb = DIV_ROUND_UP(s->slm_bytes, 1024u);
        idd.SharedLocalMemorySize = kb <= 1 ? 1u : 1u + log2_u32(kb * 2u - 1u);
        if (idd.SharedLocalMemorySize > 7)
            return -EINVAL;
    }
    idd.ConstantURBEntryReadLength = s->push_per_thread_regs;
    idd.CrossThreadConstantDataReadLength = s->push_cross_regs;
    idd.ThreadPreemptionDisable = true; /* same as ANV on gfx12.0 */
    idd.NumberofThreadsinGPGPUThreadGroup = s->threads;
    GENX(INTERFACE_DESCRIPTOR_DATA_pack)(nullptr, s->state_map + NX_CMD_OFF_IDD, &idd);
    return 0;
}

int emit_cs_stall(nx_cmd_buf *c)
{
    struct GENX(PIPE_CONTROL) pc = { GENX(PIPE_CONTROL_header) };
    pc.CommandStreamerStallEnable = true;
    return pack_emit(c, GENX(PIPE_CONTROL_length), pc, GENX(PIPE_CONTROL_pack));
}

int emit_media_state(nx_cmd_buf *c, const nx_cmd_compute *s)
{
    struct GENX(MEDIA_VFE_STATE) vfe = { GENX(MEDIA_VFE_STATE_header) };
    vfe.MaximumNumberofThreads = s->max_threads - 1;
    vfe.NumberofURBEntries = 2;
    vfe.URBEntryAllocationSize = 2;
    vfe.CURBEAllocationSize = (uint32_t)((curbe_bytes(s) / 32u + 1u) & ~1u);
    if (s->scratch_bytes) {
        /* 0 = 1 KiB ... 11 = 2 MiB per thread. */
        vfe.PerThreadScratchSpace = log2_u32(s->scratch_bytes) - 10u;
        vfe.ScratchSpaceBasePointer = s->scratch_addr;
    }
    int ret = pack_emit(c, GENX(MEDIA_VFE_STATE_length), vfe, GENX(MEDIA_VFE_STATE_pack));
    if (ret)
        return ret;
    if (curbe_bytes(s)) {
        struct GENX(MEDIA_CURBE_LOAD) curbe = { GENX(MEDIA_CURBE_LOAD_header) };
        curbe.CURBETotalDataLength = (uint32_t)((curbe_bytes(s) + 63u) & ~(size_t)63u);
        curbe.CURBEDataStartAddress = NX_CMD_OFF_CURBE;
        ret = pack_emit(c, GENX(MEDIA_CURBE_LOAD_length), curbe, GENX(MEDIA_CURBE_LOAD_pack));
        if (ret)
            return ret;
    }
    struct GENX(MEDIA_INTERFACE_DESCRIPTOR_LOAD) mid = {
        GENX(MEDIA_INTERFACE_DESCRIPTOR_LOAD_header)
    };
    mid.InterfaceDescriptorTotalLength = GENX(INTERFACE_DESCRIPTOR_DATA_length) * 4;
    mid.InterfaceDescriptorDataStartAddress = NX_CMD_OFF_IDD;
    return pack_emit(c, GENX(MEDIA_INTERFACE_DESCRIPTOR_LOAD_length), mid,
                     GENX(MEDIA_INTERFACE_DESCRIPTOR_LOAD_pack));
}

int emit_gpgpu_walker(nx_cmd_buf *c, const nx_cmd_compute *s)
{
    struct GENX(GPGPU_WALKER) w = { GENX(GPGPU_WALKER_header) };
    w.SIMDSize = s->simd / 16; /* 0 / 1 / 2 for SIMD8 / 16 / 32 */
    w.ThreadDepthCounterMaximum = 0;
    w.ThreadHeightCounterMaximum = 0;
    w.ThreadWidthCounterMaximum = s->threads - 1;
    w.ThreadGroupIDXDimension = s->num_groups[0];
    w.ThreadGroupIDYDimension = s->num_groups[1];
    w.ThreadGroupIDZDimension = s->num_groups[2];
    w.RightExecutionMask = s->right_mask;
    w.BottomExecutionMask = 0xffffffffu;
    int ret = pack_emit(c, GENX(GPGPU_WALKER_length), w, GENX(GPGPU_WALKER_pack));
    if (ret)
        return ret;
    struct GENX(MEDIA_STATE_FLUSH) msf = { GENX(MEDIA_STATE_FLUSH_header) };
    return pack_emit(c, GENX(MEDIA_STATE_FLUSH_length), msf, GENX(MEDIA_STATE_FLUSH_pack));
}
#endif /* GFX_VERx10 */

} // namespace

extern "C" int nx_cmd_emit_compute(nx_cmd_buf *c, const nx_cmd_compute *s)
{
    if (!c || !s)
        return -EINVAL;
    if (!s->code_addr || !s->code_size || !s->simd || !s->threads || !s->local_size[0])
        return -EINVAL;
    if (!s->max_threads || !s->num_groups[0] || !s->num_groups[1] || !s->num_groups[2])
        return -EINVAL;

    nx_cmd_compute st = *s;
    if (st.state_map && st.state_addr) {
        unsigned entries = 0, slots = 0;
        uint32_t mocs = 0;
        const int fr = nx_cmd_compute_fill_state(
            st.pci_device, st.state_map, st.state_addr, st.textures, st.texture_bti,
            st.samplers, &entries, &slots, &mocs);
        if (fr)
            return fr;
        st.binding_entries = entries;
        st.sampler_slots = slots;
        if (mocs)
            st.mocs = mocs;
    }

#if GFX_VERx10 < 125
    /* The media path keeps its descriptor, push data, samplers and binding
     * table in dynamic state, so state memory is mandatory here. */
    if (!st.state_map || !st.state_addr || st.threads > NX_CMD_MAX_CS_THREADS)
        return -EINVAL;
    if (st.scratch_bytes &&
        (!st.scratch_addr || (st.scratch_addr & 1023u) || st.scratch_addr >> 32 ||
         st.scratch_bytes < 1024u || (st.scratch_bytes & (st.scratch_bytes - 1))))
        return -EINVAL;
    int ret = fill_curbe_and_idd(&st);
    /* Wa_1607854226: base addresses only latch while the 3D pipeline is selected. */
    if (!ret) ret = emit_pipe_control(c, true);
    if (!ret) ret = emit_pipeline_select(c, false);
    if (!ret) ret = emit_pipe_control(c, true);
    if (!ret) ret = emit_state_base_address(c, &st);
    if (!ret) ret = emit_state_invalidate(c);
    if (!ret) ret = emit_binding_table_pool_alloc(c, &st);
    if (!ret) ret = emit_pipe_control(c, true);
    if (!ret) ret = emit_pipeline_select(c, true);
    if (!ret) ret = emit_cs_stall(c); /* required before MEDIA_VFE_STATE */
    if (!ret) ret = emit_media_state(c, &st);
    if (!ret) ret = emit_gpgpu_walker(c, &st);
    if (!ret) ret = emit_pipe_control(c, false);
    return ret;
#else
    /* ANV 在切 GPGPU 前先在默认（3D）pipeline 下落 SBA；SBA 前带 stalling
     * PIPE_CONTROL（HDC + RT flush）满足状态基址切换要求。 */
    int ret = emit_pipe_control(c, true);
    if (!ret) ret = emit_state_base_address(c, &st);
    if (!ret && st.state_addr) ret = emit_state_invalidate(c);
    if (!ret && st.state_addr) ret = emit_binding_table_pool_alloc(c, &st);
    /* ANV 冷上下文顺序：pre-SBA flush -> SBA -> pre-PIPELINE_SELECT flush ->
     * PIPELINE_SELECT；SBA 与 PIPELINE_SELECT 各自满足前面的 flush 约束。 */
    if (!ret) ret = emit_pipe_control(c, true);
    if (!ret) ret = emit_pipeline_select(c, true);
    if (!ret) ret = emit_cfe_state(c, &st);
    if (!ret) ret = emit_compute_walker(c, &st);
    if (!ret) ret = emit_pipe_control(c, false);
    return ret;
#endif
}
