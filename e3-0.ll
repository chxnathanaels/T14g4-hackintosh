; ModuleID = 'nvmtl-air'
source_filename = "main0"
target datalayout = "e-p:64:64:64-i1:8:8-i8:8:8-i16:16:16-i32:32:32-i64:64:64-f32:32:32-f64:64:64-v16:16:16-v24:32:32-v32:32:32-v48:64:64-v64:64:64-v96:128:128-v128:128:128-v192:256:256-v256:256:256-v512:512:512-v1024:1024:1024-n8:16:32"
target triple = "air64_v28-apple-macosx26.7.0"

%struct.ANGLE_VertexOut = type { <2 x float>, <4 x float>, float, [12 x i8] }
%struct.ANGLE_VertexIn = type { <2 x float> }
%"struct.metal::texture2d" = type { ptr addrspace(1) }
%"struct.metal::sampler" = type { ptr addrspace(2) }
%struct.ANGLE_TextureEnvs = type { %struct.ANGLE_TextureEnv }
%struct.ANGLE_TextureEnv = type { ptr, ptr }
%struct.ANGLEUniformBlock = type { <2 x float>, i32, i32, i32, i32, <2 x i32>, <4 x i32>, i32, i32, <2 x i32> }
%struct.ANGLE_UniformBuffer = type { ptr addrspace(2) }
%struct._uB = type { i32, i32, i32, float }

@llvm.global_ctors = appending global [1 x { i32, ptr, ptr }] [{ i32, ptr, ptr } { i32 65535, ptr @_GLOBAL__sub_I_program_source, ptr null }]
@_ZL23ANGLERasterizerDisabled = internal unnamed_addr addrspace(2) global i8 undef, align 1
@_Z23ANGLERasterizerDisabled.MTL_FC_INIT_1_b = internal unnamed_addr addrspace(2) externally_initialized constant i8 undef, section "air.fc_initializer", align 1

; Function Attrs: mustprogress nofree norecurse nosync nounwind willreturn memory(write)
define internal void @_GLOBAL__sub_I_program_source() #0 section "air.static_init" {
entry:
  %0 = load i8, ptr addrspace(2) @_Z23ANGLERasterizerDisabled.MTL_FC_INIT_1_b, align 1, !tbaa !33, !range !37
  store i8 %0, ptr addrspace(2) @_ZL23ANGLERasterizerDisabled, align 1, !tbaa !33
  ret void
}

