#version 300 es
precision highp float;in vec2 v;out vec4 o;uniform sampler2D t[4];uniform float k;void main(){o=texture(t[0],v)*k;}