; ModuleID = 'nvmtl-air'
source_filename = "main0"
target datalayout = "e-p:64:64:64-i1:8:8-i8:8:8-i16:16:16-i32:32:32-i64:64:64-f32:32:32-f64:64:64-v16:16:16-v24:32:32-v32:32:32-v48:64:64-v64:64:64-v96:128:128-v128:128:128-v192:256:256-v256:256:256-v512:512:512-v1024:1024:1024-n8:16:32"
target triple = "air64_v28-apple-macosx26.7.0"

%struct.ANGLE_UserUniforms = type { float }
%struct.ANGLEUniformBlock = type { <2 x float>, i32, i32, i32, i32, <2 x i32>, <4 x i32>, i32, i32, <2 x i32> }

@__metal_implicit_fc_pred_0 = internal addrspace(2) global i8 0, align 1
@llvm.global_ctors = appending global [1 x { i32, ptr, ptr }] [{ i32, ptr, ptr } { i32 65535, ptr @_GLOBAL__sub_I_program_source, ptr null }]
@_Z26ANGLEWriteHelperSampleMask.MTL_FC_INIT_5_b = internal unnamed_addr addrspace(2) externally_initialized constant i8 undef, section "air.fc_initializer", align 1
@_ZL27ANGLEEmulateAlphaToCoverage = internal unnamed_addr addrspace(2) global i8 undef, align 1
@_Z27ANGLEEmulateAlphaToCoverage.MTL_FC_INIT_4_b = internal unnamed_addr addrspace(2) externally_initialized constant i8 undef, section "air.fc_initializer", align 1
@_ZL26ANGLEMultisampledRendering = internal unnamed_addr addrspace(2) global i8 undef, align 1
@_Z26ANGLEMultisampledRendering.MTL_FC_INIT_2_b = internal unnamed_addr addrspace(2) externally_initialized constant i8 undef, section "air.fc_initializer", align 1
@llvm.compiler.used = appending global [1 x ptr] [ptr addrspacecast (ptr addrspace(2) @__metal_implicit_fc_pred_0 to ptr)], section "llvm.metadata"

; Function Attrs: mustprogress nofree nosync nounwind willreturn
define internal void @_GLOBAL__sub_I_program_source() #0 section "air.static_init" {
entry:
  %0 = load i8, ptr addrspace(2) @_Z26ANGLEMultisampledRendering.MTL_FC_INIT_2_b, align 1, !tbaa !31, !range !35
  store i8 %0, ptr addrspace(2) @_ZL26ANGLEMultisampledRendering, align 1, !tbaa !31
  %1 = load i8, ptr addrspace(2) @_Z27ANGLEEmulateAlphaToCoverage.MTL_FC_INIT_4_b, align 1, !tbaa !31, !range !35
  store i8 %1, ptr addrspace(2) @_ZL27ANGLEEmulateAlphaToCoverage, align 1, !tbaa !31
  %2 = load i8, ptr addrspace(2) @_Z26ANGLEWriteHelperSampleMask.MTL_FC_INIT_5_b, align 1, !tbaa !31, !range !35
  %tobool.i = icmp ne i8 %0, 0
  %tobool1.i = icmp ne i8 %2, 0
  %3 = select i1 %tobool.i, i1 true, i1 %tobool1.i
  %frombool.i = zext i1 %3 to i8
  %4 = tail call i8 @air.normalize_function_constant_predicate.i8(i8 %frombool.i) #4
  store i8 %4, ptr addrspace(2) @__metal_implicit_fc_pred_0, align 1
  ret void
}

; Function Attrs: mustprogress nofree nosync nounwind willreturn memory(none)
declare i8 @air.normalize_function_constant_predicate.i8(i8) local_unnamed_addr #1

