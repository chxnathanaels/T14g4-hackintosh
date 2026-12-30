; ModuleID = 'nvmtl-air'
source_filename = "main0"
target datalayout = "e-p:64:64:64-i1:8:8-i8:8:8-i16:16:16-i32:32:32-i64:64:64-f32:32:32-f64:64:64-v16:16:16-v24:32:32-v32:32:32-v48:64:64-v64:64:64-v96:128:128-v128:128:128-v192:256:256-v256:256:256-v512:512:512-v1024:1024:1024-n8:16:32"
target triple = "air64_v28-apple-macosx26.7.0"

%struct.ANGLE_FragmentOut = type { <4 x float>, i32, [12 x i8] }
%struct.ANGLE_FragmentIn = type { <2 x float> }
%struct.ANGLE_TextureEnvs = type { %"struct.metal::array" }
%"struct.metal::array" = type { [4 x %struct.ANGLE_TextureEnv] }
%struct.ANGLE_TextureEnv = type { ptr, ptr }
%struct.ANGLEUniformBlock = type { <2 x float>, i32, i32, i32, i32, <2 x i32>, <4 x i32>, i32, i32, <2 x i32> }
%"struct.metal::texture2d" = type { ptr addrspace(1) }
%struct.ANGLE_UserUniforms = type { float }

@__metal_implicit_fc_pred_0 = internal addrspace(2) global i8 0, align 1
@llvm.global_ctors = appending global [1 x { i32, ptr, ptr }] [{ i32, ptr, ptr } { i32 65535, ptr @_GLOBAL__sub_I_program_source, ptr null }]
@_ZL27ANGLEEmulateAlphaToCoverage = internal unnamed_addr addrspace(2) global i8 undef, align 1
@_Z27ANGLEEmulateAlphaToCoverage.MTL_FC_INIT_4_b = internal unnamed_addr addrspace(2) externally_initialized constant i8 undef, section "air.fc_initializer", align 1
@_ZL26ANGLEMultisampledRendering = internal unnamed_addr addrspace(2) global i8 undef, align 1
@_Z26ANGLEMultisampledRendering.MTL_FC_INIT_2_b = internal unnamed_addr addrspace(2) externally_initialized constant i8 undef, section "air.fc_initializer", align 1
@llvm.compiler.used = appending global [1 x ptr] [ptr addrspacecast (ptr addrspace(2) @__metal_implicit_fc_pred_0 to ptr)], section "llvm.metadata"

; Function Attrs: mustprogress nofree nosync nounwind willreturn
define internal void @_GLOBAL__sub_I_program_source() #0 section "air.static_init" {
entry:
  %0 = load i8, ptr addrspace(2) @_Z26ANGLEMultisampledRendering.MTL_FC_INIT_2_b, align 1, !tbaa !30, !range !34
  store i8 %0, ptr addrspace(2) @_ZL26ANGLEMultisampledRendering, align 1, !tbaa !30
  %1 = load i8, ptr addrspace(2) @_Z27ANGLEEmulateAlphaToCoverage.MTL_FC_INIT_4_b, align 1, !tbaa !30, !range !34
  store i8 %1, ptr addrspace(2) @_ZL27ANGLEEmulateAlphaToCoverage, align 1, !tbaa !30
  %2 = tail call i8 @air.normalize_function_constant_predicate.i8(i8 %0) #7
  store i8 %2, ptr addrspace(2) @__metal_implicit_fc_pred_0, align 1
  ret void
}

; Function Attrs: mustprogress nofree nosync nounwind willreturn memory(none)
declare i8 @air.normalize_function_constant_predicate.i8(i8) local_unnamed_addr #1

