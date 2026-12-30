#version 300 es
precision highp float;precision highp int;precision highp sampler3D;precision highp sampler2DArray;in vec2 uv;out vec4 o;
uniform sampler2D t[2];uniform int w;void main(){vec4 a;if(w==0){for(int i=0;i<4;i++)a+=texture(t[0],uv+float(i)*.1);}else{for(int i=0;i<4;i++)a+=textureLod(t[1],uv+float(i)*.1,float(i));}if(a.a>1.)a=vec4(1.,1.,1.,1.);o=a;}