; Function Attrs: convergent mustprogress nofree nounwind willreturn memory(read)
define <{ <4 x float>, i32 }> @main0(<2 x float> %ANGLE_fragmentIn.0, ptr addrspace(2) noundef readonly align 4 captures(none) dereferenceable(4) "air-buffer-no-alias" %ANGLE_userUniforms, ptr addrspace(2) noundef readonly align 16 captures(none) dereferenceable(64) "air-buffer-no-alias" %ANGLE_angleUniforms, ptr byval([4 x ptr addrspace(1)]) %ANGLE__1_t_texture, ptr byval([4 x ptr addrspace(2)]) %ANGLE__2_t_sampler, <4 x float> noundef %gl_FragCoord) local_unnamed_addr #2 {
entry:
  %agg.tmp.sroa.0.0..sroa_idx.i.i = getelementptr inbounds [4 x ptr addrspace(2)], ptr %ANGLE__2_t_sampler, i64 0, i64 0
  %agg.tmp.sroa.0.0.copyload.i.i = load ptr addrspace(2), ptr %agg.tmp.sroa.0.0..sroa_idx.i.i, align 8, !tbaa.struct !36, !alias.scope !39, !noalias !42
  %t.i.i = getelementptr inbounds [4 x ptr addrspace(1)], ptr %ANGLE__1_t_texture, i64 0, i64 0
  %0 = load ptr addrspace(1), ptr %t.i.i, align 8, !tbaa !46, !alias.scope !49, !noalias !50
  %1 = tail call { <4 x float>, i8 } @air.sample_texture_2d.v4f32(ptr addrspace(1) readonly captures(none) %0, ptr addrspace(2) readonly captures(none) %agg.tmp.sroa.0.0.copyload.i.i, <2 x float> %ANGLE_fragmentIn.0, i1 true, <2 x i32> zeroinitializer, i1 false, float 0.000000e+00, float 0.000000e+00, i32 0) #5
  %2 = extractvalue { <4 x float>, i8 } %1, 0
  %_uk.i = getelementptr inbounds %struct.ANGLE_UserUniforms, ptr addrspace(2) %ANGLE_userUniforms, i64 0, i32 0
  %3 = load float, ptr addrspace(2) %_uk.i, align 4, !tbaa !51, !alias.scope !54, !noalias !55
  %splat.splatinsert.i = insertelement <4 x float> poison, float %3, i64 0
  %splat.splat.i = shufflevector <4 x float> %splat.splatinsert.i, <4 x float> poison, <4 x i32> zeroinitializer
  %mul.i200 = fmul reassoc nsz arcp contract afn <4 x float> %splat.splat.i, %2
  %4 = load i8, ptr addrspace(2) @_ZL26ANGLEMultisampledRendering, align 1, !tbaa !31, !range !35
  %tobool54.not = icmp eq i8 %4, 0
  br i1 %tobool54.not, label %if.end98, label %if.then55

if.then55:                                        ; preds = %entry
  %ANGLE_coverageMask = getelementptr inbounds %struct.ANGLEUniformBlock, ptr addrspace(2) %ANGLE_angleUniforms, i64 0, i32 8
  %5 = load i32, ptr addrspace(2) %ANGLE_coverageMask, align 4, !tbaa !56, !alias.scope !59, !noalias !60
  %6 = load i8, ptr addrspace(2) @_ZL27ANGLEEmulateAlphaToCoverage, align 1, !tbaa !31, !range !35
  %tobool57.not = icmp eq i8 %6, 0
  br i1 %tobool57.not, label %if.end98, label %if.then58

if.then58:                                        ; preds = %if.then55
  %ANGLE_misc = getelementptr inbounds %struct.ANGLEUniformBlock, ptr addrspace(2) %ANGLE_angleUniforms, i64 0, i32 3
  %7 = load i32, ptr addrspace(2) %ANGLE_misc, align 16, !tbaa !61, !alias.scope !59, !noalias !60
  %8 = and i32 %7, 2097152
  %tobool61.not = icmp eq i32 %8, 0
  br i1 %tobool61.not, label %if.end98, label %if.then63