; Function Attrs: convergent mustprogress nofree nounwind
define <{ <4 x float>, i32 }> @main0(<2 x float> %ANGLE_fragmentIn.0, ptr addrspace(2) noundef readonly align 4 captures(none) dereferenceable(4) "air-buffer-no-alias" %ANGLE_userUniforms, ptr addrspace(2) noundef readonly align 16 captures(none) dereferenceable(64) "air-buffer-no-alias" %ANGLE_angleUniforms, ptr byval([4 x ptr addrspace(1)]) %ANGLE__1_t_texture, ptr byval([4 x ptr addrspace(2)]) %ANGLE__2_t_sampler, <4 x float> noundef %gl_FragCoord) local_unnamed_addr #2 {
entry:
  %retval = alloca %struct.ANGLE_FragmentOut, align 16
  %ANGLE_fragmentIn = alloca %struct.ANGLE_FragmentIn, align 8
  %ANGLE_textureEnvs = alloca %struct.ANGLE_TextureEnvs, align 8
  %_uv = getelementptr inbounds %struct.ANGLE_FragmentIn, ptr %ANGLE_fragmentIn, i64 0, i32 0
  store <2 x float> %ANGLE_fragmentIn.0, ptr %_uv, align 8, !tbaa !35
  %0 = bitcast ptr %ANGLE_textureEnvs to ptr
  call void @llvm.lifetime.start.p0(i64 64, ptr nonnull %0) #8
  %1 = bitcast ptr %ANGLE_textureEnvs to ptr
  store ptr %ANGLE__1_t_texture, ptr %1, align 8, !tbaa !36
  %sampler = getelementptr inbounds %struct.ANGLE_TextureEnvs, ptr %ANGLE_textureEnvs, i64 0, i32 0, i32 0, i64 0, i32 1
  %2 = bitcast ptr %sampler to ptr
  store ptr %ANGLE__2_t_sampler, ptr %2, align 8, !tbaa !39
  %arrayidx.i148 = getelementptr inbounds [4 x ptr addrspace(1)], ptr %ANGLE__1_t_texture, i64 0, i64 1
  %texture14 = getelementptr inbounds %struct.ANGLE_TextureEnvs, ptr %ANGLE_textureEnvs, i64 0, i32 0, i32 0, i64 1, i32 0
  %3 = bitcast ptr %texture14 to ptr
  store ptr %arrayidx.i148, ptr %3, align 8, !tbaa !36
  %arrayidx.i156 = getelementptr inbounds [4 x ptr addrspace(2)], ptr %ANGLE__2_t_sampler, i64 0, i64 1
  %sampler19 = getelementptr inbounds %struct.ANGLE_TextureEnvs, ptr %ANGLE_textureEnvs, i64 0, i32 0, i32 0, i64 1, i32 1
  %4 = bitcast ptr %sampler19 to ptr
  store ptr %arrayidx.i156, ptr %4, align 8, !tbaa !39
  %arrayidx.i146 = getelementptr inbounds [4 x ptr addrspace(1)], ptr %ANGLE__1_t_texture, i64 0, i64 2
  %texture24 = getelementptr inbounds %struct.ANGLE_TextureEnvs, ptr %ANGLE_textureEnvs, i64 0, i32 0, i32 0, i64 2, i32 0
  %5 = bitcast ptr %texture24 to ptr
  store ptr %arrayidx.i146, ptr %5, align 8, !tbaa !36
  %arrayidx.i154 = getelementptr inbounds [4 x ptr addrspace(2)], ptr %ANGLE__2_t_sampler, i64 0, i64 2
  %sampler29 = getelementptr inbounds %struct.ANGLE_TextureEnvs, ptr %ANGLE_textureEnvs, i64 0, i32 0, i32 0, i64 2, i32 1
  %6 = bitcast ptr %sampler29 to ptr
  store ptr %arrayidx.i154, ptr %6, align 8, !tbaa !39
  %arrayidx.i144 = getelementptr inbounds [4 x ptr addrspace(1)], ptr %ANGLE__1_t_texture, i64 0, i64 3
  %texture34 = getelementptr inbounds %struct.ANGLE_TextureEnvs, ptr %ANGLE_textureEnvs, i64 0, i32 0, i32 0, i64 3, i32 0
  %7 = bitcast ptr %texture34 to ptr
  store ptr %arrayidx.i144, ptr %7, align 8, !tbaa !36
  %arrayidx.i152 = getelementptr inbounds [4 x ptr addrspace(2)], ptr %ANGLE__2_t_sampler, i64 0, i64 3
  %sampler39 = getelementptr inbounds %struct.ANGLE_TextureEnvs, ptr %ANGLE_textureEnvs, i64 0, i32 0, i32 0, i64 3, i32 1
  %8 = bitcast ptr %sampler39 to ptr
  store ptr %arrayidx.i152, ptr %8, align 8, !tbaa !39
  call fastcc void @_Z13ANGLE__0_mainR17ANGLE_FragmentOutR16ANGLE_FragmentInRU11MTLconstantK18ANGLE_UserUniformsR17ANGLE_TextureEnvs(ptr noundef nonnull align 16 dereferenceable(32) %retval, ptr noundef nonnull align 8 dereferenceable(8) %ANGLE_fragmentIn, ptr addrspace(2) noundef align 4 dereferenceable(4) %ANGLE_userUniforms, ptr noundef nonnull align 8 dereferenceable(64) %ANGLE_textureEnvs) #9
  %9 = load i8, ptr addrspace(2) @_ZL26ANGLEMultisampledRendering, align 1, !tbaa !30, !range !34
  %tobool.not = icmp eq i8 %9, 0
  br i1 %tobool.not, label %entry.if.end93_crit_edge, label %if.then

