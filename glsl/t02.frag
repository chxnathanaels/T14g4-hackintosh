precision highp float;varying vec2 uv;
uniform sampler2D t[2];uniform float k;vec4 f(sampler2D s,vec2 p){return texture2D(s,p)*k;}void main(){gl_FragColor=f(t[0],uv)+f(t[1],uv*.5);}