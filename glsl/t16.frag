#version 300 es
precision highp float;precision highp int;precision highp sampler3D;precision highp sampler2DArray;in vec2 uv;out vec4 o;
uniform sampler2D t;uniform float s[25];uniform int n;void main(){vec2 p=1./vec2(textureSize(t,0));vec4 a=vec4(0);int k=0;for(int y=-2;y<=2;y++){for(int x=-2;x<=2;x++){a+=textureLod(t,uv+vec2(x,y)*p,0.)*s[k++];}}o=n>0?vec4(a.rgb,1):a;}