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
%struct.ANGLE_UserUniforms = type { float }
%"struct.metal::sampler" = type { ptr addrspace(2) }
%"struct.metal::texture2d" = type { ptr addrspace(1) }

@__metal_implicit_fc_pred_0 = internal addrspace(2) global i8 0, align 1
@llvm.global_ctors = appending global [1 x { i32, ptr, ptr }] [{ i32, ptr, ptr } { i32 65535, ptr @_GLOBAL__sub_I_program_source, ptr null }]
@_ZL26ANGLEWriteHelperSampleMask = internal unnamed_addr addrspace(2) global i8 undef, align 1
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
  store i8 %2, ptr addrspace(2) @_ZL26ANGLEWriteHelperSampleMask, align 1, !tbaa !31
  %tobool.i = icmp ne i8 %0, 0
  %tobool1.i = icmp ne i8 %2, 0
  %3 = select i1 %tobool.i, i1 true, i1 %tobool1.i
  %frombool.i = zext i1 %3 to i8
  %4 = tail call i8 @air.normalize_function_constant_predicate.i8(i8 %frombool.i) #5
  store i8 %4, ptr addrspace(2) @__metal_implicit_fc_pred_0, align 1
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
  store <2 x float> %ANGLE_fragmentIn.0, ptr %_uv, align 8, !tbaa !36
  %0 = bitcast ptr %ANGLE_textureEnvs to ptr
  call void @llvm.lifetime.start.p0(i64 64, ptr nonnull %0) #6
  %1 = bitcast ptr %ANGLE_textureEnvs to ptr
  store ptr %ANGLE__1_t_texture, ptr %1, align 8, !tbaa !37
  %sampler = getelementptr inbounds %struct.ANGLE_TextureEnvs, ptr %ANGLE_textureEnvs, i64 0, i32 0, i32 0, i64 0, i32 1
  %2 = bitcast ptr %sampler to ptr
  store ptr %ANGLE__2_t_sampler, ptr %2, align 8, !tbaa !40
  %arrayidx.i155 = getelementptr inbounds [4 x ptr addrspace(1)], ptr %ANGLE__1_t_texture, i64 0, i64 1
  %texture14 = getelementptr inbounds %struct.ANGLE_TextureEnvs, ptr %ANGLE_textureEnvs, i64 0, i32 0, i32 0, i64 1, i32 0
  %3 = bitcast ptr %texture14 to ptr
  store ptr %arrayidx.i155, ptr %3, align 8, !tbaa !37
  %arrayidx.i163 = getelementptr inbounds [4 x ptr addrspace(2)], ptr %ANGLE__2_t_sampler, i64 0, i64 1
  %sampler19 = getelementptr inbounds %struct.ANGLE_TextureEnvs, ptr %ANGLE_textureEnvs, i64 0, i32 0, i32 0, i64 1, i32 1
  %4 = bitcast ptr %sampler19 to ptr
  store ptr %arrayidx.i163, ptr %4, align 8, !tbaa !40
  %arrayidx.i153 = getelementptr inbounds [4 x ptr addrspace(1)], ptr %ANGLE__1_t_texture, i64 0, i64 2
  %texture24 = getelementptr inbounds %struct.ANGLE_TextureEnvs, ptr %ANGLE_textureEnvs, i64 0, i32 0, i32 0, i64 2, i32 0
  %5 = bitcast ptr %texture24 to ptr
  store ptr %arrayidx.i153, ptr %5, align 8, !tbaa !37
  %arrayidx.i161 = getelementptr inbounds [4 x ptr addrspace(2)], ptr %ANGLE__2_t_sampler, i64 0, i64 2
  %sampler29 = getelementptr inbounds %struct.ANGLE_TextureEnvs, ptr %ANGLE_textureEnvs, i64 0, i32 0, i32 0, i64 2, i32 1
  %6 = bitcast ptr %sampler29 to ptr
  store ptr %arrayidx.i161, ptr %6, align 8, !tbaa !40
  %arrayidx.i151 = getelementptr inbounds [4 x ptr addrspace(1)], ptr %ANGLE__1_t_texture, i64 0, i64 3
  %texture34 = getelementptr inbounds %struct.ANGLE_TextureEnvs, ptr %ANGLE_textureEnvs, i64 0, i32 0, i32 0, i64 3, i32 0
  %7 = bitcast ptr %texture34 to ptr
  store ptr %arrayidx.i151, ptr %7, align 8, !tbaa !37
  %arrayidx.i159 = getelementptr inbounds [4 x ptr addrspace(2)], ptr %ANGLE__2_t_sampler, i64 0, i64 3
  %sampler39 = getelementptr inbounds %struct.ANGLE_TextureEnvs, ptr %ANGLE_textureEnvs, i64 0, i32 0, i32 0, i64 3, i32 1
  %8 = bitcast ptr %sampler39 to ptr
  store ptr %arrayidx.i159, ptr %8, align 8, !tbaa !40
  %9 = load i8, ptr addrspace(2) @_ZL26ANGLEWriteHelperSampleMask, align 1, !tbaa !31, !range !35
  %tobool.not = icmp eq i8 %9, 0
  br i1 %tobool.not, label %if.end, label %if.then

