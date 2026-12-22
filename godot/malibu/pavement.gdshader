shader_type spatial;
render_mode cull_disabled;
#include "res://relief.gdshaderinc"
#include "res://addons/anka_world/environment/field.gdshaderinc"
uniform sampler2D aggregate : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D binder : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform float rain;
uniform bool paint;
varying vec2 metres;
varying float altitude;
void vertex(){
	vec3 place = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	metres = place.xz;
	altitude = place.y;
}
void fragment(){
	// Painted lines share the film with the asphalt beneath them, even across tile seams.
	vec2 st = mat2(vec2(.8,.6),vec2(-.6,.8))*metres;
	float gravel = texture(binder,st*.53).r;
	float patch = mix(texture(binder,metres*.066,2.).r,texture(binder,st*.17,1.).r,.35);
	float film = rain * (.34 + .66*(1.-smoothstep(.045,.14,patch+.045*(gravel-.09))));
	float grit = clamp((gravel-.09)*3.,-.24,.34);
	vec3 dry = paint ? COLOR.rgb : texture(aggregate,UV).rgb*vec3(.53,.538,.544);
	ALBEDO = dry*(.95+grit*.24)*(1.-.32*rain-.21*film);
	ROUGHNESS = mix(clamp(.83+grit*.32,.68,.95),.115,film);
	SPECULAR = mix(.27,.48,film);
	// A filtered height slope in screen space, attenuated before subpixel grain shimmers.
	NORMAL = grain_normal(VERTEX,NORMAL,gravel*.002*(1.-film)*(1.-smoothstep(8.,38.,length(VERTEX))));
	vec4 env = anka_field(vec3(metres.x,altitude,metres.y));
	vec2 cover = anka_field_occlusion(env.x,env.y);
	AO = cover.x;
	AO_LIGHT_AFFECT = cover.y;
}
