shader_type spatial;
render_mode cull_disabled;
#include "res://relief.gdshaderinc"
uniform sampler2D cement:source_color,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D bitumen:source_color,repeat_enable,filter_linear_mipmap_anisotropic;
uniform float rain;
uniform float concreteGain = 0.65;
void fragment(){
 const float scanPaving = 1.0;
 // FORECOURT
 float film = rain*(.74-.23*dirt-.44*grain);
 ROUGHNESS = clamp(.84+.12*chips-film*.85,.09,.93);
 ALBEDO *= 1.-.18*film;
 NORMAL = grain_normal(VERTEX,NORMAL,grain*.00045*detail*(1.-film));
}
