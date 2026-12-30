#version 300 es
precision highp float;precision highp int;in vec2 uv;out vec4 o;
vec4 fx(sampler2D s,vec2 p,vec3 a,vec3 b,float k){vec4 c=texture(s,p);vec3 q=c.rgb;for(int i=0;i<5;i++){vec4 d=texture(s,p+float(i)*k);if(d.a<.01)continue;q=mix(q,d.rgb*a+b,d.a);if(q.r>1.5)break;}q=pow(max(q,vec3(0)),a);q=q/(q+b+1e-3);return vec4(q,c.a);}
uniform sampler2D t[4];uniform float k;uniform int n;void main(){vec4 a=vec4(1);if(n>0)a*=fx(t[0],uv,vec3(1.),vec3(0.),k);if(n>1)a*=fx(t[1],uv,vec3(1.),vec3(.5),k);if(n>2)a*=fx(t[2],uv*2.,vec3(2.),vec3(1.),k);o=a;}