#version 300 es
precision highp float;precision highp int;in vec2 uv;out vec4 o;
uniform sampler2D t[2];uniform int r,m;vec4 at(sampler2D s,ivec2 p,int l){ivec2 z=textureSize(s,l);return texelFetch(s,min(p,z-1),l);}void main(){ivec2 p=ivec2(gl_FragCoord.xy);vec4 a=vec4(1);for(int i=0;i<r;i++){if(m==0)a*=at(t[0],p+i,0);else a*=at(t[1],p-i,i);}o=a;}