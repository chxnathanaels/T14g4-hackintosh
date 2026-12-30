#version 300 es
precision highp float;precision highp int;precision highp sampler3D;precision highp sampler2DArray;in vec2 uv;out vec4 o;
uniform sampler2D s0,s1;uniform int n;vec4 v(sampler2D s,int d){vec4 r=vec4(0);for(int i=0;i<n;i++){vec4 q=texelFetch(s,ivec2(i,d),0);if(q.w<0.)break;r+=q;}return r;}vec4 w(int d){return d<2?v(s0,d):v(s1,d);}void main(){o=w(0)*w(1)+w(2);}