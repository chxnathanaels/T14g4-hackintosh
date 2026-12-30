#version 300 es
precision highp float;precision highp int;in vec2 uv;out vec4 o;
uniform sampler2D a,b,c;uniform int k;vec4 blk(sampler2D s,vec2 p,vec4 f){vec2 z=vec2(textureSize(s,0));vec4 r=f;for(int y=0;y<3;y++)for(int x=0;x<3;x++)r=min(r,texture(s,p+vec2(x,y)/z));return r;}void main(){vec4 r;if(k==0)r=blk(a,uv,vec4(1.));else if(k==1)r=blk(b,uv,vec4(1.));else r=blk(c,uv,vec4(1.));o=r;}