if.then:                                          ; preds = %entry
  %ANGLE_metal_SampleMask = getelementptr inbounds %struct.ANGLE_FragmentOut, ptr %retval, i64 0, i32 1
  store i32 -1, ptr %ANGLE_metal_SampleMask, align 16, !tbaa !41
  br label %if.end

if.end:                                           ; preds = %if.then, %entry
  call fastcc void @_Z13ANGLE__0_mainR17ANGLE_FragmentOutR16ANGLE_FragmentInRU11MTLconstantK18ANGLE_UserUniformsR17ANGLE_TextureEnvs(ptr noundef nonnull align 16 dereferenceable(32) %retval, ptr noundef nonnull align 8 dereferenceable(8) %ANGLE_fragmentIn, ptr addrspace(2) noundef align 4 dereferenceable(4) %ANGLE_userUniforms, ptr noundef nonnull align 8 dereferenceable(64) %ANGLE_textureEnvs) #7
  %10 = load i8, ptr addrspace(2) @_ZL26ANGLEMultisampledRendering, align 1, !tbaa !31, !range !35
  %tobool54.not = icmp eq i8 %10, 0
  br i1 %tobool54.not, label %if.end.if.end100_crit_edge, label %if.then55

if.end.if.end100_crit_edge:                       ; preds = %if.end
  %ANGLE_metal_SampleMask102.phi.trans.insert = getelementptr inbounds %struct.ANGLE_FragmentOut, ptr %retval, i64 0, i32 1
  %.pre = load i32, ptr %ANGLE_metal_SampleMask102.phi.trans.insert, align 16, !tbaa !41
  br label %if.end100

if.then55:                                        ; preds = %if.end
  %ANGLE_coverageMask = getelementptr inbounds %struct.ANGLEUniformBlock, ptr addrspace(2) %ANGLE_angleUniforms, i64 0, i32 8
  %11 = load i32, ptr addrspace(2) %ANGLE_coverageMask, align 4, !tbaa !44, !alias.scope !46, !noalias !49
  %ANGLE_metal_SampleMask56 = getelementptr inbounds %struct.ANGLE_FragmentOut, ptr %retval, i64 0, i32 1
  %12 = load i8, ptr addrspace(2) @_ZL27ANGLEEmulateAlphaToCoverage, align 1, !tbaa !31, !range !35
  %tobool57.not = icmp eq i8 %12, 0
  br i1 %tobool57.not, label %if.end100, label %if.then58

if.then58:                                        ; preds = %if.then55
  %ANGLE_misc = getelementptr inbounds %struct.ANGLEUniformBlock, ptr addrspace(2) %ANGLE_angleUniforms, i64 0, i32 3
  %13 = load i32, ptr addrspace(2) %ANGLE_misc, align 16, !tbaa !53, !alias.scope !46, !noalias !49
  %14 = and i32 %13, 2097152
  %tobool61.not = icmp eq i32 %14, 0
  br i1 %tobool61.not, label %if.end100, label %if.then63