; Function Attrs: convergent mustprogress nofree nounwind willreturn
define <{ <2 x float>, <4 x float>, float }> @main0(ptr addrspace(2) noundef readonly align 8 captures(none) dereferenceable(8) "air-buffer-no-alias" %ANGLE_uniformBuffer, <2 x float> %ANGLE_vertexIn.0, ptr addrspace(2) noundef readonly align 16 captures(none) dereferenceable(64) "air-buffer-no-alias" %ANGLE_angleUniforms, ptr addrspace(1) %ANGLE__1_d_texture.coerce, ptr addrspace(2) %ANGLE__2_d_sampler.coerce, i32 noundef %ANGLE_instanceIdMod, i32 noundef %ANGLE_baseInstance, i32 noundef %ANGLE_vertexIDMetal) local_unnamed_addr #1 {
entry:
  %retval = alloca %struct.ANGLE_VertexOut, align 16
  %ANGLE_vertexIn = alloca %struct.ANGLE_VertexIn, align 8
  %ANGLE__1_d_texture = alloca %"struct.metal::texture2d", align 8
  %ANGLE__2_d_sampler = alloca %"struct.metal::sampler", align 8
  %ANGLE_textureEnvs = alloca %struct.ANGLE_TextureEnvs, align 8
  %_up = getelementptr inbounds %struct.ANGLE_VertexIn, ptr %ANGLE_vertexIn, i64 0, i32 0
  store <2 x float> %ANGLE_vertexIn.0, ptr %_up, align 8, !tbaa !38
  %coerce.dive = getelementptr inbounds %"struct.metal::texture2d", ptr %ANGLE__1_d_texture, i64 0, i32 0
  store ptr addrspace(1) %ANGLE__1_d_texture.coerce, ptr %coerce.dive, align 8
  %coerce.dive1 = getelementptr inbounds %"struct.metal::sampler", ptr %ANGLE__2_d_sampler, i64 0, i32 0
  store ptr addrspace(2) %ANGLE__2_d_sampler.coerce, ptr %coerce.dive1, align 8
  %0 = bitcast ptr %ANGLE_textureEnvs to ptr
  call void @llvm.lifetime.start.p0(i64 16, ptr nonnull %0) #7
  %texture = getelementptr inbounds %struct.ANGLE_TextureEnvs, ptr %ANGLE_textureEnvs, i64 0, i32 0, i32 0
  store ptr %ANGLE__1_d_texture, ptr %texture, align 8, !tbaa !39
  %sampler = getelementptr inbounds %struct.ANGLE_TextureEnvs, ptr %ANGLE_textureEnvs, i64 0, i32 0, i32 1
  store ptr %ANGLE__2_d_sampler, ptr %sampler, align 8, !tbaa !43
  %gl_PointSize = getelementptr inbounds %struct.ANGLE_VertexOut, ptr %retval, i64 0, i32 2
  store float 1.000000e+00, ptr %gl_PointSize, align 16, !tbaa !44
  call fastcc void @_Z13ANGLE__0_mainRU11MTLconstantK19ANGLE_UniformBufferR15ANGLE_VertexOutR14ANGLE_VertexInR17ANGLE_TextureEnvs(ptr addrspace(2) noundef align 8 dereferenceable(8) %ANGLE_uniformBuffer, ptr noundef nonnull align 16 dereferenceable(48) %retval, ptr noundef nonnull align 8 dereferenceable(8) %ANGLE_vertexIn, ptr noundef nonnull align 8 dereferenceable(16) %ANGLE_textureEnvs) #8
  %ANGLE_depthRange = getelementptr inbounds %struct.ANGLEUniformBlock, ptr addrspace(2) %ANGLE_angleUniforms, i64 0, i32 0
  %1 = load <2 x float>, ptr addrspace(2) %ANGLE_depthRange, align 16, !alias.scope !47, !noalias !50
  %2 = extractelement <2 x float> %1, i64 1
  %3 = extractelement <2 x float> %1, i64 0
  %cmp = fcmp reassoc nsz arcp contract afn olt float %2, %3
  %gl_Position = getelementptr inbounds %struct.ANGLE_VertexOut, ptr %retval, i64 0, i32 1
  %4 = load <4 x float>, ptr %gl_Position, align 16
  %5 = extractelement <4 x float> %4, i64 2
  %6 = fneg reassoc nsz arcp contract afn float %5
  %7 = select reassoc nsz arcp contract afn i1 %cmp, float %6, float %5
  %8 = insertelement <4 x float> %4, float %7, i64 2
  %ANGLE_misc = getelementptr inbounds %struct.ANGLEUniformBlock, ptr addrspace(2) %ANGLE_angleUniforms, i64 0, i32 3
  %9 = load i32, ptr addrspace(2) %ANGLE_misc, align 16, !tbaa !54, !alias.scope !47, !noalias !50
  %10 = and i32 %9, 1048576
  %tobool.not = icmp eq i32 %10, 0
  %11 = extractelement <4 x float> %4, i64 3
  %add = fadd reassoc nsz arcp contract afn float %7, %11
  %mul11 = fmul reassoc nsz arcp contract afn float %add, 5.000000e-01
  %12 = insertelement <4 x float> %8, float %mul11, i64 2
  %13 = select i1 %tobool.not, <4 x float> %8, <4 x float> %12
  %ANGLE_flipXY = getelementptr inbounds %struct.ANGLEUniformBlock, ptr addrspace(2) %ANGLE_angleUniforms, i64 0, i32 2
  %14 = load i32, ptr addrspace(2) %ANGLE_flipXY, align 4, !tbaa !57, !alias.scope !47, !noalias !50
  %15 = call reassoc nsz arcp contract afn <4 x float> @air.unpack.snorm4x8.v4f32(i32 %14) #9
  %16 = extractelement <4 x float> %13, i64 1
  %17 = extractelement <4 x float> %15, i64 3
  %mul17 = fmul reassoc nsz arcp contract afn float %16, %17
  %18 = insertelement <4 x float> %13, float %mul17, i64 1
  %19 = load i8, ptr addrspace(2) @_ZL23ANGLERasterizerDisabled, align 1, !tbaa !33, !range !37
  %tobool19.not = icmp eq i8 %19, 0
  %spec.store.select = select i1 %tobool19.not, <4 x float> %18, <4 x float> <float -3.000000e+00, float -3.000000e+00, float -3.000000e+00, float 1.000000e+00>
  call void @llvm.lifetime.end.p0(i64 16, ptr nonnull %0) #7
  %_uv = getelementptr inbounds %struct.ANGLE_VertexOut, ptr %retval, i64 0, i32 0
  %20 = load <2 x float>, ptr %_uv, align 16, !tbaa !38
  %21 = load float, ptr %gl_PointSize, align 16, !tbaa !44
  %22 = insertvalue <{ <2 x float>, <4 x float>, float }> undef, <2 x float> %20, 0
  %23 = insertvalue <{ <2 x float>, <4 x float>, float }> %22, <4 x float> %spec.store.select, 1
  %24 = insertvalue <{ <2 x float>, <4 x float>, float }> %23, float %21, 2
  ret <{ <2 x float>, <4 x float>, float }> %24
}