entry.if.end93_crit_edge:                         ; preds = %entry
  %ANGLE_metal_SampleMask95.phi.trans.insert = getelementptr inbounds %struct.ANGLE_FragmentOut, ptr %retval, i64 0, i32 1
  %.pre = load i32, ptr %ANGLE_metal_SampleMask95.phi.trans.insert, align 16, !tbaa !40
  br label %if.end93

if.then:                                          ; preds = %entry
  %ANGLE_coverageMask = getelementptr inbounds %struct.ANGLEUniformBlock, ptr addrspace(2) %ANGLE_angleUniforms, i64 0, i32 8
  %10 = load i32, ptr addrspace(2) %ANGLE_coverageMask, align 4, !tbaa !43, !alias.scope !45, !noalias !48
  %ANGLE_metal_SampleMask = getelementptr inbounds %struct.ANGLE_FragmentOut, ptr %retval, i64 0, i32 1
  %11 = load i8, ptr addrspace(2) @_ZL27ANGLEEmulateAlphaToCoverage, align 1, !tbaa !30, !range !34
  %tobool54.not = icmp eq i8 %11, 0
  br i1 %tobool54.not, label %if.end93, label %if.then55

if.then55:                                        ; preds = %if.then
  %ANGLE_misc = getelementptr inbounds %struct.ANGLEUniformBlock, ptr addrspace(2) %ANGLE_angleUniforms, i64 0, i32 3
  %12 = load i32, ptr addrspace(2) %ANGLE_misc, align 16, !tbaa !52, !alias.scope !45, !noalias !48
  %13 = and i32 %12, 2097152
  %tobool58.not = icmp eq i32 %13, 0
  br i1 %tobool58.not, label %if.end93, label %if.then60

if.then60:                                        ; preds = %if.then55
  %14 = extractelement <4 x float> %gl_FragCoord, i64 0
  %15 = call i32 @air.convert.s.i32.f.f32(float %14) #7
  %16 = extractelement <4 x float> %gl_FragCoord, i64 1
  %17 = call i32 @air.convert.s.i32.f.f32(float %16) #7
  %shl.i170 = shl i32 %15, 1
  %and62 = and i32 %17, 1
  %sub.i174 = sub i32 %shl.i170, %and62
  %and64 = and i32 %sub.i174, 3
  %_uo = getelementptr inbounds %struct.ANGLE_FragmentOut, ptr %retval, i64 0, i32 0
  %18 = load <4 x float>, ptr %_uo, align 16
  %19 = extractelement <4 x float> %18, i64 3
  %20 = call reassoc nsz arcp contract afn float @air.fast_saturate.f32(float %19) #7
  %mul66 = fmul reassoc nsz arcp contract afn float %20, 5.100000e+02
  %21 = call reassoc nsz arcp contract afn float @air.fast_clamp.f32(float %mul66, float 0xC1E0000000000000, float 0x41E0000000000000) #7
  %22 = call i32 @air.convert.s.i32.f.f32(float %21) #7
  %23 = call i32 @air.get_num_samples.i32(i32 0) #7
  switch i32 %23, label %sw.epilog [
    i32 2, label %sw.bb
    i32 4, label %sw.bb75
    i32 8, label %sw.bb82
  ]

sw.bb:                                            ; preds = %if.then60
  %shl.i168.neg = mul nsw i32 %and64, -64
  %add.i177 = add i32 %22, 225
  %sub.i173 = add i32 %add.i177, %shl.i168.neg
  %shr.i186 = ashr i32 %sub.i173, 8
  %mul.i = mul nsw i32 %shr.i186, 3
  %shr.i184 = ashr i32 %mul.i, 1
  br label %sw.epilog

