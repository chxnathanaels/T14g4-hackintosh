#version 300 es
precision highp float;precision highp int;precision highp sampler3D;precision highp sampler2DArray;in vec2 uv;out vec4 o;
uniform sampler2D t[4];uniform ivec2 z;vec4 f(sampler2D s,ivec2 p){return texelFetch(s,clamp(p,ivec2(0),textureSize(s,0)-1),0);}void main(){vec4 a=vec4(0);for(int i=0;i<3;i++){a+=f(t[0],ivec2(uv*8.)+i);a+=f(t[1],ivec2(uv*8.)-i);}o=a;}