; Function Attrs: mustprogress nofree nosync nounwind willreturn memory(none)
declare <4 x float> @air.unpack.snorm4x8.v4f32(i32) local_unnamed_addr #2

; Function Attrs: mustprogress nofree nounwind willreturn
define internal fastcc void @_Z13ANGLE__0_mainRU11MTLconstantK19ANGLE_UniformBufferR15ANGLE_VertexOutR14ANGLE_VertexInR17ANGLE_TextureEnvs(ptr addrspace(2) noundef readonly align 8 captures(none) dereferenceable(8) %ANGLE_uniformBuffer, ptr noundef nonnull writeonly align 16 captures(none) dereferenceable(48) %ANGLE_vertexOut, ptr noundef nonnull readonly align 8 captures(none) dereferenceable(8) %ANGLE_vertexIn, ptr noundef nonnull readonly align 8 captures(none) dereferenceable(16) %ANGLE_textureEnvs) unnamed_addr #3 {
entry:
  %gl_Position = getelementptr inbounds %struct.ANGLE_VertexOut, ptr %ANGLE_vertexOut, i64 0, i32 1
  store <4 x float> zeroinitializer, ptr %gl_Position, align 16, !tbaa !38
  %_uv = getelementptr inbounds %struct.ANGLE_VertexOut, ptr %ANGLE_vertexOut, i64 0, i32 0
  store <2 x float> zeroinitializer, ptr %_uv, align 16, !tbaa !38
  %_ub = getelementptr inbounds %struct.ANGLE_UniformBuffer, ptr addrspace(2) %ANGLE_uniformBuffer, i64 0, i32 0
  %0 = load ptr addrspace(2), ptr addrspace(2) %_ub, align 8, !tbaa !58
  %_um = getelementptr inbounds %struct._uB, ptr addrspace(2) %0, i64 0, i32 2
  %1 = load i32, ptr addrspace(2) %_um, align 4, !tbaa !60
  %and = and i32 %1, 3
  %cmp = icmp eq i32 %and, 0
  br i1 %cmp, label %if.then, label %if.else28

if.then:                                          ; preds = %entry
  %shr.i = lshr i32 %1, 2
  %and3 = and i32 %shr.i, 7
  switch i32 %and3, label %if.end30 [
    i32 1, label %sw.bb
    i32 2, label %sw.bb
    i32 3, label %sw.bb15
    i32 4, label %sw.bb15
  ]

