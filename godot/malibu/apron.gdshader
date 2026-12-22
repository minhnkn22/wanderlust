shader_type spatial;
render_mode cull_disabled;
#include "res://relief.gdshaderinc"
#include "res://addons/anka_world/environment/field.gdshaderinc"
#include "res://addons/anka_world/environment/bounce.gdshaderinc"
uniform sampler2D cement:source_color,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D bitumen:source_color,repeat_enable,filter_linear_mipmap_anisotropic;
uniform float rain;
uniform float concreteGain = 0.65;
varying vec3 place;
void vertex(){
 place = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}
void fragment(){
 const float scanPaving = 1.0;
 // FORECOURT
 float film = rain*(.74-.23*dirt-.44*grain);
 ROUGHNESS = clamp(.84+.12*chips-film*.85,.09,.93);
 ALBEDO *= 1.-.18*film;
 NORMAL = grain_normal(VERTEX,NORMAL,grain*.00045*detail*(1.-film));
 vec4 env = anka_field(place);
 vec2 cover = anka_field_occlusion(env.x,env.y);
 AO = cover.x;
 AO_LIGHT_AFFECT = cover.y;
 vec3 up = (INV_VIEW_MATRIX*vec4(NORMAL,0.)).xyz;
 AnkaBounce near = anka_bounce_at(place,up);
 IRRADIANCE = vec4(anka_bounce_light(near,up),near.weight);
 RADIANCE = vec4(anka_bounce_light(near,reflect(-(INV_VIEW_MATRIX*vec4(VIEW,0.)).xyz,up)),near.weight);
 AO = mix(AO,1.,near.weight);
}
