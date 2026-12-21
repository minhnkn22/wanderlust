shader_type spatial;
render_mode cull_disabled,depth_draw_never;
#include "res://window_edge.gdshaderinc"
#include "res://finish.gdshaderinc"
uniform bool side;
uniform bool moving;
void vertex() { shell=VERTEX; }
void fragment() {
	// Baked Juniper greenhouse in metres, before the door hinge turns.
	float edge=window_edge(shell.z);
	vec3 drop=finish_bead(shell+vec3(0.,moving?window_drop():0.,0.));
	if (moving && shell.y>edge) discard;
	float rim=moving?smoothstep(edge-.006,edge-.002,shell.y):0.;
	float q=side?shell.z-.285:shell.z+.366;
	float aft=smoothstep(-.026,.026,q);
	float roof=side?0.:aft*(1.-smoothstep(1.236,1.263,shell.z));
	float frit=side?1.-smoothstep(.012,.055,abs(q)):
		max(1.-smoothstep(.035,.072,abs(q)),smoothstep(.924,.946,abs(shell.x)/.8));
	if (!side) {
		frit=max(frit,1.-smoothstep(.024,.052,abs(shell.z-1.25)));
		frit=max(frit,1.-smoothstep(-1.31,-1.24,shell.z));
	}
	NORMAL=normalize(NORMAL+vec3(drop.xy*drop.z*1.4,0.));
	float grazing=pow(1.-clamp(dot(NORMAL,VIEW),0.,1.),4.);
	vec3 ray=mat3(INV_VIEW_MATRIX)*reflect(-VIEW,NORMAL);
	ALBEDO=mix(.38*pigment*(1.31-.48*aft),vec3(.009,.012,.014),frit);
	METALLIC=.04;
	ROUGHNESS=mix(.095,.055,drizzle)+.18*frit;
	SPECULAR=.92;
	EMISSION=horizon(ray,1.3)*(.105+.20*grazing)*(1.-.75*frit)+rim*vec3(.11,.155,.154);
	ALPHA=mix(clamp(mix(.512,.815,aft)+.135*roof+.32*grazing+.19*drop.z,.12,1.),1.,max(frit,rim));
}