if.then63:                                        ; preds = %if.then58
  %15 = extractelement <4 x float> %gl_FragCoord, i64 0
  %16 = call i32 @air.convert.s.i32.f.f32(float %15) #5
  %17 = extractelement <4 x float> %gl_FragCoord, i64 1
  %18 = call i32 @air.convert.s.i32.f.f32(float %17) #5
  %shl.i177 = shl i32 %16, 1
  %and67 = and i32 %18, 1
  %sub.i181 = sub i32 %shl.i177, %and67
  %and69 = and i32 %sub.i181, 3
  %gl_FragColor = getelementptr inbounds %struct.ANGLE_FragmentOut, ptr %retval, i64 0, i32 0
  %19 = load <4 x float>, ptr %gl_FragColor, align 16
  %20 = extractelement <4 x float> %19, i64 3
  %21 = call reassoc nsz arcp contract afn float @air.fast_saturate.f32(float %20) #5
  %mul71 = fmul reassoc nsz arcp contract afn float %21, 5.100000e+02
  %22 = call reassoc nsz arcp contract afn float @air.fast_clamp.f32(float %mul71, float 0xC1E0000000000000, float 0x41E0000000000000) #5
  %23 = call i32 @air.convert.s.i32.f.f32(float %22) #5
  %24 = call i32 @air.get_num_samples.i32(i32 0) #5
  switch i32 %24, label %sw.epilog [
    i32 2, label %sw.bb
    i32 4, label %sw.bb80
    i32 8, label %sw.bb87
  ]

sw.bb:                                            ; preds = %if.then63
  %shl.i175.neg = mul nsw i32 %and69, -64
  %add.i184 = add i32 %23, 225
  %sub.i180 = add i32 %add.i184, %shl.i175.neg
  %shr.i193 = ashr i32 %sub.i180, 8
  %mul.i = mul nsw i32 %shr.i193, 3
  %shr.i191 = ashr i32 %mul.i, 1
  br label %sw.epilog

sw.bb80:                                          ; preds = %if.then63
  %shl.i173.neg = mul nsw i32 %and69, -32
  %add.i183 = add i32 %23, 113
  %sub.i179 = add i32 %add.i183, %shl.i173.neg
  %25 = lshr i32 %sub.i179, 5
  %and.i = and i32 %25, 28
  %shr.i187 = lshr i32 1030416, %and.i
  %cmp.i = icmp ult i32 %sub.i179, 1024
  %26 = select i1 %cmp.i, i32 %shr.i187, i32 0
  br label %sw.epilog

sw.bb87:                                          ; preds = %if.then63
  %shl.i.neg = mul nsw i32 %and69, -16
  %add.i = add i32 %23, 57
  %sub.i = add i32 %add.i, %shl.i.neg
  %27 = lshr i32 %sub.i, 6
  %and.i195 = and i32 %27, 31
  %shl.i196 = shl nsw i32 -1, %and.i195
  %cmp.i197 = icmp ult i32 %sub.i, 2048
  %shl.i196.op = xor i32 %shl.i196, -1
  %neg = select i1 %cmp.i197, i32 %shl.i196.op, i32 -1
  br label %sw.epilog

sw.epilog:                                        ; preds = %sw.bb87, %sw.bb80, %sw.bb, %if.then63
  %ANGLE_sbd2.0 = phi i32 [ %23, %if.then63 ], [ %neg, %sw.bb87 ], [ %26, %sw.bb80 ], [ %shr.i191, %sw.bb ]
  %and94 = and i32 %ANGLE_sbd2.0, %11
  store i32 %and94, ptr %ANGLE_metal_SampleMask56, align 16, !tbaa !41
  br label %if.end100

if.end100:                                        ; preds = %sw.epilog, %if.then58, %if.then55, %if.end.if.end100_crit_edge
  %28 = phi i32 [ %.pre, %if.end.if.end100_crit_edge ], [ %and94, %sw.epilog ], [ %11, %if.then58 ], [ %11, %if.then55 ]
  call void @llvm.lifetime.end.p0(i64 64, ptr nonnull %0) #6
  %gl_FragColor101 = getelementptr inbounds %struct.ANGLE_FragmentOut, ptr %retval, i64 0, i32 0
  %29 = load <4 x float>, ptr %gl_FragColor101, align 16, !tbaa !36
  %30 = insertvalue <{ <4 x float>, i32 }> undef, <4 x float> %29, 0
  %31 = insertvalue <{ <4 x float>, i32 }> %30, i32 %28, 1
  ret <{ <4 x float>, i32 }> %31
}

; Function Attrs: mustprogress nofree nosync nounwind willreturn memory(none)
declare i32 @air.get_num_samples.i32(i32) local_unnamed_addr #1

; Function Attrs: mustprogress nofree nosync nounwind willreturn memory(none)
declare i32 @air.convert.s.i32.f.f32(float) local_unnamed_addr #1

