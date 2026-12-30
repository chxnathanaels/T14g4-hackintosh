

#include <metal_stdlib>

#define ANGLE_ALWAYS_INLINE __attribute__((always_inline))

ANGLE_ALWAYS_INLINE int ANGLE_int_clamp(int value, int minValue, int maxValue)
{
    return ((value < minValue) ?  minValue : ((value > maxValue) ? maxValue : value));
};

#define ANGLE_SAMPLE_COMPARE_GRADIENT_INDEX   0
#define ANGLE_RASTERIZATION_DISCARD_INDEX     1
#define ANGLE_MULTISAMPLED_RENDERING_INDEX    2
#define ANGLE_DEPTH_WRITE_ENABLED_INDEX       3
#define ANGLE_EMULATE_ALPHA_TO_COVERAGE_INDEX 4
#define ANGLE_WRITE_HELPER_SAMPLE_MASK_INDEX  5

constant bool ANGLEUseSampleCompareGradient [[function_constant(ANGLE_SAMPLE_COMPARE_GRADIENT_INDEX)]];
constant bool ANGLERasterizerDisabled       [[function_constant(ANGLE_RASTERIZATION_DISCARD_INDEX)]];
constant bool ANGLEMultisampledRendering    [[function_constant(ANGLE_MULTISAMPLED_RENDERING_INDEX)]];
constant bool ANGLEDepthWriteEnabled        [[function_constant(ANGLE_DEPTH_WRITE_ENABLED_INDEX)]];
constant bool ANGLEEmulateAlphaToCoverage   [[function_constant(ANGLE_EMULATE_ALPHA_TO_COVERAGE_INDEX)]];
constant bool ANGLEWriteHelperSampleMask    [[function_constant(ANGLE_WRITE_HELPER_SAMPLE_MASK_INDEX)]];

#define ANGLE_ALPHA0 ANGLE_fragmentOut._uo.a

constant bool ANGLESampleMaskWriteEnabled = ANGLEMultisampledRendering || ANGLEWriteHelperSampleMask;
#pragma clang diagnostic ignored "-Wunused-value"
template <typename T>
struct ANGLE_TextureEnv
{
    thread T *texture;
    thread metal::sampler *sampler;
};

template <typename T>
ANGLE_ALWAYS_INLINE auto ANGLE_texture(
    thread ANGLE_TextureEnv<metal::texture2d<T>> &env,
    metal::float2 const coord)
{
    return env.texture->sample(*env.sampler, coord);
}

template <typename T>
ANGLE_ALWAYS_INLINE thread T * ANGLE_addressof(thread T &ref)
{
    return &ref;
}

template <typename X, typename Y>
ANGLE_ALWAYS_INLINE X ANGLE_rshift(X x, Y y)
{
    return metal::select(X(0), x >> (y & Y(31)), metal::make_unsigned_t<Y>(y) < metal::make_unsigned_t<Y>(32));
}

template <typename X, typename Y>
ANGLE_ALWAYS_INLINE X ANGLE_ilshift(X x, Y y)
{
    return as_type<X>(metal::select(metal::make_unsigned_t<X>(0), metal::make_unsigned_t<X>(x) << (y & Y(31)), metal::make_unsigned_t<Y>(y) < metal::make_unsigned_t<Y>(32)));
}

template<typename X, typename Y>
ANGLE_ALWAYS_INLINE thread X &ANGLE_subAssignInt(thread X &x, Y y)
{
    x = as_type<X>(metal::make_unsigned_t<X>(x) - metal::make_unsigned_t<Y>(y));
    return x;
}

template <typename X, typename Y>
ANGLE_ALWAYS_INLINE X ANGLE_ftoi(Y y)
{
    auto min = metal::numeric_limits<X>::min();
    auto max = metal::numeric_limits<X>::max();
    return X(metal::clamp(y, Y(min), Y(max)));
}

template<typename X, typename Y>
ANGLE_ALWAYS_INLINE thread X &ANGLE_addAssignInt(thread X &x, Y y)
{
    x = as_type<X>(metal::make_unsigned_t<X>(x) + metal::make_unsigned_t<Y>(y));
    return x;
}

template<typename X, typename Y, typename Z = metal::conditional_t<metal::is_scalar_v<Y>, X, Y>>
ANGLE_ALWAYS_INLINE Z ANGLE_imul(X x, Y y)
{
    return as_type<Z>(metal::make_unsigned_t<Z>(x) * metal::make_unsigned_t<Z>(y));
}

template <typename X, typename Y>
ANGLE_ALWAYS_INLINE X ANGLE_ulshift(X x, Y y)
{
    return metal::select(X(0), x << (y & Y(31)), metal::make_unsigned_t<Y>(y) < metal::make_unsigned_t<Y>(32));
}

struct ANGLE_InvocationFragmentGlobals
{
  metal::float4 gl_FragCoord [[position]];
};

struct ANGLEDepthRangeParams
{
  float ANGLE_near;
  float ANGLE_far;
  float ANGLE_diff;
};

