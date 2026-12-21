uniform sampler2D groundSurvey : source_color, filter_linear_mipmap, repeat_disable;
uniform vec4 surveyRect;
uniform vec4 surveyFade;
uniform vec2 surveyStrength;

vec3 mappedHills(vec3 base, vec2 xz, vec2 dx, vec2 dy, float inland, float distance_m, vec3 sage, vec3 granite){
	if(surveyStrength.y<=0. || inland<=surveyFade.x) return base;
	vec2 grid=(xz-surveyRect.xy)/surveyRect.zw;
	vec2 border=min(grid,1.-grid)*abs(surveyRect.zw);
	float weight=smoothstep(0.,16.,min(border.x,border.y));
	if(weight<=0.) return base;
	// The first and last measurements lie at texel centres, not image edges.
	vec2 texels=vec2(textureSize(groundSurvey,0));
	vec2 scale=(texels-1.)/texels;
	vec2 uv=grid*scale+.5/texels;
	vec2 slope=scale/surveyRect.zw;
	vec3 survey=textureGrad(groundSurvey,uv,dx*slope,dy*slope).rgb;
	// PHOTO_RESPONSE
	weight*=smoothstep(surveyFade.x,surveyFade.y,inland);
	weight*=mix(surveyStrength.x,surveyStrength.y,smoothstep(surveyFade.z,surveyFade.w,distance_m));
	return mix(base,photo,weight);
}