; Function Attrs: mustprogress nofree nosync nounwind willreturn memory(none)
declare float @air.fast_clamp.f32(float, float, float) local_unnamed_addr #1

; Function Attrs: mustprogress nofree nosync nounwind willreturn memory(none)
declare float @air.fast_saturate.f32(float) local_unnamed_addr #1

; Function Attrs: convergent mustprogress nofree nounwind
define internal fastcc void @_Z13ANGLE__0_mainR17ANGLE_FragmentOutR16ANGLE_FragmentInRU11MTLconstantK18ANGLE_UserUniformsR17ANGLE_TextureEnvs(ptr noundef nonnull writeonly align 16 captures(none) dereferenceable(32) %ANGLE_fragmentOut, ptr noundef nonnull readonly align 8 captures(none) dereferenceable(8) %ANGLE_fragmentIn, ptr addrspace(2) noundef readonly align 4 captures(none) dereferenceable(4) %ANGLE_userUniforms, ptr noundef nonnull readonly align 8 captures(none) dereferenceable(64) %ANGLE_textureEnvs) unnamed_addr #2 {
entry:
  %gl_FragColor = getelementptr inbounds %struct.ANGLE_FragmentOut, ptr %ANGLE_fragmentOut, i64 0, i32 0
  store <4 x float> zeroinitializer, ptr %gl_FragColor, align 16, !tbaa !36
  %_uk = getelementptr inbounds %struct.ANGLE_UserUniforms, ptr addrspace(2) %ANGLE_userUniforms, i64 0, i32 0
  %0 = load float, ptr addrspace(2) %_uk, align 4, !tbaa !54
  %sub = fadd reassoc nsz arcp contract afn float %0, -1.000000e+00
  %_uv = getelementptr inbounds %struct.ANGLE_FragmentIn, ptr %ANGLE_fragmentIn, i64 0, i32 0
  %1 = load <2 x float>, ptr %_uv, align 8, !tbaa !36
  %texture.i.i = getelementptr inbounds %struct.ANGLE_TextureEnvs, ptr %ANGLE_textureEnvs, i64 0, i32 0, i32 0, i64 3, i32 0
  %2 = load ptr, ptr %texture.i.i, align 8
  %sampler.i.i = getelementptr inbounds %struct.ANGLE_TextureEnvs, ptr %ANGLE_textureEnvs, i64 0, i32 0, i32 0, i64 3, i32 1
  %3 = load ptr, ptr %sampler.i.i, align 8
  %agg.tmp.sroa.0.0..sroa_idx.i.i = getelementptr inbounds %"struct.metal::sampler", ptr %3, i64 0, i32 0
  %t.i60.i = getelementptr inbounds %"struct.metal::texture2d", ptr %2, i64 0, i32 0
  %texture.i43.i = getelementptr inbounds %struct.ANGLE_TextureEnvs, ptr %ANGLE_textureEnvs, i64 0, i32 0, i32 0, i64 2, i32 0
  %4 = load ptr, ptr %texture.i43.i, align 8
  %sampler.i44.i = getelementptr inbounds %struct.ANGLE_TextureEnvs, ptr %ANGLE_textureEnvs, i64 0, i32 0, i32 0, i64 2, i32 1
  %5 = load ptr, ptr %sampler.i44.i, align 8
  %agg.tmp.sroa.0.0..sroa_idx.i45.i = getelementptr inbounds %"struct.metal::sampler", ptr %5, i64 0, i32 0
  %t.i59.i = getelementptr inbounds %"struct.metal::texture2d", ptr %4, i64 0, i32 0
  %texture.i48.i = getelementptr inbounds %struct.ANGLE_TextureEnvs, ptr %ANGLE_textureEnvs, i64 0, i32 0, i32 0, i64 1, i32 0
  %6 = load ptr, ptr %texture.i48.i, align 8
  %sampler.i49.i = getelementptr inbounds %struct.ANGLE_TextureEnvs, ptr %ANGLE_textureEnvs, i64 0, i32 0, i32 0, i64 1, i32 1
  %7 = load ptr, ptr %sampler.i49.i, align 8
  %agg.tmp.sroa.0.0..sroa_idx.i50.i = getelementptr inbounds %"struct.metal::sampler", ptr %7, i64 0, i32 0
  %t.i58.i = getelementptr inbounds %"struct.metal::texture2d", ptr %6, i64 0, i32 0
  %texture.i53.i = getelementptr inbounds %struct.ANGLE_TextureEnvs, ptr %ANGLE_textureEnvs, i64 0, i32 0, i32 0, i64 0, i32 0
  %8 = load ptr, ptr %texture.i53.i, align 8
  %sampler.i54.i = getelementptr inbounds %struct.ANGLE_TextureEnvs, ptr %ANGLE_textureEnvs, i64 0, i32 0, i32 0, i64 0, i32 1
  %9 = load ptr, ptr %sampler.i54.i, align 8
  %agg.tmp.sroa.0.0..sroa_idx.i55.i = getelementptr inbounds %"struct.metal::sampler", ptr %9, i64 0, i32 0
  %t.i.i = getelementptr inbounds %"struct.metal::texture2d", ptr %8, i64 0, i32 0
  br label %while.body

