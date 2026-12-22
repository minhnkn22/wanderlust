shader_type spatial;
render_mode cull_disabled;
#include "res://finish.gdshaderinc"
void vertex() { shell=VERTEX; }
void fragment() {
	vec2 grain=(shell.xy+shell.z*vec2(.47,.82))*240.;
	float visible=1.-smoothstep(.65,1.65,length(fwidth(grain)));
	float pearl=finish_seed(floor(grain))-.5;
	vec3 drop=finish_bead(shell);
	NORMAL=normalize(NORMAL+vec3(drop.xy*drop.z*1.4,0.));
	float grazing=pow(1.-clamp(dot(NORMAL,VIEW),0.,1.),4.);
	vec3 ray=mat3(INV_VIEW_MATRIX)*reflect(-VIEW,NORMAL);
	ALBEDO=pigment*(.69+.075*pearl*visible*(1.-drizzle))*(1.-.33*drop.z);
	METALLIC=.21;
	ROUGHNESS=.23;
	CLEARCOAT=1.;
	CLEARCOAT_ROUGHNESS=mix(.09,.045,drizzle);
	EMISSION=horizon(ray,mix(2.5,1.5,drizzle))*(.064+.32*grazing+.058*drizzle);
}