sw.bb:                                            ; preds = %if.then, %if.then
  %agg.tmp.sroa.0.0..sroa_idx = getelementptr inbounds %struct.ANGLE_TextureEnvs, ptr %ANGLE_textureEnvs, i64 0, i32 0, i32 0
  %agg.tmp.sroa.0.0.copyload = load ptr, ptr %agg.tmp.sroa.0.0..sroa_idx, align 8, !tbaa.struct !62
  %_un = getelementptr inbounds %struct._uB, ptr addrspace(2) %0, i64 0, i32 1
  %2 = load i32, ptr addrspace(2) %_un, align 4, !tbaa !64
  %_ubits.i.i = getelementptr inbounds %struct._uB, ptr addrspace(2) %0, i64 0, i32 0
  %3 = load i32, ptr addrspace(2) %_ubits.i.i, align 4, !tbaa !65
  %and.i.i.i = and i32 %3, 31
  %cmp.i.i.i = icmp ult i32 %3, 32
  %notmask.i.i = shl nsw i32 -1, %and.i.i.i
  %shl.i.op.i.i = xor i32 %notmask.i.i, -1
  %sub.i.i = select i1 %cmp.i.i.i, i32 %shl.i.op.i.i, i32 -1
  %and.i.i = and i32 %sub.i.i, %2
  %shr.i.i.i = lshr i32 %2, %and.i.i.i
  %4 = select i1 %cmp.i.i.i, i32 %shr.i.i.i, i32 0
  %vecinit.i.i.i = insertelement <2 x i32> undef, i32 %and.i.i, i64 0
  %vecinit1.i.i.i = insertelement <2 x i32> %vecinit.i.i.i, i32 %4, i64 1
  %t.i.i.i = getelementptr inbounds %"struct.metal::texture2d", ptr %agg.tmp.sroa.0.0.copyload, i64 0, i32 0
  %5 = load ptr addrspace(1), ptr %t.i.i.i, align 8, !tbaa !66
  %6 = tail call ptr addrspace(2) @air.get_read_sampler() #10
  %7 = tail call { <4 x i32>, i8 } @air.read_texture_2d.u.v4i32(ptr addrspace(1) readonly captures(none) %5, ptr addrspace(2) %6, <2 x i32> %vecinit1.i.i.i, <2 x i32> zeroinitializer, i32 0, i32 0) #11
  %8 = extractvalue { <4 x i32>, i8 } %7, 0
  %add.i = add i32 %2, 1
  %and.i21.i = and i32 %sub.i.i, %add.i
  %shr.i.i22.i = lshr i32 %add.i, %and.i.i.i
  %9 = select i1 %cmp.i.i.i, i32 %shr.i.i22.i, i32 0
  %vecinit.i.i23.i = insertelement <2 x i32> undef, i32 %and.i21.i, i64 0
  %vecinit1.i.i24.i = insertelement <2 x i32> %vecinit.i.i23.i, i32 %9, i64 1
  %10 = tail call { <4 x i32>, i8 } @air.read_texture_2d.u.v4i32(ptr addrspace(1) readonly captures(none) %5, ptr addrspace(2) %6, <2 x i32> %vecinit1.i.i24.i, <2 x i32> zeroinitializer, i32 0, i32 0) #11
  %11 = extractvalue { <4 x i32>, i8 } %10, 0
  %12 = shufflevector <4 x i32> %8, <4 x i32> poison, <2 x i32> <i32 0, i32 1>
  %astype.i = bitcast <2 x i32> %12 to <2 x float>
  %13 = shufflevector <4 x i32> %8, <4 x i32> poison, <2 x i32> <i32 2, i32 3>
  %astype3.i = bitcast <2 x i32> %13 to <2 x float>
  %14 = extractelement <4 x i32> %11, i64 0
  %_up = getelementptr inbounds %struct.ANGLE_VertexIn, ptr %ANGLE_vertexIn, i64 0, i32 0
  %15 = load <2 x float>, ptr %_up, align 8
  %splat.splat = shufflevector <2 x float> %15, <2 x float> poison, <2 x i32> zeroinitializer
  %mul = fmul reassoc nsz arcp contract afn <2 x float> %splat.splat, %astype.i
  %splat.splat9 = shufflevector <2 x float> %15, <2 x float> undef, <2 x i32> <i32 1, i32 1>
  %mul10 = fmul reassoc nsz arcp contract afn <2 x float> %splat.splat9, %astype3.i
  %add = fadd reassoc nsz arcp contract afn <2 x float> %mul, %mul10
  %cmp11 = icmp eq i32 %14, 0
  %spec.select = select i1 %cmp11, <2 x float> zeroinitializer, <2 x float> %add
  br label %if.end30

