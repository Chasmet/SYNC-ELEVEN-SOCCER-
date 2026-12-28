shader_type spatial;
render_mode cull_disabled;
uniform vec4 original_tint : source_color = vec4(1.0);
uniform sampler2D identity_atlas : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D cloth_mask : filter_nearest, repeat_disable;
uniform sampler2D decal_coords : filter_nearest, repeat_disable;
uniform sampler2D decals : source_color, filter_linear, repeat_disable;
uniform vec4 shirt : source_color = vec4(0.016,0.306,0.341,1.0);
uniform vec4 shorts : source_color = vec4(0.016,0.20,0.235,1.0);
uniform vec4 socks : source_color = vec4(0.016,0.306,0.341,1.0);
uniform vec4 trim : source_color = vec4(0.02,0.141,0.169,1.0);
uniform vec4 accent : source_color = vec4(0.945,0.741,0.396,1.0);
uniform vec4 boots : source_color = vec4(0.075,0.12,0.13,1.0);
uniform vec4 studs : source_color = vec4(0.945,0.741,0.396,1.0);
uniform vec4 lettering : source_color = vec4(0.965,0.945,0.871,1.0);
void fragment() {
 vec3 base=texture(identity_atlas, UV).rgb * original_tint.rgb;
 vec3 m=texture(cloth_mask,UV).rgb;
 int k=int(floor(m.r*255.0/28.0+0.5));
 float shade=clamp(m.g*255.0/150.0,0.0,1.7);
 vec3 tint=base;
 if(k==1) tint=shirt.rgb*shade;
 if(k==2) tint=shorts.rgb*shade;
 if(k==3) tint=socks.rgb*shade;
 if(k==4) tint=trim.rgb*shade;
 if(k==5) tint=accent.rgb*shade;
 if(k==6) tint=boots.rgb*shade;
 if(k==7) tint=studs.rgb*shade;
 if(k>0) base=tint;
 vec3 uv_info=texture(decal_coords, UV).rgb;
 if(uv_info.b>.2 && k>0) {
  vec4 d=texture(decals,uv_info.rg);
  vec3 c=uv_info.b<0.6?lettering.rgb:d.rgb;
  base=mix(base,c,d.a);
 }
 ALBEDO=base;
 METALLIC=0.0; ROUGHNESS=0.68;
}
