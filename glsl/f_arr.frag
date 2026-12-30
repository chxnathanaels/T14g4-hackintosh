precision highp float;varying vec2 uv;
uniform sampler2D t[4];uniform int n;void main(){vec4 s=vec4(1);for(int i=0;i<4;i++){if(i>=n)break;s*=texture2D(t[i],uv);}gl_FragColor=s;}