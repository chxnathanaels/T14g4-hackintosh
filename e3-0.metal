

#include <metal_stdlib>

#define ANGLE_ALWAYS_INLINE __attribute__((always_inline))

ANGLE_ALWAYS_INLINE int ANGLE_int_clamp(int value, int minValue, int maxValue)
{
    return ((value < minValue) ?  minValue : ((value > maxValue) ? maxValue : value));
};

#if TRANSFORM_FEEDBACK_ENABLED
    #define __VERTEX_OUT(args) void
#else
    #define __VERTEX_OUT(args) args
#endif

#pragma clang diagnostic ignored "-Wunused-value"
template <typename T>
struct ANGLE_TextureEnv
{
    thread T *texture;
    thread metal::sampler *sampler;
};

template <typename X, typename Y>
ANGLE_ALWAYS_INLINE X ANGLE_ulshift(X x, Y y)
{
    return metal::select(X(0), x << (y & Y(31)), metal::make_unsigned_t<Y>(y) < metal::make_unsigned_t<Y>(32));
}

template <typename X, typename Y>
ANGLE_ALWAYS_INLINE X ANGLE_rshift(X x, Y y)
{
    return metal::select(X(0), x >> (y & Y(31)), metal::make_unsigned_t<Y>(y) < metal::make_unsigned_t<Y>(32));
}

template <typename T>
ANGLE_ALWAYS_INLINE auto ANGLE_texelFetch(
    thread ANGLE_TextureEnv<metal::texture2d<T>> &env,
    metal::int2 const coord,
    int const level)
{
    return env.texture->read(uint2(coord), uint32_t(level));
}

template <typename T>
ANGLE_ALWAYS_INLINE thread T * ANGLE_addressof(thread T &ref)
{
    return &ref;
}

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

#define ANGLE_ALPHA0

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

struct _uB
{
  uint32_t _ubits;
  uint32_t _un;
  uint32_t _um;
  float _uz;
};

struct ANGLE_UniformBuffer
{
  constant _uB * _ub[[id(0)]];
};

struct ANGLE_TextureEnvs
{
  ANGLE_TextureEnv<metal::texture2d<uint32_t>> _ud;
};

struct ANGLE_VertexOut
{
  metal::float2 _uv;
  metal::float4 gl_Position [[position]];
  float gl_PointSize [[point_size]];
};

struct ANGLE_VertexIn
{
  metal::float2 _up[[attribute(0)]];
};

struct _uM
{
  metal::float2 _ua;
  metal::float2 _uc;
  uint32_t _uw;
};

metal::float4 ANGLE_sbde(float ANGLE_sbdf, float ANGLE_sbe0, float ANGLE_sbe1, float ANGLE_sbe2)
{
  metal::float4 ANGLE_sbe3 = metal::float4(ANGLE_sbdf, ANGLE_sbe0, ANGLE_sbe1, ANGLE_sbe2);
  return ANGLE_sbe3;;
}

metal::float4 ANGLE_sbda(metal::float2 ANGLE_sbdb, float ANGLE_sbdc, float ANGLE_sbdd)
{
  metal::float4 ANGLE_sbe4 = metal::float4(ANGLE_sbdb.x, ANGLE_sbdb.y, ANGLE_sbdc, ANGLE_sbdd);
  return ANGLE_sbe4;;
}

metal::float2 ANGLE_sbd7(float ANGLE_sbd8, float ANGLE_sbd9)
{
  metal::float2 ANGLE_sbe5 = metal::float2(ANGLE_sbd8, ANGLE_sbd9);
  return ANGLE_sbe5;;
}

metal::int2 ANGLE_sbd4(int ANGLE_sbd5, int ANGLE_sbd6)
{
  metal::int2 ANGLE_sbe6 = metal::int2(ANGLE_sbd5, ANGLE_sbd6);
  return ANGLE_sbe6;;
}

