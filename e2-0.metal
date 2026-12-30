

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

constant bool ANGLESampleMaskWriteEnabled = ANGLEMultisampledRendering;
#pragma clang diagnostic ignored "-Wunused-value"
template <typename T>
struct ANGLE_TextureEnv
{
    thread T *texture;
    thread metal::sampler *sampler;
};

template <typename Texture>
ANGLE_ALWAYS_INLINE auto ANGLE_textureSize(
    thread ANGLE_TextureEnv<Texture> &env,
    int const level)
{
    return int2(env.texture->get_width(uint32_t(level)), env.texture->get_height(uint32_t(level)));
}

template<typename X, typename Y, typename Z = metal::conditional_t<metal::is_scalar_v<Y>, X, Y>>
ANGLE_ALWAYS_INLINE Z ANGLE_subInt(X x, Y y)
{
    return as_type<Z>(metal::make_unsigned_t<Z>(x) - metal::make_unsigned_t<Z>(y));
}

template <typename T>
ANGLE_ALWAYS_INLINE auto ANGLE_texelFetch(
    thread ANGLE_TextureEnv<metal::texture2d<T>> &env,
    metal::int2 const coord,
    int const level)
{
    return env.texture->read(uint2(coord), uint32_t(level));
}

template <typename X, typename Y>
ANGLE_ALWAYS_INLINE X ANGLE_ftoi(Y y)
{
    auto min = metal::numeric_limits<X>::min();
    auto max = metal::numeric_limits<X>::max();
    return X(metal::clamp(y, Y(min), Y(max)));
}

template<typename X, typename Y, typename Z = metal::conditional_t<metal::is_scalar_v<Y>, X, Y>>
ANGLE_ALWAYS_INLINE Z ANGLE_addInt(X x, Y y)
{
    return as_type<Z>(metal::make_unsigned_t<Z>(x) + metal::make_unsigned_t<Z>(y));
}

ANGLE_ALWAYS_INLINE int ANGLE_postIncrementInt(thread int &a)
{
    int r = a;
    a = as_type<int>(as_type<metal::uint>(a) + 1u);
    return r;
}

ANGLE_ALWAYS_INLINE metal::int2 ANGLE_postIncrementInt(thread metal::int2 &a)
{
    metal::int2 r = a;
    a = as_type<metal::int2>(as_type<metal::uint2>(a) + 1u);
    return r;
}

ANGLE_ALWAYS_INLINE metal::int3 ANGLE_postIncrementInt(thread metal::int3 &a)
{
    metal::int3 r = a;
    a = as_type<metal::int3>(as_type<metal::uint3>(a) + 1u);
    return r;
}

ANGLE_ALWAYS_INLINE metal::int4 ANGLE_postIncrementInt(thread metal::int4 &a)
{
    metal::int4 r = a;
    a = as_type<metal::int4>(as_type<metal::uint4>(a) + 1u);
    return r;
}

