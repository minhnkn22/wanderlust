// Screen-space reflections on level pavement. March reflected eye rays
// in reciprocal depth and retain the physical sky reflection on misses.
export const puddles = `
uniform mat4 worldFromEye;
uniform float wetRoad;
vec3 pavementLight(vec3 color,vec2 uv,float z){
   vec3 q=vec3((uv*2.-1.)*fovScale,-1.);
   vec3 world=(worldFromEye*vec4(q*z,1.)).xyz;
   if(abs(world.y-.009)>.037)return color;
   vec3 n=vec3(worldFromEye[0].y,worldFromEye[1].y,worldFromEye[2].y);
   float slope=-dot(q,n);
   if(slope<.008)return color;
   vec3 r=reflect(q,n);
   if(r.z>-.08)return color;
   vec3 grain=waterHash(floor(world.xz*24.));
   vec2 st=world.xz*.61;
   vec2 f=fract(st); f=f*f*(3.-2.*f);
   vec2 i=floor(st);
   float low=mix(mix(waterHash(i).x,waterHash(i+vec2(1.,0.)).x,f.x),
                 mix(waterHash(i+vec2(0.,1.)).x,waterHash(i+1.).x,f.x),f.y);
   float pool=smoothstep(.31,.65,low+.13*(grain.x-.5));
   vec2 distortion=(grain.yz-.5)*vec2(.009,.023)*(1.12-pool*.73);
   vec2 target=(r.xy/(-r.z)/fovScale)*.5+.5+distortion;
   float weight=(.145+.315*pool)*wetRoad*(1.-smoothstep(.19,.79,slope));
   if(weight<.015)return color;
   for(int j=1;j<=13;j++){
     float u=(float(j)-.18+.17*grain.z)/14.;
     vec2 at=mix(uv,target,u);
     if(any(lessThan(at,vec2(0.)))||any(greaterThan(at,vec2(1.))))break;
     float seen=zAt(at);
     float expected=z/(1.-u);
     if(seen>z+.17&&expected>seen-.055&&seen>expected*(.77-u*.48)){
       vec3 reflected=texture2D(inputColor,at).rgb;
       float cutoff=smoothstep(.0,.035,min(at.x,1.-at.x));
       return mix(color,min(reflected,vec3(3.))*.82,weight*cutoff);
     }
   }
   if(all(greaterThan(target,vec2(.0)))&&all(lessThan(target,vec2(1.)))){
     float sky=smoothstep(z*1.5,z*4.,zAt(target));
     float edge=smoothstep(0.,.085,min(min(target.x,1.-target.x),min(target.y,1.-target.y)));
     color=mix(color,min(texture2D(inputColor,target).rgb,vec3(1.))*.67,edge*sky*weight);
   }
   return color;
}
`