if.then63:                                        ; preds = %if.then58
  %9 = extractelement <4 x float> %gl_FragCoord, i64 0
  %10 = tail call i32 @air.convert.s.i32.f.f32(float %9) #4
  %11 = extractelement <4 x float> %gl_FragCoord, i64 1
  %12 = tail call i32 @air.convert.s.i32.f.f32(float %11) #4
  %shl.i175 = shl i32 %10, 1
  %and65 = and i32 %12, 1
  %sub.i179 = sub i32 %shl.i175, %and65
  %and67 = and i32 %sub.i179, 3
  %13 = extractelement <4 x float> %mul.i200, i64 3
  %14 = tail call reassoc nsz arcp contract afn float @air.fast_saturate.f32(float %13) #4
  %mul69 = fmul reassoc nsz arcp contract afn float %14, 5.100000e+02
  %15 = tail call reassoc nsz arcp contract afn float @air.fast_clamp.f32(float %mul69, float 0xC1E0000000000000, float 0x41E0000000000000) #4
  %16 = tail call i32 @air.convert.s.i32.f.f32(float %15) #4
  %17 = tail call i32 @air.get_num_samples.i32(i32 0) #4
  switch i32 %17, label %sw.epilog [
    i32 2, label %sw.bb
    i32 4, label %sw.bb78
    i32 8, label %sw.bb85
  ]

sw.bb:                                            ; preds = %if.then63
  %shl.i173.neg = mul nsw i32 %and67, -64
  %add.i182 = add i32 %16, 225
  %sub.i178 = add i32 %add.i182, %shl.i173.neg
  %shr.i191 = ashr i32 %sub.i178, 8
  %mul.i = mul nsw i32 %shr.i191, 3
  %shr.i189 = ashr i32 %mul.i, 1
  br label %sw.epilog

sw.bb78:                                          ; preds = %if.then63
  %shl.i171.neg = mul nsw i32 %and67, -32
  %add.i181 = add i32 %16, 113
  %sub.i177 = add i32 %add.i181, %shl.i171.neg
  %18 = lshr i32 %sub.i177, 5
  %and.i = and i32 %18, 28
  %shr.i185 = lshr i32 1030416, %and.i
  %cmp.i = icmp ult i32 %sub.i177, 1024
  %19 = select i1 %cmp.i, i32 %shr.i185, i32 0
  br label %sw.epilog

sw.bb85:                                          ; preds = %if.then63
  %shl.i.neg = mul nsw i32 %and67, -16
  %add.i = add i32 %16, 57
  %sub.i = add i32 %add.i, %shl.i.neg
  %20 = lshr i32 %sub.i, 6
  %and.i193 = and i32 %20, 31
  %shl.i194 = shl nsw i32 -1, %and.i193
  %cmp.i195 = icmp ult i32 %sub.i, 2048
  %shl.i194.op = xor i32 %shl.i194, -1
  %neg = select i1 %cmp.i195, i32 %shl.i194.op, i32 -1
  br label %sw.epilog

sw.epilog:                                        ; preds = %sw.bb85, %sw.bb78, %sw.bb, %if.then63
  %ANGLE_sbcb.0 = phi i32 [ %16, %if.then63 ], [ %neg, %sw.bb85 ], [ %19, %sw.bb78 ], [ %shr.i189, %sw.bb ]
  %and92 = and i32 %ANGLE_sbcb.0, %5
  br label %if.end98

if.end98:                                         ; preds = %sw.epilog, %if.then58, %if.then55, %entry
  %retval.sroa.4.1 = phi i32 [ -1, %entry ], [ %5, %if.then55 ], [ %5, %if.then58 ], [ %and92, %sw.epilog ]
  %21 = insertvalue <{ <4 x float>, i32 }> undef, <4 x float> %mul.i200, 0
  %22 = insertvalue <{ <4 x float>, i32 }> %21, i32 %retval.sroa.4.1, 1
  ret <{ <4 x float>, i32 }> %22
}

; Function Attrs: mustprogress nofree nosync nounwind willreturn memory(none)
declare i32 @air.get_num_samples.i32(i32) local_unnamed_addr #1

; Function Attrs: mustprogress nofree nosync nounwind willreturn memory(none)
declare i32 @air.convert.s.i32.f.f32(float) local_unnamed_addr #1

; Function Attrs: mustprogress nofree nosync nounwind willreturn memory(none)
declare float @air.fast_clamp.f32(float, float, float) local_unnamed_addr #1

; Function Attrs: mustprogress nofree nosync nounwind willreturn memory(none)
declare float @air.fast_saturate.f32(float) local_unnamed_addr #1