sw.bb15:                                          ; preds = %if.then, %if.then
  %_un17 = getelementptr inbounds %struct._uB, ptr addrspace(2) %0, i64 0, i32 1
  %16 = load i32, ptr addrspace(2) %_un17, align 4, !tbaa !64
  %add18 = add i32 %16, 2
  %agg.tmp20.sroa.0.0..sroa_idx = getelementptr inbounds %struct.ANGLE_TextureEnvs, ptr %ANGLE_textureEnvs, i64 0, i32 0, i32 0
  %agg.tmp20.sroa.0.0.copyload = load ptr, ptr %agg.tmp20.sroa.0.0..sroa_idx, align 8, !tbaa.struct !62
  %_ubits.i.i77 = getelementptr inbounds %struct._uB, ptr addrspace(2) %0, i64 0, i32 0
  %17 = load i32, ptr addrspace(2) %_ubits.i.i77, align 4, !tbaa !65
  %and.i.i.i78 = and i32 %17, 31
  %cmp.i.i.i79 = icmp ult i32 %17, 32
  %notmask.i.i80 = shl nsw i32 -1, %and.i.i.i78
  %shl.i.op.i.i81 = xor i32 %notmask.i.i80, -1
  %sub.i.i82 = select i1 %cmp.i.i.i79, i32 %shl.i.op.i.i81, i32 -1
  %and.i.i83 = and i32 %sub.i.i82, %add18
  %shr.i.i.i84 = lshr i32 %add18, %and.i.i.i78
  %18 = select i1 %cmp.i.i.i79, i32 %shr.i.i.i84, i32 0
  %vecinit.i.i.i85 = insertelement <2 x i32> undef, i32 %and.i.i83, i64 0
  %vecinit1.i.i.i86 = insertelement <2 x i32> %vecinit.i.i.i85, i32 %18, i64 1
  %t.i.i.i87 = getelementptr inbounds %"struct.metal::texture2d", ptr %agg.tmp20.sroa.0.0.copyload, i64 0, i32 0
  %19 = load ptr addrspace(1), ptr %t.i.i.i87, align 8, !tbaa !66
  %20 = tail call ptr addrspace(2) @air.get_read_sampler() #10
  %21 = tail call { <4 x i32>, i8 } @air.read_texture_2d.u.v4i32(ptr addrspace(1) readonly captures(none) %19, ptr addrspace(2) %20, <2 x i32> %vecinit1.i.i.i86, <2 x i32> zeroinitializer, i32 0, i32 0) #11
  %22 = extractvalue { <4 x i32>, i8 } %21, 0
  %23 = shufflevector <4 x i32> %22, <4 x i32> poison, <2 x i32> <i32 0, i32 1>
  %astype.i93 = bitcast <2 x i32> %23 to <2 x float>
  %24 = shufflevector <4 x i32> %22, <4 x i32> poison, <2 x i32> <i32 2, i32 3>
  %astype3.i94 = bitcast <2 x i32> %24 to <2 x float>
  %_up24 = getelementptr inbounds %struct.ANGLE_VertexIn, ptr %ANGLE_vertexIn, i64 0, i32 0
  %25 = load <2 x float>, ptr %_up24, align 8, !tbaa !38
  %mul25 = fmul reassoc nsz arcp contract afn <2 x float> %25, %astype3.i94
  %add27 = fadd reassoc nsz arcp contract afn <2 x float> %mul25, %astype.i93
  br label %if.end30

