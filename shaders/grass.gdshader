shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
varying vec3 world_pos;
float hash(vec2 p){return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453);}
float noise(vec2 p){vec2 i=floor(p);vec2 f=fract(p);vec2 u=f*f*(3.0-2.0*f);return mix(mix(hash(i),hash(i+vec2(1,0)),u.x),mix(hash(i+vec2(0,1)),hash(i+vec2(1,1)),u.x),u.y);}
void vertex(){world_pos=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;}
void fragment(){
 vec2 p=world_pos.xz;
 float stripe=step(0.5,fract((p.y+52.5)/10.5));
 float fine=noise(p*125.0);float middle=noise(p*12.0);float broad=noise(p*0.8);
 vec3 light_grass=vec3(0.095,0.255,0.068);vec3 dark_grass=vec3(0.052,0.183,0.044);
 vec3 c=mix(dark_grass,light_grass,stripe);c*=0.80+0.20*fine+0.20*middle+0.15*broad;
 ALBEDO=c;ROUGHNESS=0.93;SPECULAR=0.14;
}
