#version 300 es
precision highp float;precision highp int;precision highp sampler3D;precision highp sampler2DArray;in vec2 uv;out vec4 o;
struct R{vec4 c;bool ok;};uniform sampler2D t,u;uniform int m;R get(sampler2D s,vec2 p){R r;r.ok=p.x>=0.&&p.x<=1.;r.c=r.ok?texture(s,p):vec4(1);return r;}void main(){R a=get(t,uv);R b;if(m>0){b=get(u,uv*2.);if(!b.ok)b=a;}else b=a;o=mix(a.c,b.c,.5);}