while.body:                                       ; preds = %_Z3_usR17ANGLE_TextureEnvsfDv2_fDv3_f.exit, %entry
  %_ua.064 = phi <4 x float> [ zeroinitializer, %entry ], [ %add1, %_Z3_usR17ANGLE_TextureEnvsfDv2_fDv3_f.exit ]
  %_uj.063 = phi i32 [ 0, %entry ], [ %add.i, %_Z3_usR17ANGLE_TextureEnvsfDv2_fDv3_f.exit ]
  %10 = tail call reassoc nsz arcp contract afn float @air.convert.f.f32.s.i32(i32 %_uj.063) #5
  %add = fadd reassoc nsz arcp contract afn float %sub, %10
  %cmp.i = fcmp reassoc nsz arcp contract afn olt float %add, 0.000000e+00
  br i1 %cmp.i, label %_Z3_usR17ANGLE_TextureEnvsfDv2_fDv3_f.exit, label %if.end.i

if.end.i:                                         ; preds = %while.body
  %cmp1.i = fcmp reassoc nsz arcp contract afn olt float %add, 5.000000e-01
  br i1 %cmp1.i, label %if.then4.i, label %if.else6.i

if.then4.i:                                       ; preds = %if.end.i
  %agg.tmp.sroa.0.0.copyload.i56.i = load ptr addrspace(2), ptr %agg.tmp.sroa.0.0..sroa_idx.i55.i, align 8, !tbaa.struct !57
  %11 = load ptr addrspace(1), ptr %t.i.i, align 8, !tbaa !60
  %12 = tail call { <4 x float>, i8 } @air.sample_texture_2d.v4f32(ptr addrspace(1) readonly captures(none) %11, ptr addrspace(2) readonly captures(none) %agg.tmp.sroa.0.0.copyload.i56.i, <2 x float> %1, i1 true, <2 x i32> zeroinitializer, i1 false, float 0.000000e+00, float 0.000000e+00, i32 0) #8
  br label %if.end28.i

if.else6.i:                                       ; preds = %if.end.i
  %cmp7.i = fcmp reassoc nsz arcp contract afn olt float %add, 1.500000e+00
  br i1 %cmp7.i, label %if.then10.i, label %if.else14.i

if.then10.i:                                      ; preds = %if.else6.i
  %agg.tmp.sroa.0.0.copyload.i51.i = load ptr addrspace(2), ptr %agg.tmp.sroa.0.0..sroa_idx.i50.i, align 8, !tbaa.struct !57
  %13 = load ptr addrspace(1), ptr %t.i58.i, align 8, !tbaa !60
  %14 = tail call { <4 x float>, i8 } @air.sample_texture_2d.v4f32(ptr addrspace(1) readonly captures(none) %13, ptr addrspace(2) readonly captures(none) %agg.tmp.sroa.0.0.copyload.i51.i, <2 x float> %1, i1 true, <2 x i32> zeroinitializer, i1 false, float 0.000000e+00, float 0.000000e+00, i32 0) #8
  br label %if.end28.i

if.else14.i:                                      ; preds = %if.else6.i
  %cmp15.i = fcmp reassoc nsz arcp contract afn olt float %add, 2.500000e+00
  br i1 %cmp15.i, label %if.then18.i, label %if.else22.i