; Function Attrs: convergent mustprogress nofree nounwind willreturn memory(argmem: read)
declare { <4 x float>, i8 } @air.sample_texture_2d.v4f32(ptr addrspace(1) readonly captures(none), ptr addrspace(2) readonly captures(none), <2 x float>, i1, <2 x i32>, i1, float, float, i32) local_unnamed_addr #3

attributes #0 = { mustprogress nofree nosync nounwind willreturn "approx-func-fp-math"="true" "frame-pointer"="all" "min-legal-vector-width"="0" "no-builtins" "no-signed-zeros-fp-math"="true" "no-trapping-math"="true" "stack-protector-buffer-size"="8" "unsafe-fp-math"="true" }
attributes #1 = { mustprogress nofree nosync nounwind willreturn memory(none) }
attributes #2 = { convergent mustprogress nofree nounwind willreturn memory(read) "approx-func-fp-math"="true" "frame-pointer"="all" "min-legal-vector-width"="128" "no-builtins" "no-signed-zeros-fp-math"="true" "no-trapping-math"="true" "stack-protector-buffer-size"="8" "unsafe-fp-math"="true" }
attributes #3 = { convergent mustprogress nofree nounwind willreturn memory(argmem: read) }
attributes #4 = { nounwind willreturn memory(none) }
attributes #5 = { convergent nounwind willreturn memory(argmem: read) }

!llvm.module.flags = !{!0, !1, !2, !3, !4, !5, !6, !7}
!llvm.ident = !{!8}
!air.version = !{!9}
!air.language_version = !{!10}
!air.compile_options = !{!11, !12, !13}
!air.fragment = !{!14}
!air.function_constants = !{!28, !29, !30}

