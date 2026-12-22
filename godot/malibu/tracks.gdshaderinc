// The bounded step history lives on the terrain itself. No decal draw,
// floating sole on steep slopes, or extra texture sampler.
uniform vec4 steps[24];
uniform int step_count;
uniform float step_time;
uniform vec4 step_bounds;
float impressions(vec2 pos,float pixel,float wet){
	float mark=0.;
	if(step_count>0 && all(greaterThanEqual(pos,step_bounds.xy)) && all(lessThanEqual(pos,step_bounds.zw))){
		for(int i=0;i<step_count;i++){
			vec4 stamp=steps[i];
			vec2 dp=pos-stamp.xy;
			if(dot(dp,dp)>.028) continue;
			float c=cos(stamp.z),s=sin(stamp.z);
			vec2 local=vec2(dot(dp,vec2(c,-s))*sign(stamp.w),dot(dp,vec2(-s,-c)));
			float y=local.y;
			float x=local.x+.011*y-.012*exp(-520.*(y+.03)*(y+.03));
			// Rounded sandal with a narrower heel and a shallow waist.
			float width=.042+.012*smoothstep(-.06,.045,y)-.006*exp(-630.*(y+.024)*(y+.024));
			float edge=length(vec2(x,y-clamp(y,-.09,.078)))-width;
			float fade=1.-smoothstep(.2,1.,(step_time+1.-abs(stamp.w))/mix(36.,4.,wet));
			float sole=1.-smoothstep(-.009-pixel,.003+pixel,edge);
			float rim=1.-smoothstep(.002,.011+pixel,abs(edge-.004));
			mark+=fade*(sole*.39-.078*rim);
		}
	}
	return clamp(mark,-.14,.65);
}
