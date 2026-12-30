precision highp float;varying vec2 uv;
vec3 toH(vec3 c){float a=max(max(c.r,c.g),c.b),b=min(min(c.r,c.g),c.b),l=(a+b)/2.;vec3 h=vec3(0,0,l);if(a!=b){float d=a-b;h.y=l>.5?d/(2.-a-b):d/(a+b);if(a==c.r)h.x=(c.g-c.b)/d+(c.g<c.b?6.:0.);else if(a==c.g)h.x=(c.b-c.r)/d+2.;else h.x=(c.r-c.g)/d+4.;h.x/=6.;}return h;}
float hu(float p,float q,float t){if(t<0.)t+=1.;if(t>1.)t-=1.;if(t<1./6.)return p+(q-p)*6.*t;if(t<.5)return q;if(t<2./3.)return p+(q-p)*(2./3.-t)*6.;return p;}
vec3 fromH(vec3 h){if(h.y==0.)return vec3(h.z);float q=h.z<.5?h.z*(1.+h.y):h.z+h.y-h.z*h.y,p=2.*h.z-q;return vec3(hu(p,q,h.x+1./3.),hu(p,q,h.x),hu(p,q,h.x-1./3.));}
uniform sampler2D t;uniform vec3 a;void main(){vec4 q=texture2D(t,uv);vec3 h=toH(q.rgb);h.x=fract(h.x+a.x);h.y*=a.y;h.z+=a.z;gl_FragColor=vec4(fromH(h),q.a);}