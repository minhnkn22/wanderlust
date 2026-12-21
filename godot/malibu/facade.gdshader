shader_type spatial;
render_mode cull_disabled;
uniform sampler2D roomA : source_color,filter_linear_mipmap,repeat_enable;
uniform sampler2D roomB : source_color,filter_linear_mipmap,repeat_enable;
uniform sampler2D surroundings : source_color,filter_linear_mipmap,repeat_enable;
uniform vec3 windowSun;
uniform float night;
uniform float rain;
// Above a half, each pane takes its own angle, the renderer's own sky
// reflection and the daylight balance from the architecture module.
uniform float pane_optics = 0.;
varying vec2 corner;
varying flat float pane;
#include "res://addons/anka_world/architecture/pane.gdshaderinc"

vec2 sphereUv(vec3 dir){
	return vec2(atan(dir.x,dir.z)/TAU+.5,asin(clamp(dir.y,-1.,1.))/PI+.5);
}
// ROOM
void vertex(){
	// Original Batch.quad order survives glTF winding reversal via the index buffer.
	int k=VERTEX_ID%6;
	corner=vec2(k==2 || k>=4 ? 1. : 0., k==1 || k==2 || k==4 ? 1. : 0.);
	pane=fract(float(VERTEX_ID/6)*.618034+.27);
}
void fragment(){
	vec2 dx=dFdx(corner), dy=dFdy(corner);
	float det=dx.x*dy.y-dx.y*dy.x;
	float inv=sign(det)/max(1e-10,abs(det));
	vec3 u=mat3(INV_VIEW_MATRIX)*(dFdx(VERTEX)*dy.y-dFdy(VERTEX)*dx.y)*inv;
	vec3 v=mat3(INV_VIEW_MATRIX)*(dFdy(VERTEX)*dx.x-dFdx(VERTEX)*dy.x)*inv;
	bool swap=abs(u.y)>abs(v.y);
	vec3 across=swap?v:u, upright=swap?u:v;
	vec2 size=vec2(length(across),length(upright));
	vec3 n=normalize(mat3(INV_VIEW_MATRIX)*NORMAL);
	vec3 eye=normalize(mat3(INV_VIEW_MATRIX)*VIEW);
	n=faceforward(n,-eye,n);
	vec2 uv=.5+((swap?corner.yx:corner)-.5)*sign(vec2(dot(across,vec3(n.z,0.,-n.x)),upright.y));
	float footprint=max(length(dx),length(dy));
	vec3 axis=across/max(.001,size.x);
	float variant=COLOR.r;
	ALBEDO=vec3(.033,.043,.052);
	ROUGHNESS=.43;
	SPECULAR=.32;
	if(UV.y>.32 && abs(upright.y)>.38 && size.x>.32 && abs(n.y)<.24){
		float lit=smoothstep(.51,.54,variant);
		vec3 face=n;
		if(pane_optics>.5){
			face=anka_pane_normal(n,axis,upright/max(.001,size.y),(uv-.5)*size,pane);
			NORMAL=normalize(mat3(VIEW_MATRIX)*face);
		}
		vec3 inside=mix(vec3(.052,.086,.121),vec3(.008,.011,.019)+vec3(.31,.156,.062)*lit,night);
		if(footprint<.16){
			float side=sign(dot(axis,vec3(n.z,0.,-n.x)));
			vec2 opening=vec2(UV.y,size.y);
			vec2 room_uv=vec2(.5+side*UV.x/UV.y,uv.y);
			vec3 detail=streetWindow(room_uv,opening,eye,face,variant,night,footprint,false);
			inside=mix(detail,inside,smoothstep(.055,.16,footprint));
		}
		// Anodised return, compressed seal and a bright lip at the sill.
		vec2 edge=min(uv,1.-uv)*size;
		float d=min(edge.x,edge.y);
		float aa=clamp(.5*footprint*min(size.x,size.y),.001,.12);
		float glass=smoothstep(.038-aa,.038+aa,d);
		float metal=1.-smoothstep(.024-aa,.024+aa,d);
		float sill=1.-smoothstep(.007,.017+aa,uv.y*size.y);
		float fade=1.-smoothstep(.02,.10,footprint);
		glass=mix(1.,glass,fade);
		ALBEDO=mix(vec3(.007)+vec3(.054,.058,.06)*metal+vec3(.12)*sill,vec3(.01,.014,.018),glass);
		METALLIC=.45*metal*fade;
		ROUGHNESS=mix(.44,.16+.035*variant+.06*rain,glass);
		SPECULAR=mix(.36,.21,glass);
		if(pane_optics>.5){
			// Clean coated glass mirrors the sky the renderer already has.
			// Below the horizon that sky is empty, so the far panorama
			// stands in there (anka_pane_view in the room function).
			float up=smoothstep(-.02,.18,reflect(-eye,face).y);
			ROUGHNESS=mix(.44,.045+.02*variant+.1*rain,glass);
			SPECULAR=mix(.36,.79*up,glass);
		}
		EMISSION=inside*glass*mix(.38,.78,night)*(1.-.29*rain);
	}
}
