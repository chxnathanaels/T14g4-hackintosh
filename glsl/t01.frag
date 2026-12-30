precision highp float;varying vec2 uv;
uniform sampler2D t[2];void main(){gl_FragColor=mix(texture2D(t[0],uv),texture2D(t[1],uv),.5);}