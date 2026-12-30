#version 300 es
precision highp float;precision highp int;precision highp sampler3D;precision highp sampler2DArray;in vec2 uv;out vec4 o;
uniform sampler2D t[4];uniform int id;vec4 pick(int i,vec2 p){switch(i){case 0:return texture(t[0],p);case 1:return texture(t[1],p);case 2:return texture(t[2],p);default:return vec4(1.);}}void main(){o=pick(id,uv)*vec4(vec3(1.),.5);}