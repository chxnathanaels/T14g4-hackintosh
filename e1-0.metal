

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
template <typename X, typename Y>
ANGLE_ALWAYS_INLINE X ANGLE_rshift(X x, Y y)
{
    return metal::select(X(0), x >> (y & Y(31)), metal::make_unsigned_t<Y>(y) < metal::make_unsigned_t<Y>(32));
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

metal::float4 ANGLE_sbc8(float ANGLE_sbc9, float ANGLE_sbca, float ANGLE_sbcb, float ANGLE_sbcc)
{
  metal::float4 ANGLE_sbcd = metal::float4(ANGLE_sbc9, ANGLE_sbca, ANGLE_sbcb, ANGLE_sbcc);
  return ANGLE_sbcd;;
}

metal::float4 ANGLE_sbc4(metal::float2 ANGLE_sbc5, int ANGLE_sbc6, int ANGLE_sbc7)
{
  float ANGLE_sbce = float(ANGLE_sbc6);
  float ANGLE_sbcf = float(ANGLE_sbc7);
  metal::float4 ANGLE_sbd0 = metal::float4(ANGLE_sbc5.x, ANGLE_sbc5.y, ANGLE_sbce, ANGLE_sbcf);
  return ANGLE_sbd0;;
}

void ANGLE__0_main(thread ANGLE_VertexOut & ANGLE_vertexOut, thread ANGLE_VertexIn & ANGLE_vertexIn)
{
  ANGLE_vertexOut.gl_Position = metal::float4(0.0f, 0.0f, 0.0f, 0.0f);
  ANGLE_vertexOut._uv = metal::float2(0.0f, 0.0f);
  metal::float2 ANGLE_sbd1 = (ANGLE_vertexIn._up * 0.5f);
  ANGLE_vertexOut._uv = (ANGLE_sbd1 + 0.5f);
  ANGLE_vertexOut.gl_Position = ANGLE_sbc4(ANGLE_vertexIn._up, 0, 1);
}

vertex __VERTEX_OUT(ANGLE_VertexOut)  main0(ANGLE_VertexIn ANGLE_vertexIn [[stage_in]], constant ANGLEUniformBlock & ANGLE_angleUniforms [[buffer(17)]], uint32_t ANGLE_instanceIdMod [[instance_id]], uint32_t ANGLE_baseInstance [[base_instance]], uint32_t ANGLE_vertexIDMetal [[vertex_id]]  )
{
  ANGLE_VertexOut ANGLE_vertexOut;
  {
    ANGLE_vertexOut.gl_PointSize = 1.0f;
    ANGLE__0_main(ANGLE_vertexOut, ANGLE_vertexIn);
    
    float ANGLE_sbd5;
    if (ANGLE_angleUniforms.ANGLE_depthRange.y < ANGLE_angleUniforms.ANGLE_depthRange.x)
    {
      ANGLE_sbd5 = -1.0f;
    }
    else
    {
      ANGLE_sbd5 = 1.0f;
    }
    ANGLE_vertexOut.gl_Position.z = (ANGLE_vertexOut.gl_Position.z * ANGLE_sbd5);
    uint32_t ANGLE_sbd7 = ANGLE_rshift(ANGLE_angleUniforms.ANGLE_misc, 20u);
    uint32_t ANGLE_sbd8 = (ANGLE_sbd7 & 1u);
    bool ANGLE_sbd9 = bool(ANGLE_sbd8);
    if (ANGLE_sbd9)
    {
      float ANGLE_sbda = (ANGLE_vertexOut.gl_Position.z + ANGLE_vertexOut.gl_Position.w);
      ANGLE_vertexOut.gl_Position.z = (ANGLE_sbda * 0.5f);
    } else {}
    metal::float4 ANGLE_sbdc = metal::unpack_snorm4x8_to_float(ANGLE_angleUniforms.ANGLE_flipXY);
    ANGLE_vertexOut.gl_Position.y = (ANGLE_vertexOut.gl_Position.y * ANGLE_sbdc.w);
    if (ANGLERasterizerDisabled)
    {
      ANGLE_vertexOut.gl_Position = ANGLE_sbc8(-3.0f, -3.0f, -3.0f, 1.0f);
    } else {}
  }
  #if TRANSFORM_FEEDBACK_ENABLED
  return;
  #else
  return ANGLE_vertexOut;
  #endif

}