metal::uint4 _uat(constant ANGLE_UniformBuffer & ANGLE_uniformBuffer, ANGLE_TextureEnv<metal::texture2d<uint32_t>> _us, uint32_t _ui)
{
  uint32_t ANGLE_sbe7 = ANGLE_ulshift(1u, (*ANGLE_uniformBuffer._ub)._ubits);
  uint32_t ANGLE_sbe8 = (ANGLE_sbe7 - 1u);
  uint32_t ANGLE_sbe9 = (_ui & ANGLE_sbe8);
  int ANGLE_sbea = int(ANGLE_sbe9);
  uint32_t ANGLE_sbeb = ANGLE_rshift(_ui, (*ANGLE_uniformBuffer._ub)._ubits);
  int ANGLE_sbec = int(ANGLE_sbeb);
  metal::int2 ANGLE_sbed = ANGLE_sbd4(ANGLE_sbea, ANGLE_sbec);
  metal::uint4 ANGLE_sbee = ANGLE_texelFetch(_us, ANGLE_sbed, 0);
  return ANGLE_sbee;;
}

_uM _urd(constant ANGLE_UniformBuffer & ANGLE_uniformBuffer, ANGLE_TextureEnv<metal::texture2d<uint32_t>> _us, uint32_t _ui)
{
  metal::uint4 _ux = _uat(ANGLE_uniformBuffer, _us, _ui);
  uint32_t ANGLE_sbf0 = (_ui + 1u);
  metal::uint4 _uy = _uat(ANGLE_uniformBuffer, _us, ANGLE_sbf0);
  metal::float2 ANGLE_sbf2 = as_type<float2>(_ux.xy);
  metal::float2 ANGLE_sbf3 = as_type<float2>(_ux.zw);
  _uM ANGLE_sbf4 = _uM{ANGLE_sbf2, ANGLE_sbf3, _uy.x};
  return ANGLE_sbf4;;
}

void ANGLE__0_main(constant ANGLE_UniformBuffer & ANGLE_uniformBuffer, thread ANGLE_VertexOut & ANGLE_vertexOut, thread ANGLE_VertexIn & ANGLE_vertexIn, thread ANGLE_TextureEnvs & ANGLE_textureEnvs)
{
  ANGLE_vertexOut.gl_Position = metal::float4(0.0f, 0.0f, 0.0f, 0.0f);
  ANGLE_vertexOut._uv = metal::float2(0.0f, 0.0f);
  metal::float2 _uq = metal::float2(0.0f, 0.0f);
  uint32_t ANGLE_sbf5 = ((*ANGLE_uniformBuffer._ub)._um & 3u);
  bool ANGLE_sbf6 = (ANGLE_sbf5 == 0u);
  if (ANGLE_sbf6)
  {
    uint32_t ANGLE_sbf7 = ANGLE_rshift((*ANGLE_uniformBuffer._ub)._um, 2);
    uint32_t ANGLE_sbf8 = (ANGLE_sbf7 & 7u);
    switch (ANGLE_sbf8)
    {
      case 1u:
      case 2u:
        {
          _uM _um = _urd(ANGLE_uniformBuffer, ANGLE_textureEnvs._ud, (*ANGLE_uniformBuffer._ub)._un);
          metal::float2 ANGLE_sbfa = (_um._ua * ANGLE_vertexIn._up.x);
          metal::float2 ANGLE_sbfb = (_um._uc * ANGLE_vertexIn._up.y);
          _uq = (ANGLE_sbfa + ANGLE_sbfb);
          bool ANGLE_sbfd = (_um._uw == 0u);
          if (ANGLE_sbfd)
          {
            _uq = metal::float2(0.0f, 0.0f);
          } else {}
          break;
        }
      case 3u:
      case 4u:
        {
          uint32_t ANGLE_sbfe = ((*ANGLE_uniformBuffer._ub)._un + 2u);
          _uM _um = _urd(ANGLE_uniformBuffer, ANGLE_textureEnvs._ud, ANGLE_sbfe);
          metal::float2 ANGLE_sc00 = (_um._uc * ANGLE_vertexIn._up);
          _uq = (_um._ua + ANGLE_sc00);
          break;
        }
    }
  }
  else
  {
    _uq = ANGLE_vertexIn._up;
  }
  float ANGLE_sc02 = (_uq.x * 0.5f);
  float ANGLE_sc03 = (ANGLE_sc02 + 0.5f);
  float ANGLE_sc04 = (_uq.y * 0.5f);
  float ANGLE_sc05 = (0.5f - ANGLE_sc04);
  ANGLE_vertexOut._uv = ANGLE_sbd7(ANGLE_sc03, ANGLE_sc05);
  ANGLE_vertexOut.gl_Position = ANGLE_sbda(_uq, (*ANGLE_uniformBuffer._ub)._uz, 1.0f);
}