sw.bb75:                                          ; preds = %if.then60
  %shl.i166.neg = mul nsw i32 %and64, -32
  %add.i176 = add i32 %22, 113
  %sub.i172 = add i32 %add.i176, %shl.i166.neg
  %24 = lshr i32 %sub.i172, 5
  %and.i = and i32 %24, 28
  %shr.i180 = lshr i32 1030416, %and.i
  %cmp.i = icmp ult i32 %sub.i172, 1024
  %25 = select i1 %cmp.i, i32 %shr.i180, i32 0
  br label %sw.epilog

sw.bb82:                                          ; preds = %if.then60
  %shl.i.neg = mul nsw i32 %and64, -16
  %add.i = add i32 %22, 57
  %sub.i = add i32 %add.i, %shl.i.neg
  %26 = lshr i32 %sub.i, 6
  %and.i188 = and i32 %26, 31
  %shl.i189 = shl nsw i32 -1, %and.i188
  %cmp.i190 = icmp ult i32 %sub.i, 2048
  %shl.i189.op = xor i32 %shl.i189, -1
  %neg = select i1 %cmp.i190, i32 %shl.i189.op, i32 -1
  br label %sw.epilog

sw.epilog:                                        ; preds = %sw.bb82, %sw.bb75, %sw.bb, %if.then60
  %ANGLE_sbd0.0 = phi i32 [ %22, %if.then60 ], [ %neg, %sw.bb82 ], [ %25, %sw.bb75 ], [ %shr.i184, %sw.bb ]
  %and89 = and i32 %ANGLE_sbd0.0, %10
  store i32 %and89, ptr %ANGLE_metal_SampleMask, align 16, !tbaa !40
  br label %if.end93

if.end93:                                         ; preds = %sw.epilog, %if.then55, %if.then, %entry.if.end93_crit_edge
  %27 = phi i32 [ %.pre, %entry.if.end93_crit_edge ], [ %and89, %sw.epilog ], [ %10, %if.then55 ], [ %10, %if.then ]
  call void @llvm.lifetime.end.p0(i64 64, ptr nonnull %0) #8
  %_uo94 = getelementptr inbounds %struct.ANGLE_FragmentOut, ptr %retval, i64 0, i32 0
  %28 = load <4 x float>, ptr %_uo94, align 16, !tbaa !35
  %29 = insertvalue <{ <4 x float>, i32 }> undef, <4 x float> %28, 0
  %30 = insertvalue <{ <4 x float>, i32 }> %29, i32 %27, 1
  ret <{ <4 x float>, i32 }> %30
}

; Function Attrs: mustprogress nofree nosync nounwind willreturn memory(none)
declare i32 @air.get_num_samples.i32(i32) local_unnamed_addr #1

; Function Attrs: mustprogress nofree nosync nounwind willreturn memory(none)
declare i32 @air.convert.s.i32.f.f32(float) local_unnamed_addr #1

; Function Attrs: mustprogress nofree nosync nounwind willreturn memory(none)
declare float @air.fast_clamp.f32(float, float, float) local_unnamed_addr #1

; Function Attrs: mustprogress nofree nosync nounwind willreturn memory(none)
declare float @air.fast_saturate.f32(float) local_unnamed_addr #1