struct ANGLEUniformBlock
{
  metal::float2 ANGLE_depthRange;
  uint32_t ANGLE_renderArea;
  uint32_t ANGLE_flipXY;
  uint32_t ANGLE_misc;
  int ANGLE_baseInstance;
  metal::uint2 ANGLE_acbBufferOffsets;
  metal::int4 ANGLE_xfbBufferOffsets;
  int ANGLE_xfbVerticesPerInstance;
  uint32_t ANGLE_coverageMask;
  metal::uint2 ANGLE_unused;
};

struct ANGLE_NonConstGlobals
{
  metal::float4 ANGLE_flippedFragCoord;
};

struct ANGLE_UserUniforms
{
  float _uk;
};

struct ANGLE_TextureEnvs
{
  metal::array<ANGLE_TextureEnv<metal::texture2d<float>>, 4> _ut;
};

struct ANGLE_FragmentOut
{
  metal::float4 _uo [[color(0)]];
  uint32_t ANGLE_metal_SampleMask [[sample_mask, function_constant(ANGLESampleMaskWriteEnabled)]];
};

struct ANGLE_FragmentIn
{
  metal::float2 _uv;
};

metal::float2 ANGLE_sbd1(float ANGLE_sbd2, float ANGLE_sbd3)
{
  metal::float2 ANGLE_sbd4 = metal::float2(ANGLE_sbd2, ANGLE_sbd3);
  return ANGLE_sbd4;;
}

metal::float2 ANGLE_sbce(float ANGLE_sbcf, float ANGLE_sbd0)
{
  metal::float2 ANGLE_sbd5 = metal::float2(ANGLE_sbcf, ANGLE_sbd0);
  return ANGLE_sbd5;;
}

void ANGLE__0_main(thread ANGLE_FragmentOut & ANGLE_fragmentOut, thread ANGLE_FragmentIn & ANGLE_fragmentIn, constant ANGLE_UserUniforms & ANGLE_userUniforms, thread ANGLE_TextureEnvs & ANGLE_textureEnvs)
{
  ANGLE_fragmentOut._uo = metal::float4(0.0f, 0.0f, 0.0f, 0.0f);
  metal::float4 ANGLE_sbd6 = ANGLE_texture(ANGLE_textureEnvs._ut[0], ANGLE_fragmentIn._uv);
  ANGLE_fragmentOut._uo = (ANGLE_sbd6 * ANGLE_userUniforms._uk);
}

