#version 300 es
precision highp float;precision highp sampler3D;in vec2 uv;out vec4 o;
uniform sampler2D t;uniform sampler3D l;uniform float k;void main(){vec4 c=texture(t,uv);vec3 g=texture(l,c.rgb*(31./32.)+.5/32.).rgb;o=vec4(mix(c.rgb,g,k),c.a);}