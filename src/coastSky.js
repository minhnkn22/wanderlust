// A single family of clean, sky-only domes supplies all mapped scenes.
// Avoid a derivative discontinuity where atan wraps by sampling these
// distant panoramas at a fixed LOD. Heading is clockwise from +Z to +X.
export const skyRadiance = `
   float yaw=atan(d.x,d.z)-atan(sun.x,sun.z);
   float lift=asin(clamp(d.y,-1.,1.));
   vec2 uv=vec2(.5-yaw/6.283185,lift);
   float phase=max(0.,dot(d,sun));
   float glow=exp(-dist*9.);
   vec3 capture=panorama(yaw,max(lift,0.),sun.y,dusk,day);
   // Thin aerosol layer. Keep the antisolar arch cooler than the lit west.
   float horizon=exp(-max(0.,lift)*8.);
   float forward=pow(phase,5.);
   float rim=exp(-abs(lift-.077)*13.);
   vec3 air=mix(vec3(.55,.686,.84),mix(vec3(.54,.388,.377),vec3(1.,.498,.224),forward),dusk);
   capture=mix(capture,air*(.047+.953*day),horizon*(.32+.19*forward));
   capture+=vec3(.14,.057,.032)*rim*dusk*(1.-forward)*day;
   // The corona softens in the same terrain shadow as the car.
   float solar=smoothstep(-.012,.035,sun.y)*skyVisibility;
   float disk=1.-smoothstep(.0037,.0057,dist);
   capture+=mix(vec3(1.,.92,.797),vec3(1.,.636,.32),dusk)*solar*
     (disk*19.+1.3*exp(-dist*27.)+.285*glow+.08*forward);
   vec3 moonDir=normalize(vec3(-.84,.37,.38));
   float md=distance(d,moonDir);
   capture+=vec3(.49,.65,.91)*smoothstep(.01,.08,d.y)*(1.-day)*
     (1.-smoothstep(.005,.0063,md)+exp(-md*13.)*.15);
   c=mix(vec3(.06,.052,.052)*day,capture,smoothstep(-.075,0.,d.y));
   c=mix(c,horizonWater(d,sun,day,dusk),smoothstep(0.,.4,altitude)*(1.-smoothstep(-.004,.001,d.y)));
   gl_FragColor=vec4(c,1.);
`
