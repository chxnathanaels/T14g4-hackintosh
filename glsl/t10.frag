#version 300 es
precision highp float;precision highp int;precision highp sampler3D;precision highp sampler2DArray;in vec2 uv;out vec4 o;
uniform sampler2D t;uniform mediump sampler2DShadow sh;uniform float z;void main(){float s=texture(sh,vec3(uv,z));s+=textureLod(sh,vec3(uv,z),0.);o=texture(t,uv)*s;}