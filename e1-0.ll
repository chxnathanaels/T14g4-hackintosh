; ModuleID = 'nvmtl-air'
source_filename = "main0"
target datalayout = "e-p:64:64:64-i1:8:8-i8:8:8-i16:16:16-i32:32:32-i64:64:64-f32:32:32-f64:64:64-v16:16:16-v24:32:32-v32:32:32-v48:64:64-v64:64:64-v96:128:128-v128:128:128-v192:256:256-v256:256:256-v512:512:512-v1024:1024:1024-n8:16:32"
target triple = "air64_v28-apple-macosx26.7.0"

%struct.ANGLEUniformBlock = type { <2 x float>, i32, i32, i32, i32, <2 x i32>, <4 x i32>, i32, i32, <2 x i32> }

@llvm.global_ctors = appending global [1 x { i32, ptr, ptr }] [{ i32, ptr, ptr } { i32 65535, ptr @_GLOBAL__sub_I_program_source, ptr null }]
@_ZL23ANGLERasterizerDisabled = internal unnamed_addr addrspace(2) global i8 undef, align 1
@_Z23ANGLERasterizerDisabled.MTL_FC_INIT_1_b = internal unnamed_addr addrspace(2) externally_initialized constant i8 undef, section "air.fc_initializer", align 1

; Function Attrs: mustprogress nofree norecurse nosync nounwind willreturn memory(write)
define internal void @_GLOBAL__sub_I_program_source() #0 section "air.static_init" {
entry:
  %0 = load i8, ptr addrspace(2) @_Z23ANGLERasterizerDisabled.MTL_FC_INIT_1_b, align 1, !tbaa !27, !range !31
  store i8 %0, ptr addrspace(2) @_ZL23ANGLERasterizerDisabled, align 1, !tbaa !27
  ret void
}

; Function Attrs: mustprogress nofree nosync nounwind willreturn memory(read)
define <{ <2 x float>, <4 x float>, float }> @main0(<2 x float> %ANGLE_vertexIn.0, ptr addrspace(2) noundef readonly align 16 captures(none) dereferenceable(64) "air-buffer-no-alias" %ANGLE_angleUniforms, i32 noundef %ANGLE_instanceIdMod, i32 noundef %ANGLE_baseInstance, i32 noundef %ANGLE_vertexIDMetal) local_unnamed_addr #1 {
entry:
  %mul.i = fmul reassoc nsz arcp contract afn <2 x float> %ANGLE_vertexIn.0, splat (float 5.000000e-01)
  %add.i = fadd reassoc nsz arcp contract afn <2 x float> %mul.i, splat (float 5.000000e-01)
  %0 = shufflevector <2 x float> %ANGLE_vertexIn.0, <2 x float> poison, <4 x i32> <i32 0, i32 1, i32 poison, i32 poison>
  %vecinit3.i.i35 = insertelement <4 x float> %0, float 1.000000e+00, i64 3
  %ANGLE_depthRange = getelementptr inbounds %struct.ANGLEUniformBlock, ptr addrspace(2) %ANGLE_angleUniforms, i64 0, i32 0
  %1 = load <2 x float>, ptr addrspace(2) %ANGLE_depthRange, align 16, !alias.scope !32
  %2 = extractelement <2 x float> %1, i64 1
  %3 = extractelement <2 x float> %1, i64 0
  %cmp = fcmp reassoc nsz arcp contract afn olt float %2, %3
  %mul = select i1 %cmp, float -0.000000e+00, float 0.000000e+00
  %4 = insertelement <4 x float> %vecinit3.i.i35, float %mul, i64 2
  %ANGLE_misc = getelementptr inbounds %struct.ANGLEUniformBlock, ptr addrspace(2) %ANGLE_angleUniforms, i64 0, i32 3
  %5 = load i32, ptr addrspace(2) %ANGLE_misc, align 16, !tbaa !35, !alias.scope !32
  %6 = and i32 %5, 1048576
  %tobool.not = icmp eq i32 %6, 0
  %add = fadd reassoc nsz arcp contract afn float %mul, 1.000000e+00
  %mul7 = fmul reassoc nsz arcp contract afn float %add, 5.000000e-01
  %7 = insertelement <4 x float> %4, float %mul7, i64 2
  %spec.select = select i1 %tobool.not, <4 x float> %4, <4 x float> %7
  %ANGLE_flipXY = getelementptr inbounds %struct.ANGLEUniformBlock, ptr addrspace(2) %ANGLE_angleUniforms, i64 0, i32 2
  %8 = load i32, ptr addrspace(2) %ANGLE_flipXY, align 4, !tbaa !38, !alias.scope !32
  %9 = tail call reassoc nsz arcp contract afn <4 x float> @air.unpack.snorm4x8.v4f32(i32 %8) #3
  %10 = extractelement <4 x float> %spec.select, i64 1
  %11 = extractelement <4 x float> %9, i64 3
  %mul13 = fmul reassoc nsz arcp contract afn float %10, %11
  %12 = insertelement <4 x float> %spec.select, float %mul13, i64 1
  %13 = load i8, ptr addrspace(2) @_ZL23ANGLERasterizerDisabled, align 1, !tbaa !27, !range !31
  %tobool15.not = icmp eq i8 %13, 0
  %retval.sroa.3.1 = select i1 %tobool15.not, <4 x float> %12, <4 x float> <float -3.000000e+00, float -3.000000e+00, float -3.000000e+00, float 1.000000e+00>
  %14 = insertvalue <{ <2 x float>, <4 x float>, float }> undef, <2 x float> %add.i, 0
  %15 = insertvalue <{ <2 x float>, <4 x float>, float }> %14, <4 x float> %retval.sroa.3.1, 1
  %16 = insertvalue <{ <2 x float>, <4 x float>, float }> %15, float 1.000000e+00, 2
  ret <{ <2 x float>, <4 x float>, float }> %16
}

