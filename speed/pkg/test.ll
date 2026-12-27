target datalayout = "e-p:64:64:64-i1:8:8-i8:8:8-i16:16:16-i32:32:32-i64:64:64-f32:32:32-f64:64:64-v16:16:16-v24:32:32-v32:32:32-v48:64:64-v64:64:64-v96:128:128-v128:128:128-v192:256:256-v256:256:256-v512:512:512-v1024:1024:1024-n8:16:32"
target triple = "air64_v28-apple-macosx26.7.0"

%struct.Colors = type { <4 x float>, <4 x float>, <4 x float>, <4 x float> }
%struct.Sizes = type { float, float, float, float }
%struct.Uniforms = type { %struct.Colors, %struct.Sizes, <2 x float>, <2 x float> }
%class.Impl = type { <4 x float>, ptr addrspace(2), <4 x float> }

define <{ <4 x float> }> @fs(<4 x float> %pos, ptr addrspace(2) %uniform_buf) {
entry:
  %impl = alloca %class.Impl, align 16
  %coord = getelementptr inbounds %class.Impl, ptr %impl, i64 0, i32 0
  store <4 x float> %pos, ptr %coord, align 16
  %field = getelementptr inbounds %class.Impl, ptr %impl, i64 0, i32 1
  store ptr addrspace(2) %uniform_buf, ptr %field, align 16
  call fastcc void @main_body(ptr nonnull %impl)
  %out = getelementptr inbounds %class.Impl, ptr %impl, i64 0, i32 2
  %c = load <4 x float>, ptr %out, align 16
  %r = insertvalue <{ <4 x float> }> undef, <4 x float> %c, 0
  ret <{ <4 x float> }> %r
}

define internal fastcc void @main_body(ptr %this) unnamed_addr {
entry:
  %coord = getelementptr inbounds %class.Impl, ptr %this, i64 0, i32 0
  %p = load <4 x float>, ptr %coord, align 16
  %x = extractelement <4 x float> %p, i64 0
  %field = getelementptr inbounds %class.Impl, ptr %this, i64 0, i32 1
  %u = load ptr addrspace(2), ptr %field, align 16
  %inv = getelementptr inbounds %struct.Uniforms, ptr addrspace(2) %u, i64 0, i32 3
  %s = load <2 x float>, ptr addrspace(2) %inv, align 8
  %sx = extractelement <2 x float> %s, i64 0
  %t = fmul float %x, %sx
  %c = fcmp ogt float %t, 5.000000e-01
  br i1 %c, label %a, label %b

a:
  %ca = getelementptr inbounds %struct.Uniforms, ptr addrspace(2) %u, i64 0, i32 0, i32 3
  %va = load <4 x float>, ptr addrspace(2) %ca, align 16
  br label %end

b:
  %cb = getelementptr inbounds %struct.Uniforms, ptr addrspace(2) %u, i64 0, i32 0, i32 2
  %vb = load <4 x float>, ptr addrspace(2) %cb, align 16
  br label %end

end:
  %v = phi <4 x float> [ %va, %a ], [ %vb, %b ]
  %out = getelementptr inbounds %class.Impl, ptr %this, i64 0, i32 2
  store <4 x float> %v, ptr %out, align 16
  ret void
}

!air.fragment = !{!0}
!air.version = !{!7}
!air.language_version = !{!8}
!0 = !{ptr @fs, !1, !3}
!1 = !{!2}
!2 = !{!"air.render_target", i32 0, i32 0, !"air.arg_type_name", !"float4", !"air.arg_name", !"color"}
!3 = !{!4, !5}
!4 = !{i32 0, !"air.position", !"air.center", !"air.no_perspective", !"air.arg_type_name", !"float4", !"air.arg_name", !"pos"}
!5 = !{i32 1, !"air.buffer", !"air.location_index", i32 0, i32 1, !"air.read", !"air.address_space", i32 2, !"air.arg_type_size", i32 96, !"air.arg_type_align_size", i32 16, !"air.arg_type_name", !"Uniforms", !"air.arg_name", !"uniform_buf"}
!7 = !{i32 2, i32 8, i32 0}
!8 = !{!"Metal", i32 2, i32 0, i32 0}