; Function Attrs: mustprogress nofree nounwind
define internal fastcc void @_Z13ANGLE__0_mainR17ANGLE_FragmentOutR16ANGLE_FragmentInRU11MTLconstantK18ANGLE_UserUniformsR17ANGLE_TextureEnvs(ptr noundef nonnull writeonly align 16 captures(none) dereferenceable(32) %ANGLE_fragmentOut, ptr noundef nonnull readonly align 8 captures(none) dereferenceable(8) %ANGLE_fragmentIn, ptr addrspace(2) noundef readonly align 4 captures(none) dereferenceable(4) %ANGLE_userUniforms, ptr noundef nonnull readonly align 8 captures(none) dereferenceable(64) %ANGLE_textureEnvs) unnamed_addr #3 {
entry:
  %_uo = getelementptr inbounds %struct.ANGLE_FragmentOut, ptr %ANGLE_fragmentOut, i64 0, i32 0
  store <4 x float> zeroinitializer, ptr %_uo, align 16, !tbaa !35
  %texture.i51 = getelementptr inbounds %struct.ANGLE_TextureEnvs, ptr %ANGLE_textureEnvs, i64 0, i32 0, i32 0, i64 0, i32 0
  %0 = load ptr, ptr %texture.i51, align 8, !tbaa !36
  %t.i = getelementptr inbounds %"struct.metal::texture2d", ptr %0, i64 0, i32 0
  %1 = load ptr addrspace(1), ptr %t.i, align 8, !tbaa !53
  %2 = tail call i32 @air.get_width_texture_2d(ptr addrspace(1) readonly captures(none) %1, i32 0) #10
  %vecinit.i53 = insertelement <2 x i32> undef, i32 %2, i64 0
  %3 = tail call i32 @air.get_height_texture_2d(ptr addrspace(1) readonly captures(none) %1, i32 0) #10
  %vecinit3.i55 = insertelement <2 x i32> %vecinit.i53, i32 %3, i64 1
  %4 = tail call reassoc nsz arcp contract afn <2 x float> @air.convert.f.v2f32.s.v2i32(<2 x i32> %vecinit3.i55) #7
  %_uv = getelementptr inbounds %struct.ANGLE_FragmentIn, ptr %ANGLE_fragmentIn, i64 0, i32 0
  %5 = load <2 x float>, ptr %_uv, align 8, !tbaa !35
  %mul = fmul reassoc nsz arcp contract afn <2 x float> %5, %4
  %6 = tail call reassoc nsz arcp contract afn <2 x float> @air.fast_clamp.v2f32(<2 x float> %mul, <2 x float> splat (float 0xC1E0000000000000), <2 x float> splat (float 0x41E0000000000000)) #7
  %7 = tail call <2 x i32> @air.convert.s.v2i32.f.v2f32(<2 x float> %6) #7
  %sub.i.i = add <2 x i32> %vecinit3.i55, splat (i32 -1)
  %8 = tail call ptr addrspace(2) @air.get_read_sampler() #11
  %texture.i = getelementptr inbounds %struct.ANGLE_TextureEnvs, ptr %ANGLE_textureEnvs, i64 0, i32 0, i32 0, i64 1, i32 0
  %9 = load ptr, ptr %texture.i, align 8, !tbaa !36
  %t.i70 = getelementptr inbounds %"struct.metal::texture2d", ptr %9, i64 0, i32 0
  %10 = load ptr addrspace(1), ptr %t.i70, align 8, !tbaa !53
  %11 = tail call i32 @air.get_width_texture_2d(ptr addrspace(1) readonly captures(none) %10, i32 0) #10
  %vecinit.i = insertelement <2 x i32> undef, i32 %11, i64 0
  %12 = tail call i32 @air.get_height_texture_2d(ptr addrspace(1) readonly captures(none) %10, i32 0) #10
  %vecinit3.i = insertelement <2 x i32> %vecinit.i, i32 %12, i64 1
  %13 = tail call reassoc nsz arcp contract afn <2 x float> @air.convert.f.v2f32.s.v2i32(<2 x i32> %vecinit3.i) #7
  %mul11 = fmul reassoc nsz arcp contract afn <2 x float> %13, %5
  %14 = tail call reassoc nsz arcp contract afn <2 x float> @air.fast_clamp.v2f32(<2 x float> %mul11, <2 x float> splat (float 0xC1E0000000000000), <2 x float> splat (float 0x41E0000000000000)) #7
  %15 = tail call <2 x i32> @air.convert.s.v2i32.f.v2f32(<2 x float> %14) #7
  %sub.i.i76 = add <2 x i32> %vecinit3.i, splat (i32 -1)
  br label %while.body