fragment ANGLE_FragmentOut main0(ANGLE_FragmentIn ANGLE_fragmentIn [[stage_in]], constant ANGLE_UserUniforms & ANGLE_userUniforms [[buffer(19)]], constant ANGLEUniformBlock & ANGLE_angleUniforms [[buffer(17)]], metal::array<metal::texture2d<float>, 4> ANGLE__1_t_texture [[texture(0)]], metal::array<metal::sampler, 4> ANGLE__2_t_sampler [[sampler(0)]], metal::float4 gl_FragCoord [[position]])
{
  ANGLE_InvocationFragmentGlobals ANGLE_invocationFragmentGlobals;
  ANGLE_invocationFragmentGlobals.gl_FragCoord = gl_FragCoord;
  {
    ANGLE_FragmentOut ANGLE_fragmentOut;
    {
      ANGLE_NonConstGlobals ANGLE_nonConstGlobals;
      {
        ANGLE_TextureEnvs ANGLE_textureEnvs;
        ANGLE_textureEnvs._ut[0].texture = ANGLE_addressof(ANGLE__1_t_texture[0]);
        ANGLE_textureEnvs._ut[0].sampler = ANGLE_addressof(ANGLE__2_t_sampler[0]);
        ANGLE_textureEnvs._ut[1].texture = ANGLE_addressof(ANGLE__1_t_texture[1]);
        ANGLE_textureEnvs._ut[1].sampler = ANGLE_addressof(ANGLE__2_t_sampler[1]);
        ANGLE_textureEnvs._ut[2].texture = ANGLE_addressof(ANGLE__1_t_texture[2]);
        ANGLE_textureEnvs._ut[2].sampler = ANGLE_addressof(ANGLE__2_t_sampler[2]);
        ANGLE_textureEnvs._ut[3].texture = ANGLE_addressof(ANGLE__1_t_texture[3]);
        ANGLE_textureEnvs._ut[3].sampler = ANGLE_addressof(ANGLE__2_t_sampler[3]);
        {
          if (ANGLEWriteHelperSampleMask)
          {
            ANGLE_fragmentOut.ANGLE_metal_SampleMask = 4294967295u;
          } else {}
          ANGLE_nonConstGlobals.ANGLE_flippedFragCoord = ANGLE_invocationFragmentGlobals.gl_FragCoord;
          uint32_t ANGLE_sbd8 = (ANGLE_angleUniforms.ANGLE_renderArea & 65535u);
          float ANGLE_sbd9 = float(ANGLE_sbd8);
          uint32_t ANGLE_sbda = ANGLE_rshift(ANGLE_angleUniforms.ANGLE_renderArea, 16u);
          float ANGLE_sbdb = float(ANGLE_sbda);
          metal::float2 ANGLE_sbdc = ANGLE_sbce(ANGLE_sbd9, ANGLE_sbdb);
          metal::float2 ANGLE_sbdd = (ANGLE_sbdc * 0.5f);
          metal::float2 ANGLE_sbde = (ANGLE_invocationFragmentGlobals.gl_FragCoord.xy - ANGLE_sbdd);
          metal::float4 ANGLE_sbdf = metal::unpack_snorm4x8_to_float(ANGLE_angleUniforms.ANGLE_flipXY);
          metal::float2 ANGLE_sbe0 = (ANGLE_sbde * ANGLE_sbdf.xy);
          uint32_t ANGLE_sbe1 = (ANGLE_angleUniforms.ANGLE_renderArea & 65535u);
          float ANGLE_sbe2 = float(ANGLE_sbe1);
          uint32_t ANGLE_sbe3 = ANGLE_rshift(ANGLE_angleUniforms.ANGLE_renderArea, 16u);
          float ANGLE_sbe4 = float(ANGLE_sbe3);
          metal::float2 ANGLE_sbe5 = ANGLE_sbd1(ANGLE_sbe2, ANGLE_sbe4);
          metal::float2 ANGLE_sbe6 = (ANGLE_sbe5 * 0.5f);
          ANGLE_nonConstGlobals.ANGLE_flippedFragCoord.xy = (ANGLE_sbe0 + ANGLE_sbe6);
          ANGLE__0_main(ANGLE_fragmentOut, ANGLE_fragmentIn, ANGLE_userUniforms, ANGLE_textureEnvs);
          if (ANGLEMultisampledRendering)
          {
            ANGLE_fragmentOut.ANGLE_metal_SampleMask = ANGLE_angleUniforms.ANGLE_coverageMask;
            if (ANGLEEmulateAlphaToCoverage)
            {
              uint32_t ANGLE_sbe8 = ANGLE_rshift(ANGLE_angleUniforms.ANGLE_misc, 21u);
              uint32_t ANGLE_sbe9 = (ANGLE_sbe8 & 1u);
              bool ANGLE_sbea = bool(ANGLE_sbe9);
              if (ANGLE_sbea)
              {
                int ANGLE_sbc7 = gl_FragCoord.x;
                int ANGLE_sbc8 = gl_FragCoord.y;
                ANGLE_sbc7 = ANGLE_ilshift(ANGLE_sbc7, 1);
                ANGLE_sbc8 &= 1;
                ANGLE_sbc7 = ANGLE_subAssignInt(ANGLE_sbc7, ANGLE_sbc8);
                ANGLE_sbc7 &= 3;
                float ANGLE_sbca = metal::saturate(ANGLE_ALPHA0);
                ANGLE_sbca = ANGLE_sbca * 510.0f;
                int ANGLE_sbcb = ANGLE_ftoi<int>(ANGLE_sbca);
                uint32_t ANGLE_sbed = metal::get_num_samples();
                switch (ANGLE_sbed)
                {
                  case 2:
                    ANGLE_sbc7 = ANGLE_ilshift(ANGLE_sbc7, 6);
                    ANGLE_sbcb = ANGLE_addAssignInt(ANGLE_sbcb, 225);
                    ANGLE_sbcb = ANGLE_subAssignInt(ANGLE_sbcb, ANGLE_sbc7);
                    ANGLE_sbcb = ANGLE_rshift(ANGLE_sbcb, 8);
                    ANGLE_sbcb = ANGLE_imul(ANGLE_sbcb, 3);
                    ANGLE_sbcb = ANGLE_rshift(ANGLE_sbcb, 1);
                    break;
                  case 4:
                    ANGLE_sbc7 = ANGLE_ilshift(ANGLE_sbc7, 5);
                    ANGLE_sbcb = ANGLE_addAssignInt(ANGLE_sbcb, 113);
                    ANGLE_sbcb = ANGLE_subAssignInt(ANGLE_sbcb, ANGLE_sbc7);
                    ANGLE_sbcb = ANGLE_rshift(ANGLE_sbcb, 7);
                    ANGLE_sbcb = ANGLE_ilshift(ANGLE_sbcb, 2);
                    ANGLE_sbcb = ANGLE_rshift(1030416, ANGLE_sbcb);
                    break;
                  case 8:
                    ANGLE_sbc7 = ANGLE_ilshift(ANGLE_sbc7, 4);
                    ANGLE_sbcb = ANGLE_addAssignInt(ANGLE_sbcb, 57);
                    ANGLE_sbcb = ANGLE_subAssignInt(ANGLE_sbcb, ANGLE_sbc7);
                    ANGLE_sbcb = ANGLE_rshift(ANGLE_sbcb, 6);
                    ANGLE_sbcb = ANGLE_ulshift(4294967295u, ANGLE_sbcb);
                    ANGLE_sbcb = (~ANGLE_sbcb);
                    break;
                }
                ANGLE_fragmentOut.ANGLE_metal_SampleMask &= ANGLE_sbcb;
              } else {}
            } else {}
          } else {}
        }
      }
    }
    return ANGLE_fragmentOut;;
  }
}

