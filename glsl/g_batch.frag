#version 300 es
precision highp float;precision highp sampler3D;in vec2 uv;out vec4 o;
uniform sampler2D t[16];uniform float id;uniform vec4 col;void main(){vec4 c;float i=id;if(i<.5)c=texture(t[0],uv);else if(i<1.5)c=texture(t[1],uv);else if(i<2.5)c=texture(t[2],uv);else c=texture(t[15],uv);o=c*col;}