template<typename X, typename Y, typename Z = metal::conditional_t<metal::is_scalar_v<Y>, X, Y>>
ANGLE_ALWAYS_INLINE Z ANGLE_div(X x, Y y)
{
    Z zx = Z(x);
    Z zy = Z(y);
    if constexpr (metal::is_signed_v<Z>) {
        using U = metal::make_unsigned_t<Z>;
        Z safeY = metal::select(zy, Z(1), zy == Z(0));
        auto isNegOne = safeY == Z(-1);
        safeY = metal::select(safeY, Z(1), isNegOne);
        Z q = zx / safeY;
        return metal::select(q, as_type<Z>(U(0) - U(zx)), isNegOne);
    } else {
        return zx / metal::select(zy, Z(1), zy == Z(0));
    }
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

metal::float2 ANGLE_sbd9(float ANGLE_sbda, float ANGLE_sbdb)
{
  metal::float2 ANGLE_sbdc = metal::float2(ANGLE_sbda, ANGLE_sbdb);
  return ANGLE_sbdc;;
}

metal::float2 ANGLE_sbd6(float ANGLE_sbd7, float ANGLE_sbd8)
{
  metal::float2 ANGLE_sbdd = metal::float2(ANGLE_sbd7, ANGLE_sbd8);
  return ANGLE_sbdd;;
}

metal::float4 ANGLE_sbd3(metal::float3 ANGLE_sbd4, float ANGLE_sbd5)
{
  metal::float4 ANGLE_sbde = metal::float4(ANGLE_sbd4.x, ANGLE_sbd4.y, ANGLE_sbd4.z, ANGLE_sbd5);
  return ANGLE_sbde;;
}

metal::float4 _uf(ANGLE_TextureEnv<metal::texture2d<float>> _us, metal::int2 _up)
{
  metal::int2 ANGLE_sbdf = ANGLE_textureSize(_us, 0);
  metal::int2 ANGLE_sbe0 = ANGLE_subInt(ANGLE_sbdf, 1);
  metal::int2 ANGLE_sbe1 = metal::clamp(_up, metal::int2(0, 0), ANGLE_sbe0);
  metal::float4 ANGLE_sbe2 = ANGLE_texelFetch(_us, ANGLE_sbe1, 0);
  return ANGLE_sbe2;;
}

void ANGLE__0_main(thread ANGLE_FragmentOut & ANGLE_fragmentOut, thread ANGLE_FragmentIn & ANGLE_fragmentIn, constant ANGLE_UserUniforms & ANGLE_userUniforms, thread ANGLE_TextureEnvs & ANGLE_textureEnvs)
{
  ANGLE_fragmentOut._uo = metal::float4(0.0f, 0.0f, 0.0f, 0.0f);
  metal::float4 _ua = metal::float4(0.0f, 0.0f, 0.0f, 0.0f);
  {
    int _ui = 0;
    bool ANGLE_sbc3 = (_ui < 3);
    while (ANGLE_sbc3)
    {
      {
        metal::int2 ANGLE_sbe4 = ANGLE_textureSize(ANGLE_textureEnvs._ut[0], 0);
        metal::float2 ANGLE_sbe5 = metal::float2(ANGLE_sbe4);
        metal::float2 ANGLE_sbe6 = (ANGLE_fragmentIn._uv * ANGLE_sbe5);
        metal::int2 ANGLE_sbe7 = ANGLE_ftoi<metal::int2>(ANGLE_sbe6);
        metal::int2 ANGLE_sbe8 = ANGLE_addInt(ANGLE_sbe7, _ui);
        metal::float4 ANGLE_sbe9 = _uf(ANGLE_textureEnvs._ut[0], ANGLE_sbe8);
        _ua = _ua += ANGLE_sbe9;
        metal::int2 ANGLE_sbea = ANGLE_textureSize(ANGLE_textureEnvs._ut[1], 0);
        metal::float2 ANGLE_sbeb = metal::float2(ANGLE_sbea);
        metal::float2 ANGLE_sbec = (ANGLE_fragmentIn._uv * ANGLE_sbeb);
        metal::int2 ANGLE_sbed = ANGLE_ftoi<metal::int2>(ANGLE_sbec);
        metal::int2 ANGLE_sbee = ANGLE_subInt(ANGLE_sbed, _ui);
        metal::float4 ANGLE_sbef = _uf(ANGLE_textureEnvs._ut[1], ANGLE_sbee);
        _ua = _ua += ANGLE_sbef;
      }
      ANGLE_postIncrementInt(_ui);
      ANGLE_sbc3 = (_ui < 3);
    }
  }
  metal::float3 ANGLE_sbf1 = (_ua.xyz / 6.0f);
  metal::float3 ANGLE_sbf2 = (ANGLE_sbf1 * ANGLE_userUniforms._uk);
  ANGLE_fragmentOut._uo = ANGLE_sbd3(ANGLE_sbf2, 1.0f);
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
          ANGLE_nonConstGlobals.ANGLE_flippedFragCoord = ANGLE_invocationFragmentGlobals.gl_FragCoord;
          uint32_t ANGLE_sbf4 = (ANGLE_angleUniforms.ANGLE_renderArea & 65535u);
          float ANGLE_sbf5 = float(ANGLE_sbf4);
          uint32_t ANGLE_sbf6 = ANGLE_rshift(ANGLE_angleUniforms.ANGLE_renderArea, 16u);
          float ANGLE_sbf7 = float(ANGLE_sbf6);
          metal::float2 ANGLE_sbf8 = ANGLE_sbd6(ANGLE_sbf5, ANGLE_sbf7);
          metal::float2 ANGLE_sbf9 = (ANGLE_sbf8 * 0.5f);
          metal::float2 ANGLE_sbfa = (ANGLE_invocationFragmentGlobals.gl_FragCoord.xy - ANGLE_sbf9);
          metal::float4 ANGLE_sbfb = metal::unpack_snorm4x8_to_float(ANGLE_angleUniforms.ANGLE_flipXY);
          metal::float2 ANGLE_sbfc = (ANGLE_sbfa * ANGLE_sbfb.xy);
          uint32_t ANGLE_sbfd = (ANGLE_angleUniforms.ANGLE_renderArea & 65535u);
          float ANGLE_sbfe = float(ANGLE_sbfd);
          uint32_t ANGLE_sbff = ANGLE_rshift(ANGLE_angleUniforms.ANGLE_renderArea, 16u);
          float ANGLE_sc00 = float(ANGLE_sbff);
          metal::float2 ANGLE_sc01 = ANGLE_sbd9(ANGLE_sbfe, ANGLE_sc00);
          metal::float2 ANGLE_sc02 = (ANGLE_sc01 * 0.5f);
          ANGLE_nonConstGlobals.ANGLE_flippedFragCoord.xy = (ANGLE_sbfc + ANGLE_sc02);
          ANGLE__0_main(ANGLE_fragmentOut, ANGLE_fragmentIn, ANGLE_userUniforms, ANGLE_textureEnvs);
          if (ANGLEMultisampledRendering)
          {
            ANGLE_fragmentOut.ANGLE_metal_SampleMask = ANGLE_angleUniforms.ANGLE_coverageMask;
            if (ANGLEEmulateAlphaToCoverage)
            {
              uint32_t ANGLE_sc04 = ANGLE_rshift(ANGLE_angleUniforms.ANGLE_misc, 21u);
              uint32_t ANGLE_sc05 = (ANGLE_sc04 & 1u);
              bool ANGLE_sc06 = bool(ANGLE_sc05);
              if (ANGLE_sc06)
              {
                int ANGLE_sbcc = gl_FragCoord.x;
                int ANGLE_sbcd = gl_FragCoord.y;
                ANGLE_sbcc = ANGLE_ilshift(ANGLE_sbcc, 1);
                ANGLE_sbcd &= 1;
                ANGLE_sbcc = ANGLE_subAssignInt(ANGLE_sbcc, ANGLE_sbcd);
                ANGLE_sbcc &= 3;
                float ANGLE_sbcf = metal::saturate(ANGLE_ALPHA0);
                ANGLE_sbcf = ANGLE_sbcf * 510.0f;
                int ANGLE_sbd0 = ANGLE_ftoi<int>(ANGLE_sbcf);
                uint32_t ANGLE_sc09 = metal::get_num_samples();
                switch (ANGLE_sc09)
                {
                  case 2:
                    ANGLE_sbcc = ANGLE_ilshift(ANGLE_sbcc, 6);
                    ANGLE_sbd0 = ANGLE_addAssignInt(ANGLE_sbd0, 225);
                    ANGLE_sbd0 = ANGLE_subAssignInt(ANGLE_sbd0, ANGLE_sbcc);
                    ANGLE_sbd0 = ANGLE_rshift(ANGLE_sbd0, 8);
                    ANGLE_sbd0 = ANGLE_imul(ANGLE_sbd0, 3);
                    ANGLE_sbd0 = ANGLE_rshift(ANGLE_sbd0, 1);
                    break;
                  case 4:
                    ANGLE_sbcc = ANGLE_ilshift(ANGLE_sbcc, 5);
                    ANGLE_sbd0 = ANGLE_addAssignInt(ANGLE_sbd0, 113);
                    ANGLE_sbd0 = ANGLE_subAssignInt(ANGLE_sbd0, ANGLE_sbcc);
                    ANGLE_sbd0 = ANGLE_rshift(ANGLE_sbd0, 7);
                    ANGLE_sbd0 = ANGLE_ilshift(ANGLE_sbd0, 2);
                    ANGLE_sbd0 = ANGLE_rshift(1030416, ANGLE_sbd0);
                    break;
                  case 8:
                    ANGLE_sbcc = ANGLE_ilshift(ANGLE_sbcc, 4);
                    ANGLE_sbd0 = ANGLE_addAssignInt(ANGLE_sbd0, 57);
                    ANGLE_sbd0 = ANGLE_subAssignInt(ANGLE_sbd0, ANGLE_sbcc);
                    ANGLE_sbd0 = ANGLE_rshift(ANGLE_sbd0, 6);
                    ANGLE_sbd0 = ANGLE_ulshift(4294967295u, ANGLE_sbd0);
                    ANGLE_sbd0 = (~ANGLE_sbd0);
                    break;
                }
                ANGLE_fragmentOut.ANGLE_metal_SampleMask &= ANGLE_sbd0;
              } else {}
            } else {}
          } else {}
        }
      }
    }
    return ANGLE_fragmentOut;;
  }
}

