shader_type spatial;
render_mode cull_disabled;
uniform sampler2D cement:source_color,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D bitumen:source_color,repeat_enable,filter_linear_mipmap_anisotropic;
uniform float rain;
uniform float concreteGain = 0.65;
void fragment(){
 const float scanPaving = 1.0;
 // FORECOURT
 ROUGHNESS = .87 - rain*.52;
}
