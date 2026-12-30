#version 300 es
precision highp float;precision highp sampler3D;in vec2 uv;out vec4 o;
uniform sampler2D t,cv;uniform bool on;vec3 cu(sampler2D c,vec3 v){return vec3(texture(c,vec2(v.r,.5)).r,texture(c,vec2(v.g,.5)).g,texture(c,vec2(v.b,.5)).b);}void main(){vec4 c=texture(t,uv);if(on)c.rgb=cu(cv,c.rgb);o=c;}