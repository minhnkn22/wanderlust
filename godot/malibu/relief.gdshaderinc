// Surface gradient of a scan height in metres. Both position and normal
// are in view space. Never divide by a vanishing projected triangle area.
vec3 grain_normal(vec3 p, vec3 n, float height_m) {
	vec3 dx = dFdx(p), dy = dFdy(p);
	vec3 u = cross(dy,n), v = cross(n,dx);
	float det = dot(dx,u);
	vec3 slope = (u*dFdx(height_m)+v*dFdy(height_m))*sign(det)/max(abs(det),1e-10);
	return normalize(n-slope/max(1.,length(slope)*3.));
}
