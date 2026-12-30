shader_type spatial;
// Фішка: смужки по краю, кільце й вкладка зверху
uniform vec3 col : source_color = vec3(.6,.1,.1);
uniform vec3 mark : source_color = vec3(.92,.88,.78);
varying vec3 p; varying vec3 nn;
void vertex(){p=VERTEX;nn=NORMAL;}
void fragment(){
 float a=atan(p.z,p.x);float rr=length(p.xz)/.034;
 float seg=smoothstep(.72,.78,cos(a*6.));
 vec3 c=col;
 if(abs(nn.y)<.5)c=mix(col,mark,seg);
 else{c=mix(c,mark,seg*step(.74,rr));c=mix(c,col*.55,smoothstep(.7,.72,rr)*smoothstep(.77,.75,rr));
  c=mix(c,mark*.9,smoothstep(.5,.48,rr));c=mix(c,col*.8,smoothstep(.36,.34,rr)*(.5+.5*step(0.,cos(a*4.))));}
 ALBEDO=c*.85;ROUGHNESS=.42;SPECULAR=.5;
}