!0 = !{i32 1, !"wchar_size", i32 4}
!1 = !{i32 7, !"frame-pointer", i32 2}
!2 = !{i32 7, !"air.max_device_buffers", i32 31}
!3 = !{i32 7, !"air.max_constant_buffers", i32 31}
!4 = !{i32 7, !"air.max_threadgroup_buffers", i32 31}
!5 = !{i32 7, !"air.max_textures", i32 128}
!6 = !{i32 7, !"air.max_read_write_textures", i32 8}
!7 = !{i32 7, !"air.max_samplers", i32 16}
!8 = !{!"Apple metal version 32023.886 (metalfe-32023.886.1)"}
!9 = !{i32 2, i32 8, i32 0}
!10 = !{!"Metal", i32 4, i32 0, i32 0}
!11 = !{!"air.compile.denorms_disable"}
!12 = !{!"air.compile.fast_math_disable"}
!13 = !{!"air.compile.framebuffer_fetch_enable"}
!14 = !{ptr @main0, !15, !19}
!15 = !{!16, !17}
!16 = !{!"air.render_target", i32 0, i32 0, !"air.arg_type_name", !"float4", !"air.arg_name", !"_uo"}
!17 = !{!"air.function_constant", !18, !"air.sample_mask", !"air.arg_type_name", !"uint", !"air.arg_name", !"ANGLE_metal_SampleMask"}
!18 = !{ptr addrspace(2) @__metal_implicit_fc_pred_0, !"bool", !"ANGLESampleMaskWriteEnabled"}
!19 = !{!20, !21, !23, !25, !26, !27}
!20 = !{i32 0, !"air.fragment_input", !"generated(3_uvDv2_f)", !"air.center", !"air.perspective", !"air.arg_type_name", !"float2", !"air.arg_name", !"_uv"}
!21 = !{i32 1, !"air.buffer", !"air.buffer_size", i32 4, !"air.location_index", i32 19, i32 1, !"air.read", !"air.address_space", i32 2, !"air.struct_type_info", !22, !"air.arg_type_size", i32 4, !"air.arg_type_align_size", i32 4, !"air.arg_type_name", !"ANGLE_UserUniforms", !"air.arg_name", !"ANGLE_userUniforms"}
!22 = !{i32 0, i32 4, i32 0, !"float", !"_uk"}
!23 = !{i32 2, !"air.buffer", !"air.buffer_size", i32 64, !"air.location_index", i32 17, i32 1, !"air.read", !"air.address_space", i32 2, !"air.struct_type_info", !24, !"air.arg_type_size", i32 64, !"air.arg_type_align_size", i32 16, !"air.arg_type_name", !"ANGLEUniformBlock", !"air.arg_name", !"ANGLE_angleUniforms"}
!24 = !{i32 0, i32 8, i32 0, !"float2", !"ANGLE_depthRange", i32 8, i32 4, i32 0, !"uint", !"ANGLE_renderArea", i32 12, i32 4, i32 0, !"uint", !"ANGLE_flipXY", i32 16, i32 4, i32 0, !"uint", !"ANGLE_misc", i32 20, i32 4, i32 0, !"int", !"ANGLE_baseInstance", i32 24, i32 8, i32 0, !"uint2", !"ANGLE_acbBufferOffsets", i32 32, i32 16, i32 0, !"int4", !"ANGLE_xfbBufferOffsets", i32 48, i32 4, i32 0, !"int", !"ANGLE_xfbVerticesPerInstance", i32 52, i32 4, i32 0, !"uint", !"ANGLE_coverageMask", i32 56, i32 8, i32 0, !"uint2", !"ANGLE_unused"}
!25 = !{i32 3, !"air.texture", !"air.location_index", i32 0, i32 4, !"air.sample", !"air.arg_type_name", !"array<texture2d<float, sample>, 4>", !"air.arg_name", !"ANGLE__1_t_texture"}
!26 = !{i32 4, !"air.sampler", !"air.location_index", i32 0, i32 4, !"air.arg_type_name", !"array<sampler, 4>", !"air.arg_name", !"ANGLE__2_t_sampler"}
!27 = !{i32 5, !"air.position", !"air.center", !"air.no_perspective", !"air.arg_type_name", !"float4", !"air.arg_name", !"gl_FragCoord"}
!28 = !{ptr addrspace(2) @_Z26ANGLEMultisampledRendering.MTL_FC_INIT_2_b, !"bool", !"ANGLEMultisampledRendering", i32 2, i1 true}
!29 = !{ptr addrspace(2) @_Z27ANGLEEmulateAlphaToCoverage.MTL_FC_INIT_4_b, !"bool", !"ANGLEEmulateAlphaToCoverage", i32 4, i1 true}
!30 = !{ptr addrspace(2) @_Z26ANGLEWriteHelperSampleMask.MTL_FC_INIT_5_b, !"bool", !"ANGLEWriteHelperSampleMask", i32 5, i1 true}
!31 = !{!32, !32, i64 0}
!32 = !{!"bool", !33, i64 0}
!33 = !{!"omnipotent char", !34, i64 0}
!34 = !{!"Simple C++ TBAA"}
!35 = !{i8 0, i8 2}
!36 = !{i64 0, i64 8, !37}
!37 = !{!38, !38, i64 0}
!38 = !{!"__metal_sampler_t", !33, i64 0}
!39 = !{!40}
!40 = distinct !{!40, !41, !"air-alias-scope-samplers"}
!41 = distinct !{!41, !"air-alias-scopes(main0)"}
!42 = !{!43, !44, !45}
!43 = distinct !{!43, !41, !"air-alias-scope-arg(1)"}
!44 = distinct !{!44, !41, !"air-alias-scope-arg(2)"}
!45 = distinct !{!45, !41, !"air-alias-scope-textures"}
!46 = !{!47, !48, i64 0}
!47 = !{!"_ZTSN5metal9texture2dIfLNS_6accessE0ELNS_16memory_coherenceE0EvEE", !48, i64 0}
!48 = !{!"__metal_texture_2d_t", !33, i64 0}
!49 = !{!45}
!50 = !{!43, !44, !40}
!51 = !{!52, !53, i64 0}
!52 = !{!"_ZTS18ANGLE_UserUniforms", !53, i64 0}
!53 = !{!"float", !33, i64 0}
!54 = !{!43}
!55 = !{!44, !45, !40}
!56 = !{!57, !58, i64 52}
!57 = !{!"_ZTS17ANGLEUniformBlock", !33, i64 0, !58, i64 8, !58, i64 12, !58, i64 16, !58, i64 20, !33, i64 24, !33, i64 32, !58, i64 48, !58, i64 52, !33, i64 56}
!58 = !{!"int", !33, i64 0}
!59 = !{!44}
!60 = !{!43, !45, !40}
!61 = !{!57, !58, i64 16}