if.then18.i:                                      ; preds = %if.else14.i
  %agg.tmp.sroa.0.0.copyload.i46.i = load ptr addrspace(2), ptr %agg.tmp.sroa.0.0..sroa_idx.i45.i, align 8, !tbaa.struct !57
  %15 = load ptr addrspace(1), ptr %t.i59.i, align 8, !tbaa !60
  %16 = tail call { <4 x float>, i8 } @air.sample_texture_2d.v4f32(ptr addrspace(1) readonly captures(none) %15, ptr addrspace(2) readonly captures(none) %agg.tmp.sroa.0.0.copyload.i46.i, <2 x float> %1, i1 true, <2 x i32> zeroinitializer, i1 false, float 0.000000e+00, float 0.000000e+00, i32 0) #8
  br label %if.end28.i

if.else22.i:                                      ; preds = %if.else14.i
  %agg.tmp.sroa.0.0.copyload.i.i = load ptr addrspace(2), ptr %agg.tmp.sroa.0.0..sroa_idx.i.i, align 8, !tbaa.struct !57
  %17 = load ptr addrspace(1), ptr %t.i60.i, align 8, !tbaa !60
  %18 = tail call { <4 x float>, i8 } @air.sample_texture_2d.v4f32(ptr addrspace(1) readonly captures(none) %17, ptr addrspace(2) readonly captures(none) %agg.tmp.sroa.0.0.copyload.i.i, <2 x float> %1, i1 true, <2 x i32> zeroinitializer, i1 false, float 0.000000e+00, float 0.000000e+00, i32 0) #8
  br label %if.end28.i

if.end28.i:                                       ; preds = %if.else22.i, %if.then18.i, %if.then10.i, %if.then4.i
  %.pn68.i = phi { <4 x float>, i8 } [ %12, %if.then4.i ], [ %14, %if.then10.i ], [ %16, %if.then18.i ], [ %18, %if.else22.i ]
  %_uc.2.i = extractvalue { <4 x float>, i8 } %.pn68.i, 0
  br label %_Z3_usR17ANGLE_TextureEnvsfDv2_fDv3_f.exit

_Z3_usR17ANGLE_TextureEnvsfDv2_fDv3_f.exit:       ; preds = %if.end28.i, %while.body
  %retval.0.i = phi <4 x float> [ %_uc.2.i, %if.end28.i ], [ splat (float 1.000000e+00), %while.body ]
  %add1 = fadd reassoc nsz arcp contract afn <4 x float> %retval.0.i, %_ua.064
  %add.i = add nuw nsw i32 %_uj.063, 1
  %exitcond.not = icmp eq i32 %add.i, 3
  br i1 %exitcond.not, label %while.end, label %while.body, !llvm.loop !63

while.end:                                        ; preds = %_Z3_usR17ANGLE_TextureEnvsfDv2_fDv3_f.exit
  %sub7 = fadd reassoc nsz arcp contract afn float %0, -9.000000e+00
  %cmp.i26 = fcmp reassoc nsz arcp contract afn olt float %sub7, 0.000000e+00
  br i1 %cmp.i26, label %_Z3_usR17ANGLE_TextureEnvsfDv2_fDv3_f.exit61, label %if.end.i28

if.end.i28:                                       ; preds = %while.end
  %cmp1.i27 = fcmp reassoc nsz arcp contract afn olt float %sub7, 5.000000e-01
  br i1 %cmp1.i27, label %if.then4.i34, label %if.else6.i36

if.then4.i34:                                     ; preds = %if.end.i28
  %agg.tmp.sroa.0.0.copyload.i56.i32 = load ptr addrspace(2), ptr %agg.tmp.sroa.0.0..sroa_idx.i55.i, align 8, !tbaa.struct !57
  %19 = load ptr addrspace(1), ptr %t.i.i, align 8, !tbaa !60
  %20 = tail call { <4 x float>, i8 } @air.sample_texture_2d.v4f32(ptr addrspace(1) readonly captures(none) %19, ptr addrspace(2) readonly captures(none) %agg.tmp.sroa.0.0.copyload.i56.i32, <2 x float> %1, i1 true, <2 x i32> zeroinitializer, i1 false, float 0.000000e+00, float 0.000000e+00, i32 0) #8
  br label %if.end28.i59

if.else6.i36:                                     ; preds = %if.end.i28
  %cmp7.i35 = fcmp reassoc nsz arcp contract afn olt float %sub7, 1.500000e+00
  br i1 %cmp7.i35, label %if.then10.i42, label %if.else14.i44

