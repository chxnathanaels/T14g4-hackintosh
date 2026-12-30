#version 300 es
precision highp float;precision highp int;precision highp sampler3D;precision highp sampler2DArray;in vec2 uv;out vec4 o;
uniform sampler2D t[4];uniform int id;void main(){vec4 s=vec4(0);for(int i=0;i<id;i++){vec4 c;switch(i){case 0:c=texelFetch(t[0],ivec2(uv*8.),0);break;case 1:c=texelFetch(t[1],ivec2(uv*8.),0);break;default:c=texelFetch(t[2],ivec2(uv*8.),0);}s+=c;}o=s;}