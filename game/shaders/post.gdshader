shader_type canvas_item;
// pixel=1: старий піксельний вигляд, 0: чітка картинка
uniform float dark = 0.0;
uniform float pixel = 0.0;
float bayer(ivec2 p){int m[16]=int[](0,8,2,10,12,4,14,6,3,11,1,9,15,7,13,5);return (float(m[(p.y%4)*4+p.x%4])+.5)/16.-.5;}
void fragment(){
 vec2 s=vec2(textureSize(TEXTURE,0));ivec2 px=ivec2(UV*s);vec2 v=UV-.5;
 vec3 c;
 if(pixel>.5)c=texture(TEXTURE,UV).rgb;
 else{vec2 o=v*dot(v,v)*.004;c=vec3(texture(TEXTURE,UV+o).r,texture(TEXTURE,UV).g,texture(TEXTURE,UV-o).b);}
 float g=fract(sin(dot(vec2(px),vec2(12.99,78.2))+floor(TIME*18.))*43758.5);
 c+=(g-.5)*.02;
 if(pixel>.5)c=floor(c*36.+.5+bayer(px)*.9)/36.;
 c=mix(c,c*c*(3.-2.*c),.25);
 c*=1.-dot(v,v)*.85;
 COLOR=vec4(c*(1.-dark),1.);
}
