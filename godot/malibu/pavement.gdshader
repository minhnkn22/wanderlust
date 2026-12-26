shader_type spatial;
render_mode cull_disabled;
// The highway and its paint. How light it is where comes off a photograph of the road itself (regions/malibu_road), its stones out of a scan.
#include "res://relief.gdshaderinc"
#include "res://addons/anka_world/environment/field.gdshaderinc"
#include "res://addons/anka_world/streets/worn.gdshaderinc"
// The same rain that lies on the yards and the car park beside it.
#include "res://addons/anka_world/weather/wet.gdshaderinc"
uniform sampler2D aggregate : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D binder : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
// Worn asphalt in the lanes. Paint is some 2.4 times as light in the photograph, the pavement twice.
uniform vec3 lanes = vec3(.115,.1145,.112);
// The scan's own mean, and the metres it covers.
uniform vec3 mean = vec3(.2944,.2199,.1646);
uniform float metresWide = 2.35;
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
	float grit = clamp((gravel-.09)*3.,-.24,.34);
	// UV is metres along the road and metres to the left of its middle.
	float worn = anka_worn(UV);
	vec3 dry;
	if(paint) {
		// Thermoplastic, worn off the stones that stand highest, greyer where many drive.
		float thin = smoothstep(.02,.3,grit+.35*(texture(binder,metres*.31).r-.1)+.12*(1.-worn));
		dry = mix(COLOR.rgb*mix(1.,worn,.45)*.86, lanes*worn*1.15, .55*thin);
	} else {
		// Two layings, so that it does not repeat. It holds no cracks: the real ones are in the photograph.
		vec3 stones = mix(texture(aggregate,metres/metresWide).rgb,texture(aggregate,st/(metresWide*1.37)+.31).rgb,smoothstep(.07,.13,texture(binder,metres*.043,1.).r))/mean;
		stones = mix(vec3(dot(stones,vec3(.2126,.7152,.0722))),stones,.45);
		dry = lanes*worn*mix(vec3(1.),clamp(stones,.3,2.6),.85);
	}
	vec3 colour = dry*(.95+grit*.24);
	float rough = clamp(.83+grit*.32-.12*(1.-worn),.62,.95);
	float shine = .27;
	vec2 water = anka_wet_water(vec3(metres.x,altitude,metres.y),vec3(0.,1.,0.),clamp(.5+(gravel-.09)*4.,0.,1.));
	anka_wet_look(water,colour,rough,shine);
	ALBEDO = colour;
	ROUGHNESS = rough;
	SPECULAR = shine;
	// A filtered height slope in screen space, attenuated before subpixel grain shimmers.
	NORMAL = grain_normal(VERTEX,NORMAL,gravel*.002*(1.-water.x*.6)*(1.-water.y)*(1.-smoothstep(8.,38.,length(VERTEX))));
	if(falling>0. && water.y>.05 && length(VERTEX)<16.) {
		vec2 ring = anka_wet_rings(metres)*water.y*(1.-smoothstep(8.,16.,length(VERTEX)))*.35;
		NORMAL = normalize(NORMAL-(VIEW_MATRIX*vec4(ring.x,0.,ring.y,0.)).xyz*.5);
	}
	vec4 env = anka_field(vec3(metres.x,altitude,metres.y));
	vec2 cover = anka_field_occlusion(env.x,env.y);
	AO = cover.x;
	AO_LIGHT_AFFECT = cover.y;
}