if.else28:                                        ; preds = %entry
  %_up29 = getelementptr inbounds %struct.ANGLE_VertexIn, ptr %ANGLE_vertexIn, i64 0, i32 0
  %26 = load <2 x float>, ptr %_up29, align 8, !tbaa !38
  br label %if.end30

if.end30:                                         ; preds = %if.else28, %sw.bb15, %sw.bb, %if.then
  %_uq.2 = phi <2 x float> [ %26, %if.else28 ], [ zeroinitializer, %if.then ], [ %add27, %sw.bb15 ], [ %spec.select, %sw.bb ]
  %27 = extractelement <2 x float> %_uq.2, i64 0
  %mul31 = fmul reassoc nsz arcp contract afn float %27, 5.000000e-01
  %add32 = fadd reassoc nsz arcp contract afn float %mul31, 5.000000e-01
  %28 = extractelement <2 x float> %_uq.2, i64 1
  %mul33 = fmul reassoc nsz arcp contract afn float %28, 5.000000e-01
  %sub = fsub reassoc nsz arcp contract afn float 5.000000e-01, %mul33
  %vecinit.i = insertelement <2 x float> undef, float %add32, i64 0
  %vecinit1.i = insertelement <2 x float> %vecinit.i, float %sub, i64 1
  store <2 x float> %vecinit1.i, ptr %_uv, align 16, !tbaa !38
  %_uz = getelementptr inbounds %struct._uB, ptr addrspace(2) %0, i64 0, i32 3
  %29 = load float, ptr addrspace(2) %_uz, align 4, !tbaa !69
  %30 = insertelement <4 x float> <float poison, float poison, float poison, float 1.000000e+00>, float %27, i64 0
  %31 = insertelement <4 x float> %30, float %28, i64 1
  %vecinit3.i = insertelement <4 x float> %31, float %29, i64 2
  store <4 x float> %vecinit3.i, ptr %gl_Position, align 16, !tbaa !38
  ret void
}

; Function Attrs: mustprogress nofree nounwind willreturn memory(argmem: read)
declare { <4 x i32>, i8 } @air.read_texture_2d.u.v4i32(ptr addrspace(1) readonly captures(none), ptr addrspace(2), <2 x i32>, <2 x i32>, i32, i32) local_unnamed_addr #4

; Function Attrs: mustprogress nofree nounwind willreturn memory(inaccessiblemem: read)
declare ptr addrspace(2) @air.get_read_sampler() local_unnamed_addr #5

; Function Attrs: nocallback nofree nosync nounwind willreturn memory(argmem: readwrite)
declare void @llvm.lifetime.end.p0(i64 immarg, ptr captures(none)) #6

; Function Attrs: nocallback nofree nosync nounwind willreturn memory(argmem: readwrite)
declare void @llvm.lifetime.start.p0(i64 immarg, ptr captures(none)) #6

