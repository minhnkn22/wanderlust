// Filter the browser's clearFinish pearl and bead scales in car metres.
uniform sampler2D surroundings : source_color,filter_linear_mipmap,repeat_enable;
uniform float daylight;
uniform float drizzle;
uniform vec3 pigment : source_color;
varying vec3 shell;

float finish_seed(vec2 p) {
	vec3 s = fract(p.xyx*.1031);
	s += dot(s,s.yzx+33.33);
	return fract((s.x+s.y)*s.z);
}
vec3 finish_bead(vec3 p) {
	vec2 st = (p.xz+p.y*vec2(.63,1.1))*78.;
	float visible = 1.-smoothstep(.26,.82,length(fwidth(st)));
	float n = finish_seed(floor(st));
	vec2 d = fract(st)-.17-.65*vec2(n,finish_seed(floor(st)+35.));
	d.y *= .78;
	float bead = visible*drizzle*(1.-smoothstep(.04,.19,length(d)))*smoothstep(.17,.47,n);
	return vec3(d,bead);
}
// The existing photographic coastal horizon supplements the native sky.
// It supplies far reflections only. Do not project daytime rooms at night.
vec3 horizon(vec3 ray, float blur) {
	vec2 uv = vec2(atan(ray.x,ray.z)/TAU+.5,asin(clamp(ray.y,-1.,1.))/PI+.5);
	float band = 1.-smoothstep(.06,.42,abs(ray.y));
	return textureLod(surroundings,uv,blur).rgb * (band*daylight*(1.-.72*drizzle));
}
