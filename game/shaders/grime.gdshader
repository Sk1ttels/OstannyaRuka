shader_type spatial;
// Усі поверхні кімнати. kind: 0 брудна стіна, 1 дерево, 2 тканина, 3 сукно, 4 шпалери, 5 шкіра, 6 хутро, 7 гладке
uniform int kind = 0;
uniform vec3 col : source_color = vec3(.4);
uniform vec3 rust : source_color = vec3(.2,.08,.03);
uniform float amount = .5;
uniform float tile = 0.0;
uniform float metal = 0.0;
uniform float rough = .8;
uniform vec3 glow : source_color = vec3(0.);
uniform bool local = false;   // рухомі речі: візерунок їде разом із ними
varying vec3 wp; varying vec3 wn;
float h(vec3 p){p=fract(p*.3183+.1);p*=17.;return fract(p.x*p.y*p.z*(p.x+p.y+p.z));}
float n(vec3 x){vec3 i=floor(x),f=fract(x);f=f*f*(3.-2.*f);
 return mix(mix(mix(h(i),h(i+vec3(1,0,0)),f.x),mix(h(i+vec3(0,1,0)),h(i+vec3(1,1,0)),f.x),f.y),
 mix(mix(h(i+vec3(0,0,1)),h(i+vec3(1,0,1)),f.x),mix(h(i+vec3(0,1,1)),h(i+vec3(1)),f.x),f.y),f.z);}
float fbm(vec3 p){return n(p)*.5+n(p*2.1+3.)*.27+n(p*4.3+7.)*.15+n(p*8.7)*.08;}
void vertex(){
 if(local){wp=VERTEX*vec3(length(MODEL_MATRIX[0].xyz),length(MODEL_MATRIX[1].xyz),length(MODEL_MATRIX[2].xyz))+vec3(20.);wn=NORMAL;}
 else{wp=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz+vec3(20.);wn=normalize((MODEL_MATRIX*vec4(NORMAL,0.)).xyz);}
}
void fragment(){
 vec3 p=wp;vec3 c=col;float r=rough;float m=0.;float ht=0.;
 vec2 q=abs(wn.y)>.6?p.xz:(abs(wn.x)>abs(wn.z)?p.zy:p.xy);
 float big=fbm(p*1.7);
 if(kind==0){
  float drip=n(vec3(p.x*9.,p.y*.9,p.z*9.));
  m=smoothstep(.62-amount*.3,.8-amount*.2,big*.72+drip*.35);
  c=mix(col*(.72+.45*fbm(p*14.)),rust*(.6+.9*fbm(p*17.)),m);
  ht=fbm(p*30.)*.0016+m*.0012;
  if(tile>0.){vec2 g=fract(q/tile);float e=min(min(g.x,1.-g.x),min(g.y,1.-g.y))*tile;
   c*=.82+.3*h(vec3(floor(q/tile),3.));float s=smoothstep(.002,.009,e);c*=mix(.3,1.,s);ht+=s*.003;r=mix(1.,r,s);}
 }else if(kind==1){
  float w=tile>0.?floor(q.x/tile):0.;float gx=tile>0.?fract(q.x/tile):.5;
  float gr=fbm(vec3(q.x*38.+w*7.3,q.y*2.2+w*3.1,w+p.z*(tile>0.?0.:3.)));
  float ring=.5+.5*sin((q.x*24.+fbm(vec3(q*vec2(5.,1.1),w))*9.)*2.);
  c=mix(rust,col,.25+.55*gr+.25*ring)*(.8+.35*h(vec3(w,2.,5.)));
  c*=1.-.35*smoothstep(.5,.75,big)*amount*2.;
  ht=gr*.0012;r=rough+.25*gr-.1;
  if(tile>0.){float s=smoothstep(.0,.004,min(gx,1.-gx)*tile);c*=mix(.2,1.,s);ht+=s*.003;}
 }else if(kind==2){
  vec2 u=q*430.;float wv=sin(u.x)*sin(u.y);
  c=col*(.8+.25*fbm(p*9.))*(1.+.12*wv);ht=wv*.00025+fbm(p*vec3(9.,3.,9.))*.006;r=.95;
 }else if(kind==3){
  float f=n(p*420.)*.6+n(p*190.)*.4;
  c=mix(col,rust,smoothstep(.55,.85,big)*amount)*(.82+.32*f);ht=f*.0006;r=1.;
 }else if(kind==4){
  vec2 u=q*vec2(5.2,3.9);u.x+=.5*mod(floor(u.y),2.);vec2 g=fract(u)-.5;
  float a=atan(g.y,g.x);float d=length(g*vec2(1.25,1.));
  float leaf=smoothstep(.02,-.02,d-.26-.12*cos(a*4.)*(1.-.4*cos(a*2.)))-smoothstep(.02,-.02,d-.13-.05*cos(a*6.));
  float st=smoothstep(.46,.48,abs(fract(q.x*5.2*.5)-.5));
  c=mix(col,rust,clamp(leaf*.75+st*.5,0.,1.))*(.75+.4*fbm(p*5.));
  float damp=smoothstep(.5,.75,fbm(vec3(p.x*1.4,p.y*.7,p.z*1.4)));c*=1.-amount*damp;
  ht=leaf*.0009+fbm(p*22.)*.001;r=.85-.2*leaf;
 }else if(kind==5){
  float f=fbm(p*48.);float cr=abs(n(p*21.)-.5)*2.;
  c=mix(rust,col,smoothstep(.05,.5,cr)*.5+.5*f+.15);ht=f*.0014+smoothstep(0.,.25,cr)*.0012;r=rough+.25*(1.-f);
 }else if(kind==6){
  float f=n(vec3(p.x*230.,p.y*50.,p.z*230.));float l=fbm(p*16.);
  c=mix(rust,col,.25+.5*f+.4*l);ht=f*.0016+l*.004;r=.95;
 }else{c=col*(.92+.16*fbm(p*26.));ht=fbm(p*60.)*.0003;}
 vec3 dx=dFdx(VERTEX),dy=dFdy(VERTEX);vec3 r1=cross(dy,NORMAL),r2=cross(NORMAL,dx);float det=dot(dx,r1);
 vec3 gd=sign(det)*(dFdx(ht)*r1+dFdy(ht)*r2);
 float far=smoothstep(4.5,1.5,length(VERTEX));
 vec3 nn=abs(det)*NORMAL-gd*far;if(dot(nn,nn)>1e-22)NORMAL=normalize(nn);
 ALBEDO=c;METALLIC=metal*(1.-m);ROUGHNESS=clamp(mix(r,.95,m),.05,1.);SPECULAR=.45;EMISSION=glow;
 if(kind==6||kind==2||kind==3){RIM=.35;RIM_TINT=.6;}
}