attributes #0 = { mustprogress nofree norecurse nosync nounwind willreturn memory(write) "approx-func-fp-math"="true" "frame-pointer"="all" "min-legal-vector-width"="0" "no-builtins" "no-signed-zeros-fp-math"="true" "no-trapping-math"="true" "stack-protector-buffer-size"="8" "unsafe-fp-math"="true" }
attributes #1 = { convergent mustprogress nofree nounwind willreturn "approx-func-fp-math"="true" "frame-pointer"="all" "min-legal-vector-width"="128" "no-builtins" "no-signed-zeros-fp-math"="true" "no-trapping-math"="true" "stack-protector-buffer-size"="8" "unsafe-fp-math"="true" }
attributes #2 = { mustprogress nofree nosync nounwind willreturn memory(none) }
attributes #3 = { mustprogress nofree nounwind willreturn "approx-func-fp-math"="true" "frame-pointer"="all" "min-legal-vector-width"="128" "no-builtins" "no-signed-zeros-fp-math"="true" "no-trapping-math"="true" "stack-protector-buffer-size"="8" "unsafe-fp-math"="true" }
attributes #4 = { mustprogress nofree nounwind willreturn memory(argmem: read) }
attributes #5 = { mustprogress nofree nounwind willreturn memory(inaccessiblemem: read) }
attributes #6 = { nocallback nofree nosync nounwind willreturn memory(argmem: readwrite) }
attributes #7 = { nounwind }
attributes #8 = { nobuiltin "no-builtins" }
attributes #9 = { nounwind willreturn memory(none) }
attributes #10 = { nounwind willreturn memory(inaccessiblemem: read) }
attributes #11 = { nounwind willreturn memory(argmem: read) }

