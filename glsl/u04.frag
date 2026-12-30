#version 300 es
precision highp float;precision highp int;in vec2 uv;out vec4 o;
uniform sampler2D t;uniform float k;uniform vec4 w[4];vec3 mul(sampler2D s,vec3 c,vec2 p){vec3 r=c;for(int i=0;i<4;i++){r*=texture(s,p+w[i].xy).rgb*w[i].z+c.x;if(r.g>k)r=c;}return r*c[int(k)&1];}void main(){vec3 a=mul(t,vec3(1.),uv),b=mul(t,vec3(1.),uv.yx),c=mul(t,vec3(.25),uv+.1);o=vec4(a+b*c,1);}