if.then10.i42:                                    ; preds = %if.else6.i36
  %agg.tmp.sroa.0.0.copyload.i51.i40 = load ptr addrspace(2), ptr %agg.tmp.sroa.0.0..sroa_idx.i50.i, align 8, !tbaa.struct !57
  %21 = load ptr addrspace(1), ptr %t.i58.i, align 8, !tbaa !60
  %22 = tail call { <4 x float>, i8 } @air.sample_texture_2d.v4f32(ptr addrspace(1) readonly captures(none) %21, ptr addrspace(2) readonly captures(none) %agg.tmp.sroa.0.0.copyload.i51.i40, <2 x float> %1, i1 true, <2 x i32> zeroinitializer, i1 false, float 0.000000e+00, float 0.000000e+00, i32 0) #8
  br label %if.end28.i59

if.else14.i44:                                    ; preds = %if.else6.i36
  %cmp15.i43 = fcmp reassoc nsz arcp contract afn olt float %sub7, 2.500000e+00
  br i1 %cmp15.i43, label %if.then18.i50, label %if.else22.i56

if.then18.i50:                                    ; preds = %if.else14.i44
  %agg.tmp.sroa.0.0.copyload.i46.i48 = load ptr addrspace(2), ptr %agg.tmp.sroa.0.0..sroa_idx.i45.i, align 8, !tbaa.struct !57
  %23 = load ptr addrspace(1), ptr %t.i59.i, align 8, !tbaa !60
  %24 = tail call { <4 x float>, i8 } @air.sample_texture_2d.v4f32(ptr addrspace(1) readonly captures(none) %23, ptr addrspace(2) readonly captures(none) %agg.tmp.sroa.0.0.copyload.i46.i48, <2 x float> %1, i1 true, <2 x i32> zeroinitializer, i1 false, float 0.000000e+00, float 0.000000e+00, i32 0) #8
  br label %if.end28.i59

if.else22.i56:                                    ; preds = %if.else14.i44
  %agg.tmp.sroa.0.0.copyload.i.i54 = load ptr addrspace(2), ptr %agg.tmp.sroa.0.0..sroa_idx.i.i, align 8, !tbaa.struct !57
  %25 = load ptr addrspace(1), ptr %t.i60.i, align 8, !tbaa !60
  %26 = tail call { <4 x float>, i8 } @air.sample_texture_2d.v4f32(ptr addrspace(1) readonly captures(none) %25, ptr addrspace(2) readonly captures(none) %agg.tmp.sroa.0.0.copyload.i.i54, <2 x float> %1, i1 true, <2 x i32> zeroinitializer, i1 false, float 0.000000e+00, float 0.000000e+00, i32 0) #8
  br label %if.end28.i59

if.end28.i59:                                     ; preds = %if.else22.i56, %if.then18.i50, %if.then10.i42, %if.then4.i34
  %.pn68.i57 = phi { <4 x float>, i8 } [ %20, %if.then4.i34 ], [ %22, %if.then10.i42 ], [ %24, %if.then18.i50 ], [ %26, %if.else22.i56 ]
  %_uc.2.i58 = extractvalue { <4 x float>, i8 } %.pn68.i57, 0
  br label %_Z3_usR17ANGLE_TextureEnvsfDv2_fDv3_f.exit61

_Z3_usR17ANGLE_TextureEnvsfDv2_fDv3_f.exit61:     ; preds = %if.end28.i59, %while.end
  %retval.0.i60 = phi <4 x float> [ %_uc.2.i58, %if.end28.i59 ], [ splat (float 1.000000e+00), %while.end ]
  %27 = shufflevector <4 x float> %add1, <4 x float> poison, <3 x i32> <i32 0, i32 1, i32 2>
  %div = fmul reassoc nsz arcp contract afn <3 x float> %27, splat (float 0x3FD5555560000000)
  %28 = shufflevector <3 x float> %div, <3 x float> poison, <4 x i32> <i32 0, i32 1, i32 2, i32 poison>
  %vecinit3.i62 = insertelement <4 x float> %28, float 1.000000e+00, i64 3
  %mul = fmul reassoc nsz arcp contract afn <4 x float> %retval.0.i60, %vecinit3.i62
  store <4 x float> %mul, ptr %gl_FragColor, align 16, !tbaa !36
  ret void
}