while.body:                                       ; preds = %while.body, %entry
  %_ua.081 = phi <4 x float> [ zeroinitializer, %entry ], [ %add18, %while.body ]
  %_ui.080 = phi i32 [ 0, %entry ], [ %add.i, %while.body ]
  %splat.splatinsert.i67 = insertelement <2 x i32> poison, i32 %_ui.080, i64 0
  %splat.splat.i68 = shufflevector <2 x i32> %splat.splatinsert.i67, <2 x i32> poison, <2 x i32> zeroinitializer
  %add.i69 = add <2 x i32> %splat.splat.i68, %7
  %16 = tail call <2 x i32> @air.clamp.s.v2i32(<2 x i32> %add.i69, <2 x i32> zeroinitializer, <2 x i32> %sub.i.i) #7
  %17 = tail call { <4 x float>, i8 } @air.read_texture_2d.v4f32(ptr addrspace(1) readonly captures(none) %1, ptr addrspace(2) %8, <2 x i32> %16, <2 x i32> zeroinitializer, i32 0, i32 0) #10
  %18 = extractvalue { <4 x float>, i8 } %17, 0
  %add = fadd reassoc nsz arcp contract afn <4 x float> %18, %_ua.081
  %sub.i = sub <2 x i32> %15, %splat.splat.i68
  %19 = tail call <2 x i32> @air.clamp.s.v2i32(<2 x i32> %sub.i, <2 x i32> zeroinitializer, <2 x i32> %sub.i.i76) #7
  %20 = tail call { <4 x float>, i8 } @air.read_texture_2d.v4f32(ptr addrspace(1) readonly captures(none) %10, ptr addrspace(2) %8, <2 x i32> %19, <2 x i32> zeroinitializer, i32 0, i32 0) #10
  %21 = extractvalue { <4 x float>, i8 } %20, 0
  %add18 = fadd reassoc nsz arcp contract afn <4 x float> %add, %21
  %add.i = add nuw nsw i32 %_ui.080, 1
  %exitcond.not = icmp eq i32 %add.i, 3
  br i1 %exitcond.not, label %while.end, label %while.body, !llvm.loop !56

while.end:                                        ; preds = %while.body
  %22 = shufflevector <4 x float> %add18, <4 x float> poison, <3 x i32> <i32 0, i32 1, i32 2>
  %div = fmul reassoc nsz arcp contract afn <3 x float> %22, splat (float 0x3FC5555560000000)
  %_uk = getelementptr inbounds %struct.ANGLE_UserUniforms, ptr addrspace(2) %ANGLE_userUniforms, i64 0, i32 0
  %23 = load float, ptr addrspace(2) %_uk, align 4, !tbaa !58
  %splat.splatinsert = insertelement <3 x float> poison, float %23, i64 0
  %splat.splat = shufflevector <3 x float> %splat.splatinsert, <3 x float> poison, <3 x i32> zeroinitializer
  %mul22 = fmul reassoc nsz arcp contract afn <3 x float> %div, %splat.splat
  %24 = shufflevector <3 x float> %mul22, <3 x float> poison, <4 x i32> <i32 0, i32 1, i32 2, i32 poison>
  %vecinit3.i7879 = insertelement <4 x float> %24, float 1.000000e+00, i64 3
  store <4 x float> %vecinit3.i7879, ptr %_uo, align 16, !tbaa !35
  ret void
}

; Function Attrs: mustprogress nofree nounwind willreturn memory(argmem: read)
declare { <4 x float>, i8 } @air.read_texture_2d.v4f32(ptr addrspace(1) readonly captures(none), ptr addrspace(2), <2 x i32>, <2 x i32>, i32, i32) local_unnamed_addr #4

; Function Attrs: mustprogress nofree nosync nounwind willreturn memory(none)
declare <2 x i32> @air.clamp.s.v2i32(<2 x i32>, <2 x i32>, <2 x i32>) local_unnamed_addr #1

; Function Attrs: mustprogress nofree nosync nounwind willreturn memory(none)
declare <2 x i32> @air.convert.s.v2i32.f.v2f32(<2 x float>) local_unnamed_addr #1

; Function Attrs: mustprogress nofree nosync nounwind willreturn memory(none)
declare <2 x float> @air.fast_clamp.v2f32(<2 x float>, <2 x float>, <2 x float>) local_unnamed_addr #1

; Function Attrs: mustprogress nofree nosync nounwind willreturn memory(none)
declare <2 x float> @air.convert.f.v2f32.s.v2i32(<2 x i32>) local_unnamed_addr #1

; Function Attrs: mustprogress nofree nounwind willreturn memory(argmem: read)
declare i32 @air.get_height_texture_2d(ptr addrspace(1) readonly captures(none), i32) local_unnamed_addr #4

; Function Attrs: mustprogress nofree nounwind willreturn memory(argmem: read)
declare i32 @air.get_width_texture_2d(ptr addrspace(1) readonly captures(none), i32) local_unnamed_addr #4

; Function Attrs: mustprogress nofree nounwind willreturn memory(inaccessiblemem: read)
declare ptr addrspace(2) @air.get_read_sampler() local_unnamed_addr #5

; Function Attrs: nocallback nofree nosync nounwind willreturn memory(argmem: readwrite)
declare void @llvm.lifetime.end.p0(i64 immarg, ptr captures(none)) #6

