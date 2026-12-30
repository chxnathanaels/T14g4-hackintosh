#version 300 es
precision highp float;precision highp sampler3D;in vec2 uv;out vec4 o;
uniform sampler2D t;uniform ivec2 off;void main(){ivec2 z=textureSize(t,0);ivec2 p=clamp(ivec2(uv*vec2(z))+off,ivec2(0),z-1);vec4 s=vec4(0);for(int y=-1;y<=1;y++)for(int x=-1;x<=1;x++)s+=texelFetch(t,clamp(p+ivec2(x,y),ivec2(0),z-1),0);o=s/9.;}