; Function Attrs: convergent mustprogress nofree nounwind willreturn memory(argmem: read)
declare { <4 x float>, i8 } @air.sample_texture_2d.v4f32(ptr addrspace(1) readonly captures(none), ptr addrspace(2) readonly captures(none), <2 x float>, i1, <2 x i32>, i1, float, float, i32) local_unnamed_addr #3

; Function Attrs: mustprogress nofree nosync nounwind willreturn memory(none)
declare float @air.convert.f.f32.s.i32(i32) local_unnamed_addr #1

; Function Attrs: nocallback nofree nosync nounwind willreturn memory(argmem: readwrite)
declare void @llvm.lifetime.end.p0(i64 immarg, ptr captures(none)) #4

; Function Attrs: nocallback nofree nosync nounwind willreturn memory(argmem: readwrite)
declare void @llvm.lifetime.start.p0(i64 immarg, ptr captures(none)) #4

attributes #0 = { mustprogress nofree nosync nounwind willreturn "approx-func-fp-math"="true" "frame-pointer"="all" "min-legal-vector-width"="0" "no-builtins" "no-signed-zeros-fp-math"="true" "no-trapping-math"="true" "stack-protector-buffer-size"="8" "unsafe-fp-math"="true" }
attributes #1 = { mustprogress nofree nosync nounwind willreturn memory(none) }
attributes #2 = { convergent mustprogress nofree nounwind "approx-func-fp-math"="true" "frame-pointer"="all" "min-legal-vector-width"="128" "no-builtins" "no-signed-zeros-fp-math"="true" "no-trapping-math"="true" "stack-protector-buffer-size"="8" "unsafe-fp-math"="true" }
attributes #3 = { convergent mustprogress nofree nounwind willreturn memory(argmem: read) }
attributes #4 = { nocallback nofree nosync nounwind willreturn memory(argmem: readwrite) }
attributes #5 = { nounwind willreturn memory(none) }
attributes #6 = { nounwind }
attributes #7 = { convergent nobuiltin "no-builtins" }
attributes #8 = { convergent nounwind willreturn memory(argmem: read) }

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
!16 = !{!"air.render_target", i32 0, i32 0, !"air.arg_type_name", !"float4", !"air.arg_name", !"gl_FragColor"}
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
!36 = !{!33, !33, i64 0}
!37 = !{!38, !39, i64 0}
!38 = !{!"_ZTS16ANGLE_TextureEnvIN5metal9texture2dIfLNS0_6accessE0ELNS0_16memory_coherenceE0EvEEE", !39, i64 0, !39, i64 8}
!39 = !{!"any pointer", !33, i64 0}
!40 = !{!38, !39, i64 8}
!41 = !{!42, !43, i64 16}
!42 = !{!"_ZTS17ANGLE_FragmentOut", !33, i64 0, !43, i64 16}
!43 = !{!"int", !33, i64 0}
!44 = !{!45, !43, i64 52}
!45 = !{!"_ZTS17ANGLEUniformBlock", !33, i64 0, !43, i64 8, !43, i64 12, !43, i64 16, !43, i64 20, !33, i64 24, !33, i64 32, !43, i64 48, !43, i64 52, !33, i64 56}
!46 = !{!47}
!47 = distinct !{!47, !48, !"air-alias-scope-arg(2)"}
!48 = distinct !{!48, !"air-alias-scopes(main0)"}
!49 = !{!50, !51, !52}
!50 = distinct !{!50, !48, !"air-alias-scope-arg(1)"}
!51 = distinct !{!51, !48, !"air-alias-scope-textures"}
!52 = distinct !{!52, !48, !"air-alias-scope-samplers"}
!53 = !{!45, !43, i64 16}
!54 = !{!55, !56, i64 0}
!55 = !{!"_ZTS18ANGLE_UserUniforms", !56, i64 0}
!56 = !{!"float", !33, i64 0}
!57 = !{i64 0, i64 8, !58}
!58 = !{!59, !59, i64 0}
!59 = !{!"__metal_sampler_t", !33, i64 0}
!60 = !{!61, !62, i64 0}
!61 = !{!"_ZTSN5metal9texture2dIfLNS_6accessE0ELNS_16memory_coherenceE0EvEE", !62, i64 0}
!62 = !{!"__metal_texture_2d_t", !33, i64 0}
!63 = distinct !{!63, !64}
!64 = !{!"llvm.loop.mustprogress"}