; Function Attrs: mustprogress nofree nosync nounwind willreturn memory(none)
declare <4 x float> @air.unpack.snorm4x8.v4f32(i32) local_unnamed_addr #2

attributes #0 = { mustprogress nofree norecurse nosync nounwind willreturn memory(write) "approx-func-fp-math"="true" "frame-pointer"="all" "min-legal-vector-width"="0" "no-builtins" "no-signed-zeros-fp-math"="true" "no-trapping-math"="true" "stack-protector-buffer-size"="8" "unsafe-fp-math"="true" }
attributes #1 = { mustprogress nofree nosync nounwind willreturn memory(read) "approx-func-fp-math"="true" "frame-pointer"="all" "min-legal-vector-width"="128" "no-builtins" "no-signed-zeros-fp-math"="true" "no-trapping-math"="true" "stack-protector-buffer-size"="8" "unsafe-fp-math"="true" }
attributes #2 = { mustprogress nofree nosync nounwind willreturn memory(none) }
attributes #3 = { nounwind willreturn memory(none) }

!llvm.module.flags = !{!0, !1, !2, !3, !4, !5, !6, !7}
!llvm.ident = !{!8}
!air.version = !{!9}
!air.language_version = !{!10}
!air.compile_options = !{!11, !12, !13}
!air.vertex = !{!14}
!air.function_constants = !{!26}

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
!15 = !{!16, !17, !18}
!16 = !{!"air.vertex_output", !"generated(3_uvDv2_f)", !"air.arg_type_name", !"float2", !"air.arg_name", !"_uv"}
!17 = !{!"air.position", !"air.arg_type_name", !"float4", !"air.arg_name", !"gl_Position"}
!18 = !{!"air.point_size", !"air.arg_type_name", !"float", !"air.arg_name", !"gl_PointSize"}
!19 = !{!20, !21, !23, !24, !25}
!20 = !{i32 0, !"air.vertex_input", !"air.location_index", i32 0, i32 1, !"air.arg_type_name", !"float2", !"air.arg_name", !"_up"}
!21 = !{i32 1, !"air.buffer", !"air.buffer_size", i32 64, !"air.location_index", i32 17, i32 1, !"air.read", !"air.address_space", i32 2, !"air.struct_type_info", !22, !"air.arg_type_size", i32 64, !"air.arg_type_align_size", i32 16, !"air.arg_type_name", !"ANGLEUniformBlock", !"air.arg_name", !"ANGLE_angleUniforms"}
!22 = !{i32 0, i32 8, i32 0, !"float2", !"ANGLE_depthRange", i32 8, i32 4, i32 0, !"uint", !"ANGLE_renderArea", i32 12, i32 4, i32 0, !"uint", !"ANGLE_flipXY", i32 16, i32 4, i32 0, !"uint", !"ANGLE_misc", i32 20, i32 4, i32 0, !"int", !"ANGLE_baseInstance", i32 24, i32 8, i32 0, !"uint2", !"ANGLE_acbBufferOffsets", i32 32, i32 16, i32 0, !"int4", !"ANGLE_xfbBufferOffsets", i32 48, i32 4, i32 0, !"int", !"ANGLE_xfbVerticesPerInstance", i32 52, i32 4, i32 0, !"uint", !"ANGLE_coverageMask", i32 56, i32 8, i32 0, !"uint2", !"ANGLE_unused"}
!23 = !{i32 2, !"air.instance_id", !"air.arg_type_name", !"uint", !"air.arg_name", !"ANGLE_instanceIdMod", !"air.arg_unused"}
!24 = !{i32 3, !"air.base_instance", !"air.arg_type_name", !"uint", !"air.arg_name", !"ANGLE_baseInstance", !"air.arg_unused"}
!25 = !{i32 4, !"air.vertex_id", !"air.arg_type_name", !"uint", !"air.arg_name", !"ANGLE_vertexIDMetal", !"air.arg_unused"}
!26 = !{ptr addrspace(2) @_Z23ANGLERasterizerDisabled.MTL_FC_INIT_1_b, !"bool", !"ANGLERasterizerDisabled", i32 1, i1 true}
!27 = !{!28, !28, i64 0}
!28 = !{!"bool", !29, i64 0}
!29 = !{!"omnipotent char", !30, i64 0}
!30 = !{!"Simple C++ TBAA"}
!31 = !{i8 0, i8 2}
!32 = !{!33}
!33 = distinct !{!33, !34, !"air-alias-scope-arg(1)"}
!34 = distinct !{!34, !"air-alias-scopes(main0)"}
!35 = !{!36, !37, i64 16}
!36 = !{!"_ZTS17ANGLEUniformBlock", !29, i64 0, !37, i64 8, !37, i64 12, !37, i64 16, !37, i64 20, !29, i64 24, !29, i64 32, !37, i64 48, !37, i64 52, !29, i64 56}
!37 = !{!"int", !29, i64 0}
!38 = !{!36, !37, i64 12}
