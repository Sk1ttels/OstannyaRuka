shader_type spatial;
// Персонажі. COLOR: колір і шорсткість; UV.x: 1 хутро, 0 шкіра, -1 тканина; UV.y: 1 світиться, <0 метал
uniform float fine = 1.;    // масштаб дрібного візерунка: голова ліпиться завбільшки 1
uniform float shell = 0.;   // шар хутра 0..1
varying float fk; varying vec3 lp; varying vec3 ln;
float h(vec3 p){p=fract(p*.3183+.1);p*=17.;return fract(p.x*p.y*p.z*(p.x+p.y+p.z));}
float n(vec3 x){vec3 i=floor(x),f=fract(x);f=f*f*(3.-2.*f);
 return mix(mix(mix(h(i),h(i+vec3(1,0,0)),f.x),mix(h(i+vec3(0,1,0)),h(i+vec3(1,1,0)),f.x),f.y),
 mix(mix(h(i+vec3(0,0,1)),h(i+vec3(1,0,1)),f.x),mix(h(i+vec3(0,1,1)),h(i+vec3(1)),f.x),f.y),f.z);}
void vertex(){lp=VERTEX/fine+vec3(9.);ln=NORMAL;
 if(shell>0.){float k=smoothstep(.4,.8,UV.x)*smoothstep(1.15,2.,length(UV2));if(fine>.9)k*=mix(1.,.3,smoothstep(.18,.42,VERTEX.z));fk=k;VERTEX+=(NORMAL*shell+vec3(0.,-.45*shell*shell,0.))*.015*fine*k*(.6+.7*n(VERTEX/fine*14.));}}
void fragment(){
 vec3 c=pow(clamp(COLOR.rgb,0.,1.),vec3(2.2));float fur=smoothstep(.35,.75,UV.x),cl=smoothstep(-.35,-.75,UV.x),ey=smoothstep(.45,.55,UV.y),me=clamp(-UV.y,0.,1.);
 float r=clamp(COLOR.a,0.,1.),ht=0.;vec3 em=vec3(0.);
 vec3 p=lp;float px=length(fwidth(p));float f1=smoothstep(.006,.0015,px),f2=smoothstep(.012,.003,px); // дрібне гасне, коли менше за піксель
 if(fur>.01){ // пасма вздовж шерсті
  vec3 q=p+.012*vec3(n(p*30.),n(p*30.+5.),n(p*30.+9.));
  float a=n(q*vec3(330.,60.,330.)),b=n(q*vec3(150.,28.,150.)+3.),e=n(p*42.);
  float s=a*.45+b*.55;c*=mix(1.,.5+.75*s+.35*e,fur);ht+=fur*(s*.0016*f1+e*.0012*f2);r=mix(r,.72+.2*s,fur);
 }
 if(shell>0.){vec3 q=p+.01*vec3(n(p*24.),n(p*24.+5.),n(p*24.+9.));float a=n(q*vec3(170.,95.,170.));if(fk<.06||a<.12+shell*.56)discard;c*=.82+.3*shell;ht=0.;}
 if(cl>.01){
  vec3 an=abs(ln);vec2 q=an.y>.7?p.xz:(an.x>an.z?p.zy:p.xy);
  float w=sin(q.x*2100.+sin(q.y*1050.)*1.2)*sin(q.y*2100.);float f=n(p*260.);
  c=mix(c,c*1.3/(1.+1.1*c)+.006,cl); // темне світлішає, біле не вигорає
  c*=mix(1.,.86+.22*f+.10*w*f1*f1,cl);ht+=cl*(w*.00012*f1*f1+f*.0004*f1);
 }
 float sk=(1.-fur)*(1.-cl)*(1.-ey)*(1.-me);
 if(sk>.01){float a=n(p*310.),b=n(p*120.);c*=mix(1.,.88+.14*b+.1*a,sk);ht+=sk*(a*.0003*f1+b*.0005*f2);r+=sk*(.14*b-.05);}
 if(me>.01){float a=n(p*vec3(90.,400.,90.));r+=me*(.12*a-.03);c*=1.-.15*me*a;}
 em=c*ey*3.;
 vec3 dx=dFdx(VERTEX),dy=dFdy(VERTEX);vec3 r1=cross(dy,NORMAL),r2=cross(NORMAL,dx);float det=dot(dx,r1);
 vec3 gd=sign(det)*(dFdx(ht)*r1+dFdy(ht)*r2);vec3 nn=abs(det)*NORMAL-gd;if(dot(nn,nn)>1e-22)NORMAL=normalize(nn); // на ребрах трикутників буває нуль
 ALBEDO=c;ROUGHNESS=clamp(r,.04,1.);METALLIC=me*.9;SPECULAR=mix(.5,.25,max(fur,cl));EMISSION=em;
 RIM=(shell>0.?.12:.4)*max(fur,cl*.5);RIM_TINT=.7;
 BACKLIGHT=c*sk*.25;
}