; Function Attrs: nocallback nofree nosync nounwind willreturn memory(argmem: readwrite)
declare void @llvm.lifetime.start.p0(i64 immarg, ptr captures(none)) #6

attributes #0 = { mustprogress nofree nosync nounwind willreturn "approx-func-fp-math"="true" "frame-pointer"="all" "min-legal-vector-width"="0" "no-builtins" "no-signed-zeros-fp-math"="true" "no-trapping-math"="true" "stack-protector-buffer-size"="8" "unsafe-fp-math"="true" }
attributes #1 = { mustprogress nofree nosync nounwind willreturn memory(none) }
attributes #2 = { convergent mustprogress nofree nounwind "approx-func-fp-math"="true" "frame-pointer"="all" "min-legal-vector-width"="128" "no-builtins" "no-signed-zeros-fp-math"="true" "no-trapping-math"="true" "stack-protector-buffer-size"="8" "unsafe-fp-math"="true" }
attributes #3 = { mustprogress nofree nounwind "approx-func-fp-math"="true" "frame-pointer"="all" "min-legal-vector-width"="128" "no-builtins" "no-signed-zeros-fp-math"="true" "no-trapping-math"="true" "stack-protector-buffer-size"="8" "unsafe-fp-math"="true" }
attributes #4 = { mustprogress nofree nounwind willreturn memory(argmem: read) }
attributes #5 = { mustprogress nofree nounwind willreturn memory(inaccessiblemem: read) }
attributes #6 = { nocallback nofree nosync nounwind willreturn memory(argmem: readwrite) }
attributes #7 = { nounwind willreturn memory(none) }
attributes #8 = { nounwind }
attributes #9 = { nobuiltin "no-builtins" }
attributes #10 = { nounwind willreturn memory(argmem: read) }
attributes #11 = { nounwind willreturn memory(inaccessiblemem: read) }

!llvm.module.flags = !{!0, !1, !2, !3, !4, !5, !6, !7}
!llvm.ident = !{!8}
!air.version = !{!9}
!air.language_version = !{!10}
!air.compile_options = !{!11, !12, !13}
!air.fragment = !{!14}
!air.function_constants = !{!28, !29}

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
!30 = !{!31, !31, i64 0}
!31 = !{!"bool", !32, i64 0}
!32 = !{!"omnipotent char", !33, i64 0}
!33 = !{!"Simple C++ TBAA"}
!34 = !{i8 0, i8 2}
!35 = !{!32, !32, i64 0}
!36 = !{!37, !38, i64 0}
!37 = !{!"_ZTS16ANGLE_TextureEnvIN5metal9texture2dIfLNS0_6accessE0ELNS0_16memory_coherenceE0EvEEE", !38, i64 0, !38, i64 8}
!38 = !{!"any pointer", !32, i64 0}
!39 = !{!37, !38, i64 8}
!40 = !{!41, !42, i64 16}
!41 = !{!"_ZTS17ANGLE_FragmentOut", !32, i64 0, !42, i64 16}
!42 = !{!"int", !32, i64 0}
!43 = !{!44, !42, i64 52}
!44 = !{!"_ZTS17ANGLEUniformBlock", !32, i64 0, !42, i64 8, !42, i64 12, !42, i64 16, !42, i64 20, !32, i64 24, !32, i64 32, !42, i64 48, !42, i64 52, !32, i64 56}
!45 = !{!46}
!46 = distinct !{!46, !47, !"air-alias-scope-arg(2)"}
!47 = distinct !{!47, !"air-alias-scopes(main0)"}
!48 = !{!49, !50, !51}
!49 = distinct !{!49, !47, !"air-alias-scope-arg(1)"}
!50 = distinct !{!50, !47, !"air-alias-scope-textures"}
!51 = distinct !{!51, !47, !"air-alias-scope-samplers"}
!52 = !{!44, !42, i64 16}
!53 = !{!54, !55, i64 0}
!54 = !{!"_ZTSN5metal9texture2dIfLNS_6accessE0ELNS_16memory_coherenceE0EvEE", !55, i64 0}
!55 = !{!"__metal_texture_2d_t", !32, i64 0}
!56 = distinct !{!56, !57}
!57 = !{!"llvm.loop.mustprogress"}
!58 = !{!59, !60, i64 0}
!59 = !{!"_ZTS18ANGLE_UserUniforms", !60, i64 0}
!60 = !{!"float", !32, i64 0}
