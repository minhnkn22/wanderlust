shader_type spatial;
render_mode cull_disabled;
uniform sampler2D sand : source_color,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D stone : source_color,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D grass : source_color,repeat_enable,filter_linear_mipmap_anisotropic;
varying vec3 world;
varying vec3 up;
void vertex(){
 world = (MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
 up = MODEL_NORMAL_MATRIX*NORMAL;
}
void fragment(){
 vec2 q=world.xz;
 float tide = UV.y + 0.42*sin(q.x*0.43+q.y*0.28+TIME*1.1);
 float shore = smoothstep(-25.,-10.,UV.x)*(1.-smoothstep(0.4,3.8,world.y));
 float beach = (1.-smoothstep(-16.,-7.,UV.x))*(1.-smoothstep(0.5,4.,world.y));
 vec3 dry=texture(sand,q*0.27).rgb*vec3(1.29,1.32,1.37);
 vec3 rock=texture(stone,(q+world.y*vec2(.28,.11))*.074).rgb;
 vec3 scrub=texture(grass,q*.063).rgb*vec3(1.15,1.22,.95);
 float grade=smoothstep(.58,.96,abs(normalize(up).y));
 vec3 dirt=mix(rock*1.3,scrub,grade);
 dirt=mix(dirt,dry*.73,shore*.62);
 float wet=smoothstep(-7.5,-2.0,tide);
 ALBEDO=mix(dirt,mix(rock,dry*(1.-wet*.66),grade),beach);
 ROUGHNESS=mix(.96,.31,wet*beach);
}
