shader_type spatial;
// Вологе око: куля радіуса 1, дивиться вздовж +z
uniform vec3 iris : source_color = vec3(.3,.15,.05);
uniform int pupil = 0;
uniform float size = .34;
uniform float big = .62;
uniform float glow = 0.;
varying vec3 lp;
float h(vec2 p){return fract(sin(dot(p,vec2(41.3,289.1)))*43758.5);}
float n(vec2 x){vec2 i=floor(x),f=fract(x);f=f*f*(3.-2.*f);return mix(mix(h(i),h(i+vec2(1,0)),f.x),mix(h(i+vec2(0,1)),h(i+vec2(1)),f.x),f.y);}
void vertex(){lp=normalize(VERTEX);}
void fragment(){
 vec3 q=normalize(lp);vec2 e=q.xy;float l=q.z>0.?length(e):2.;float aa=fwidth(l)+.01;float a=atan(e.y,e.x);
 vec3 v=normalize((inverse(MODEL_MATRIX)*INV_VIEW_MATRIX*vec4(0.,0.,0.,1.)).xyz);
 vec2 d=e-v.xy*.12*(1.-smoothstep(0.,big,l)); // райдужка трохи глибше за рогівку
 float ld=length(d);float ray=.5*n(vec2(a*14.,ld*5.))+.5*n(vec2(a*31.,ld*3.+7.));
 vec3 ic=iris*(.35+1.1*ray)*(.6+.8*smoothstep(-.7,.7,-e.y));ic*=1.-.85*smoothstep(big*.7,big,l);
 float ps=size*big;float pl=pupil==1?length(d*vec2(2.7,.7)):(pupil==2?length(d*vec2(.6,1.8)):ld);
 float hole=smoothstep(ps-aa,ps+aa*1.5,pl);ic*=mix(.02,1.,hole);
 float vein=smoothstep(.62,.8,n(vec2(a*9.,l*4.))*.6+n(vec2(a*23.+l*3.,l*9.))*.5)*smoothstep(big,1.1,l);
 vec3 wh=mix(vec3(.62,.57,.5),vec3(.42,.12,.08),clamp(smoothstep(.75,1.05,l)*.5+vein*.6,0.,1.));
 float w=smoothstep(big-aa,big+aa,l);
 ALBEDO=mix(ic,wh,w);ROUGHNESS=.07;SPECULAR=.6;EMISSION=ic*glow*(1.-w)*hole;
 CLEARCOAT=.6;CLEARCOAT_ROUGHNESS=.03;
}