vertex __VERTEX_OUT(ANGLE_VertexOut)  main0(constant ANGLE_UniformBuffer & ANGLE_uniformBuffer [[buffer(25)]], ANGLE_VertexIn ANGLE_vertexIn [[stage_in]], constant ANGLEUniformBlock & ANGLE_angleUniforms [[buffer(17)]], metal::texture2d<uint32_t> ANGLE__1_d_texture [[texture(0)]], metal::sampler ANGLE__2_d_sampler [[sampler(0)]], uint32_t ANGLE_instanceIdMod [[instance_id]], uint32_t ANGLE_baseInstance [[base_instance]], uint32_t ANGLE_vertexIDMetal [[vertex_id]]  )
{
  ANGLE_VertexOut ANGLE_vertexOut;
  {
    ANGLE_TextureEnvs ANGLE_textureEnvs;
    ANGLE_textureEnvs._ud.texture = ANGLE_addressof(ANGLE__1_d_texture);
    ANGLE_textureEnvs._ud.sampler = ANGLE_addressof(ANGLE__2_d_sampler);
    {
      ANGLE_vertexOut.gl_PointSize = 1.0f;
      ANGLE__0_main(ANGLE_uniformBuffer, ANGLE_vertexOut, ANGLE_vertexIn, ANGLE_textureEnvs);
      
      float ANGLE_sc09;
      if (ANGLE_angleUniforms.ANGLE_depthRange.y < ANGLE_angleUniforms.ANGLE_depthRange.x)
      {
        ANGLE_sc09 = -1.0f;
      }
      else
      {
        ANGLE_sc09 = 1.0f;
      }
      ANGLE_vertexOut.gl_Position.z = (ANGLE_vertexOut.gl_Position.z * ANGLE_sc09);
      uint32_t ANGLE_sc0b = ANGLE_rshift(ANGLE_angleUniforms.ANGLE_misc, 20u);
      uint32_t ANGLE_sc0c = (ANGLE_sc0b & 1u);
      bool ANGLE_sc0d = bool(ANGLE_sc0c);
      if (ANGLE_sc0d)
      {
        float ANGLE_sc0e = (ANGLE_vertexOut.gl_Position.z + ANGLE_vertexOut.gl_Position.w);
        ANGLE_vertexOut.gl_Position.z = (ANGLE_sc0e * 0.5f);
      } else {}
      metal::float4 ANGLE_sc10 = metal::unpack_snorm4x8_to_float(ANGLE_angleUniforms.ANGLE_flipXY);
      ANGLE_vertexOut.gl_Position.y = (ANGLE_vertexOut.gl_Position.y * ANGLE_sc10.w);
      if (ANGLERasterizerDisabled)
      {
        ANGLE_vertexOut.gl_Position = ANGLE_sbde(-3.0f, -3.0f, -3.0f, 1.0f);
      } else {}
    }
  }
  #if TRANSFORM_FEEDBACK_ENABLED
  return;
  #else
  return ANGLE_vertexOut;
  #endif

}