!llvm.module.flags = !{!0, !1, !2, !3, !4, !5, !6, !7}
!llvm.ident = !{!8}
!air.version = !{!9}
!air.language_version = !{!10}
!air.compile_options = !{!11, !12, !13}
!air.vertex = !{!14}
!air.function_constants = !{!32}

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
!19 = !{!20, !24, !25, !27, !28, !29, !30, !31}
!20 = !{i32 0, !"air.indirect_buffer", !"air.buffer_size", i32 8, !"air.location_index", i32 25, i32 1, !"air.read", !"air.address_space", i32 2, !"air.struct_type_info", !21, !"air.arg_type_size", i32 8, !"air.arg_type_align_size", i32 8, !"air.arg_type_name", !"ANGLE_UniformBuffer", !"air.arg_name", !"ANGLE_uniformBuffer"}
!21 = !{i32 0, i32 8, i32 0, !"_uB", !"_ub", !"air.indirect_argument", !22}
!22 = !{i32 0, !"air.buffer", !"air.location_index", i32 0, i32 1, !"air.read", !"air.address_space", i32 2, !"air.struct_type_info", !23, !"air.arg_type_size", i32 16, !"air.arg_type_align_size", i32 4, !"air.arg_type_name", !"_uB", !"air.arg_name", !"_ub"}
!23 = !{i32 0, i32 4, i32 0, !"uint", !"_ubits", i32 4, i32 4, i32 0, !"uint", !"_un", i32 8, i32 4, i32 0, !"uint", !"_um", i32 12, i32 4, i32 0, !"float", !"_uz"}
!24 = !{i32 1, !"air.vertex_input", !"air.location_index", i32 0, i32 1, !"air.arg_type_name", !"float2", !"air.arg_name", !"_up"}
!25 = !{i32 2, !"air.buffer", !"air.buffer_size", i32 64, !"air.location_index", i32 17, i32 1, !"air.read", !"air.address_space", i32 2, !"air.struct_type_info", !26, !"air.arg_type_size", i32 64, !"air.arg_type_align_size", i32 16, !"air.arg_type_name", !"ANGLEUniformBlock", !"air.arg_name", !"ANGLE_angleUniforms"}
!26 = !{i32 0, i32 8, i32 0, !"float2", !"ANGLE_depthRange", i32 8, i32 4, i32 0, !"uint", !"ANGLE_renderArea", i32 12, i32 4, i32 0, !"uint", !"ANGLE_flipXY", i32 16, i32 4, i32 0, !"uint", !"ANGLE_misc", i32 20, i32 4, i32 0, !"int", !"ANGLE_baseInstance", i32 24, i32 8, i32 0, !"uint2", !"ANGLE_acbBufferOffsets", i32 32, i32 16, i32 0, !"int4", !"ANGLE_xfbBufferOffsets", i32 48, i32 4, i32 0, !"int", !"ANGLE_xfbVerticesPerInstance", i32 52, i32 4, i32 0, !"uint", !"ANGLE_coverageMask", i32 56, i32 8, i32 0, !"uint2", !"ANGLE_unused"}
!27 = !{i32 3, !"air.texture", !"air.location_index", i32 0, i32 1, !"air.sample", !"air.arg_type_name", !"texture2d<uint, sample>", !"air.arg_name", !"ANGLE__1_d_texture"}
!28 = !{i32 4, !"air.sampler", !"air.location_index", i32 0, i32 1, !"air.arg_type_name", !"sampler", !"air.arg_name", !"ANGLE__2_d_sampler"}
!29 = !{i32 5, !"air.instance_id", !"air.arg_type_name", !"uint", !"air.arg_name", !"ANGLE_instanceIdMod", !"air.arg_unused"}
!30 = !{i32 6, !"air.base_instance", !"air.arg_type_name", !"uint", !"air.arg_name", !"ANGLE_baseInstance", !"air.arg_unused"}
!31 = !{i32 7, !"air.vertex_id", !"air.arg_type_name", !"uint", !"air.arg_name", !"ANGLE_vertexIDMetal", !"air.arg_unused"}
!32 = !{ptr addrspace(2) @_Z23ANGLERasterizerDisabled.MTL_FC_INIT_1_b, !"bool", !"ANGLERasterizerDisabled", i32 1, i1 true}
!33 = !{!34, !34, i64 0}
!34 = !{!"bool", !35, i64 0}
!35 = !{!"omnipotent char", !36, i64 0}
!36 = !{!"Simple C++ TBAA"}
!37 = !{i8 0, i8 2}
!38 = !{!35, !35, i64 0}
!39 = !{!40, !42, i64 0}
!40 = !{!"_ZTS17ANGLE_TextureEnvs", !41, i64 0}
!41 = !{!"_ZTS16ANGLE_TextureEnvIN5metal9texture2dIjLNS0_6accessE0ELNS0_16memory_coherenceE0EvEEE", !42, i64 0, !42, i64 8}
!42 = !{!"any pointer", !35, i64 0}
!43 = !{!40, !42, i64 8}
!44 = !{!45, !46, i64 32}
!45 = !{!"_ZTS15ANGLE_VertexOut", !35, i64 0, !35, i64 16, !46, i64 32}
!46 = !{!"float", !35, i64 0}
!47 = !{!48}
!48 = distinct !{!48, !49, !"air-alias-scope-arg(2)"}
!49 = distinct !{!49, !"air-alias-scopes(main0)"}
!50 = !{!51, !52, !53}
!51 = distinct !{!51, !49, !"air-alias-scope-arg(0)"}
!52 = distinct !{!52, !49, !"air-alias-scope-textures"}
!53 = distinct !{!53, !49, !"air-alias-scope-samplers"}
!54 = !{!55, !56, i64 16}
!55 = !{!"_ZTS17ANGLEUniformBlock", !35, i64 0, !56, i64 8, !56, i64 12, !56, i64 16, !56, i64 20, !35, i64 24, !35, i64 32, !56, i64 48, !56, i64 52, !35, i64 56}
!56 = !{!"int", !35, i64 0}
!57 = !{!55, !56, i64 12}
!58 = !{!59, !42, i64 0}
!59 = !{!"_ZTS19ANGLE_UniformBuffer", !42, i64 0}
!60 = !{!61, !56, i64 8}
!61 = !{!"_ZTS3_uB", !56, i64 0, !56, i64 4, !56, i64 8, !46, i64 12}
!62 = !{i64 0, i64 8, !63, i64 8, i64 8, !63}
!63 = !{!42, !42, i64 0}
!64 = !{!61, !56, i64 4}
!65 = !{!61, !56, i64 0}
!66 = !{!67, !68, i64 0}
!67 = !{!"_ZTSN5metal9texture2dIjLNS_6accessE0ELNS_16memory_coherenceE0EvEE", !68, i64 0}
!68 = !{!"__metal_texture_2d_t", !35, i64 0}
!69 = !{!61, !46, i64 12}
