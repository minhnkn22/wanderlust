import * as T from 'three'
import { beachMap, beachShader, tideShader } from './tide'
import { seaPhase, limitedWave } from './swell'
import { oceanShader } from './ocean'
import { seaWind } from './weather'
import lace from './assets/spindrift.webp?inline'
import sand from './assets/damp_beach_sand.webp?inline'
function repeating(file) {
  const map = new T.TextureLoader().load(file)
  map.wrapS = map.wrapT = T.RepeatWrapping
  map.anisotropy = 4
  return map
}
const ripples = repeating(lace),
  bottom = repeating(sand)
bottom.colorSpace = T.SRGBColorSpace

// Both opaque surfaces shade the last few centimetres of water alike.
// Both already bind the same damp sand scan. Advect its fine mottling with
// the wash without adding another sampler to the terrain material.
export const swashShader = `
 vec3 swashEdge(sampler2D sand,vec3 base,vec2 p,float depth,float phase,float t,vec3 light,
                float cloud,vec3 eye,vec2 dx,vec2 dy){
   vec2 uv=p*.19+vec2(-.009,.046)*t+vec2(.02,.06)*sin(phase);
   float grain=textureGrad(sand,uv,dx*.19,dy*.19).r;
   float froth=smoothstep(.124,.177,grain);
   float incoming=smoothstep(-.8,.55,-sin(phase));
   float front=depth+.115*(froth-.42);
   float bubbles=froth*(.37+.55*incoming)*smoothstep(-.085,.035,front);
   float sunset=1.-smoothstep(.07,.46,light.y);
   vec3 sky=mix(vec3(.39,.59,.85),vec3(.99,.57,.28),sunset);
   vec3 film=mix(vec3(.14,.119,.095),sky,.17+.34*pow(1.-clamp(eye.y,0.,1.),4.));
   vec3 white=mix(vec3(.86,.94,1.),vec3(1.,.82,.64),sunset);
   vec3 wash=mix(film,white,bubbles)*mix(vec3(1.),vec3(.52,.64,.78),cloud);
   return mix(wash,base,smoothstep(.008,.13,abs(front)));
 }`
export function breakers(material) {
  Object.assign(material.uniforms, {
    wader: { value: new T.Vector4() },
    hulls: { value: [new T.Vector4(), new T.Vector4()] },
    seaWind,
    beachMap: { value: beachMap },
    ripples: { value: ripples },
    bottom: { value: bottom },
  })
  material.vertexShader =
    tideShader +
    oceanShader +
    seaPhase +
    limitedWave +
    `
 varying vec3 w, waterLocal;
 varying float crestHeight;
 uniform float time,seaWind;
 uniform vec4 shore;
 void main(){
   w=(modelMatrix*vec4(position,1.)).xyz;
   float datum=w.y;
   float q=shoreline(w.xz,dot(shore.xy-w.xz,shore.zw));
   w.y-=coastDrop(w.x);
   // District water polygons have a separate datum and zero shore vector.
   float waterMask = length(shore.zw)*smoothstep(-10.,-4.,q);
   // Limit waves to the existing road-safe envelope. The shoe and board
   // contact equations over the detailed beach strip are unchanged.
   crestHeight=waterMask*safeSurge(w.y,waveHeight(w.xz,q,time,seaWind));
   w.y+=crestHeight;
   // Preserve centimetre slopes even at six-digit world coordinates.
   waterLocal=mat3(modelMatrix)*position;
   waterLocal.y+=w.y-datum;
   // Keep large survey coordinates out of the projection multiplication.
   vec4 cameraPoint=modelViewMatrix*vec4(position,1.);
   cameraPoint.xyz+=viewMatrix[1].xyz*(w.y-datum);
   gl_Position=projectionMatrix*cameraPoint;
 }`
  material.fragmentShader =
    tideShader +
    oceanShader +
    beachShader +
    seaPhase +
    swashShader +
    `
 varying vec3 w, waterLocal;
 varying float crestHeight;
 uniform vec4 wader,hulls[2];
 uniform sampler2D bottom;
 uniform vec4 shore;
 uniform vec3 sun;
 uniform float day,dusk,time,seaWind;
 void main(){
   vec2 p=w.xz;
   float viewDist=distance(cameraPosition,w);
   vec3 eye=normalize(cameraPosition-w);
   float q=shoreline(p,dot(shore.xy-p,shore.zw));
   float tidal=coastRange(p)*length(shore.zw);
   float local=tidal;
   float depth=mix(3.,max(0.,w.y-beachFloor(p)),local);
   float beachFactor=beachWeight(p);
   depth=mix(depth,clamp(.093*q+1.12*smoothstep(0.,7.,q)+crestHeight,.01,3.68),beachFactor);
   local=max(local,beachFactor);
   // From the broad shelf to a mapped cove. Refract broken foam lines over
   // irregular bars, keeping the measured Malibu waterline phase unchanged.
   float exposure=seaState.x, rocks=seaState.y, sediment=seaState.z, cold=seaState.w;
   vec2 lattice=mat2(.963,.27,-.27,.963)*p;
   vec3 bar=vec3(.5);
   if(fineWater>.5)bar=texture2D(ripples,p*mat2(.0037,-.0029,.0029,.0037)+time*vec2(.0006,.0004)).rgb;
   float coastQ=q+(bar.r-.5)*(11.+9.*rocks)*(1.-local);
   float phase=surgePhase(p,coastQ,time);
   float crest=cos(phase);
   float rise=swellSet(p,time);
   float belt=length(shore.zw)*smoothstep(-13.,-2.,coastQ)*(1.-smoothstep(30.,72.,coastQ))*(1.-smoothstep(220.,530.,viewDist));
   vec2 drift=vec2(.051,time*.31);
   vec2 transport=lattice+drift+vec2(.22,.48)*sin(phase)*belt;
   vec3 field=texture2D(ripples,transport*vec2(.068,.103)).rgb;
   vec3 lace=texture2D(ripples,transport*.296+field.rb*.054+vec2(-.036,.082)*time).rgb;
   vec3 small=texture2D(ripples,lattice*.852+.071*field.rg+vec2(.03,.16)*time).rgb;
   float a=field.r,b=lace.r;
   // Broad wave slopes include shoaling. Capillary detail moves in a
   // second direction and softens at grazing angles and at distance.
   vec3 gradient=cross(dFdx(waterLocal),dFdy(waterLocal));
   vec3 slope=dot(gradient,gradient)>1.e-18?normalize(gradient):vec3(0.,1.,0.);
   if(slope.y<0.)slope=-slope;
   // Swell crossing a second set loses its regular specular stripes.
   float crossWave=sin(dot(p,vec2(.091,-.068))+time*.71);
   float driftPhase=1.84*(bar.r-.5)+crossWave*.91;
   vec2 deep=vec2(.058,.227)*.246*cos(dot(p,vec2(.058,.227))+time*1.29+driftPhase)
            +vec2(-.137,.396)*.132*cos(p.y*.396-p.x*.137+time*1.57-driftPhase);
   // Several scales of cross-swell add shape from a bluff. Use analytic
   // slopes far away, where the animated mesh is too coarse for highlights.
   float broad=cos(dot(p,vec2(.089,-.035))+time*.91+bar.g*.97);
   vec2 roll=deep+vec2(.022,-.009)*broad;
   vec2 n0=mix(-roll,slope.xz,(.42*belt+.13)*(1.-smoothstep(25.,116.,viewDist)));
   float fine=1.-smoothstep(46.,172.,viewDist);
   vec2 micro=(vec2(field.b,lace.b)-.5)*vec2(.258,.41)+
               (vec2(small.b,small.r)-.5)*vec2(.186,.266)*fine;
   vec3 chop=vec3(.5);
   if(fineWater>.5){
     chop=texture2D(ripples,lattice*mat2(.016,.025,-.034,.015)+vec2(.013,-.021)*time+bar.rg*.2).rgb;
     micro+=vec2(chop.b-.5,.53*(chop.r-.5)-.25*(bar.r-.5))*.31;
   }
   vec2 feet=p-wader.xy;
   float wake=(1.-smoothstep(.21,1.34,length(feet)))*wader.z;
   float ring=length(feet)*29.-time*6.31-wader.w*1.88;
   micro+=feet/max(length(feet),.031)*.124*sin(ring)*wake;
   float wind=.68+.74*exposure+.69*seaWind;
   vec3 n=normalize(vec3(n0.x,1.,n0.y)+vec3(micro.x,0.,micro.y)*wind*(.41+.59*smoothstep(.0,.41,depth)));
   // Smooth distant swells from an elevated viewpoint. Avoid shading
   // the curved far clip extension as if it were an actual wave.
   n=normalize(mix(n,normalize(vec3(micro.x*.83,1.,micro.y*.78)),smoothstep(210.,665.,viewDist)));
   vec3 r=reflect(-eye,n);
   float glancing=pow(1.-clamp(dot(eye,n),0.,1.),4.);
   float yaw=atan(r.x,r.z)-atan(sun.x,sun.z);
   float lift=asin(clamp(r.y,.0,1.));
   vec3 skyColor=min(vec3(2.5),panorama(yaw,lift,sun.y,dusk,day,moonYaw(r)));
   skyColor=mix(skyColor,vec3(.32,.419,.52),cover);
   float waveFace=smoothstep(-.26,.4,crestHeight);
   float shallow=belt*(1.-smoothstep(3.,48.,coastQ));
   vec3 offshore=mix(vec3(.004,.068,.106),vec3(.009,.044,.086),cold);
   vec3 shelf=mix(vec3(.01,.195,.218),vec3(.069,.152,.145),sediment);
   vec3 teal=mix(offshore,shelf,.14+.25*a+.25*waveFace+.14*bar.r);
   teal*=.6+.38*chop.g+.35*bar.b;
   vec3 litBank=mix(vec3(.017,.255,.244),vec3(.086,.167,.136),sediment);
   teal=mix(teal,litBank*(.52+.39*a+.57*waveFace),shallow);
   teal*=mix(vec3(1.),vec3(.53,.62,.73),cover);
   // Beer-Lambert transmission over the sand. The red channel is absorbed first.
   vec2 bedUV=(p+n.xz*depth*.56)*.146;
   vec3 grains=texture2D(bottom,bedUV).rgb;
   float travel=depth/max(.42,dot(n,eye));
   vec3 trans=exp(-vec3(2.35,1.42,1.08)*travel);
   vec3 seabed=grains*vec3(1.43,1.61,1.69)*(.86+.38*small.r)*(1.-cover*.49);
   // Wind stretches small caustic cells across the bed. Suppress
   // high frequencies at distance and under the opaque part of the swell.
   float caustic=1.-smoothstep(.01,.104,abs(lace.r-field.g+.22*(small.r-.5)));
   seabed*=1.+.55*caustic*(1.-cover)*(1.-smoothstep(14.,49.,viewDist))*smoothstep(.05,.63,depth);
   vec3 body=mix(teal,seabed,trans);
   float rim=smoothstep(.48,.95,crest)*smoothstep(.08,.35,depth)*belt;
   body+=vec3(.017,.125,.094)*rim*(.36+.64*max(0.,dot(eye,-sun)))*(1.-cover);
   // Suspended sand catches light on the submerged bar. Kelp beds
   // interrupt the bright water at exposed rocky sites. Use the
   // existing coarse wave field so this also runs on integrated GPUs.
   float bankLight=smoothstep(2.,14.,coastQ)*(1.-smoothstep(19.,54.,coastQ));
   float pool=bankLight*belt*(1.-cover)*(.35+.65*waveFace);
   float reefShade=rocks*smoothstep(.54,.79,bar.r+.18*field.b)*pool;
   body+=pool*vec3(.002,.139,.129)*(1.-.58*sediment);
   body*=1.-reefShade*vec3(.37,.56,.65);
   float fresnel=.021+mix(.55,.44,shallow)*glancing;
   vec3 col=mix(body,skyColor*.77,fresnel);
   col=mix(col,skyColor*.56,smoothstep(103.,950.,viewDist)*.35);
   float ray=clamp(dot(r,sun),0.,1.);
   float scatter=max(.0003,fwidth(ray));
   float glitter=pow(ray,1./(.00031+scatter*.14))/(1.+scatter*83.);
   float direct=pow(1.-cover,2.)*smoothstep(-.02,.06,sun.y);
   vec3 solar=mix(vec3(1.,.95,.82),vec3(1.,.534,.208),dusk)*direct;
   col+=solar*(.18*pow(ray,39.)+.57*pow(ray,280.)+glitter*(7.1+3.*small.b));
   // A breaking lip sheds irregular networks of bubbles. Their trailing
   // edge decays through the backwash instead of staying locked to the crest.
   float cells=.39*field.g+.31*lace.g+.15*small.g;
   float noise=.48*field.r+.33*lace.r+.19*small.r;
   float train=smoothstep(.12,.9,cos(phase-.77)+.73*(noise-.5));
   float top=smoothstep(.57,1.18,crest+.62*(noise-.5)+.16*(rise-.8));
   float brk=(top+.57*train)*smoothstep(.025,.55,depth)*(1.-smoothstep(9.,24.,q));
   float front=1.-smoothstep(.025,.25+.19*noise,depth);
   float surge=1.-smoothstep(.018,.095+.095*noise,depth);
   surge*=.39+.65*smoothstep(.23,.97,noise+cells);
   float laceLine=smoothstep(.46,.89,noise+.63*cells);
   float froth=smoothstep(.53,1.04,noise+.55*cells+.56*brk+.31*front);
   float foam=clamp(froth*(.22+.44*train+.33*top+.34*front)+.26*laceLine+.67*surge,0.,.975);
   foam*=belt*(1.-smoothstep(13.,32.,q));
   foam+=wake*.23*smoothstep(.4,1.,sin(ring+noise));
   foam+=smoothstep(.66,.98,noise+cells*.25)*seaWind*.38;
   // Separated whitecaps with an advected wake. Never use q for deep
   // water streaks: it saturates offshore and would repeat as a flat band.
   float comb=cos(dot(p,vec2(.113,.26))+time*1.44+field.g*1.26+bar.r*2.3);
   float caps=smoothstep(.77,1.,comb)*smoothstep(.59,.96,noise+.39*cells+.32*(chop.g-.5));
   foam+=caps*(.25+.58*exposure+.37*seaWind)*smoothstep(6.,24.,q)*(1.-smoothstep(190.,570.,viewDist));
   float broken=smoothstep(.29,.8,.43*bar.r+.36*noise+.26*rise);
   float fold=cos(phase*.76+.86*field.g+.89*bar.b);
   float shoal=smoothstep(3.,9.,coastQ)*(1.-smoothstep(24.,48.,coastQ));
   float spilling=smoothstep(.49,.97,fold+.51*(noise-.5))*shoal;
   float whitewater=top*(1.-smoothstep(13.,30.,coastQ))+.79*spilling;
   float impact=smoothstep(.27,.87,noise+.32*rise)*rocks*(1.-smoothstep(1.,18.,coastQ));
   foam+=belt*broken*((.25+.66*exposure)*whitewater+.79*impact)*smoothstep(.028,.24,depth);
   // Short veils of blown spray follow a crest as it peels and dissipates.
   float streak=sin(phase-.65+.63*lace.b);
   float spray=pow(max(0.,1.-abs(streak)),3.)*smoothstep(.19,.8,noise+.2*small.b);
   float plume=broken*spray*belt*(whitewater+.68*impact)*(.24+seaWind*.66+.31*exposure);
   foam+=plume;
   col+=solar*.21*plume;

   vec3 white=mix(vec3(.72,.89,.94),vec3(1.23,1.24,1.16),small.b);
   white*=mix(vec3(1.),vec3(1.,.817,.635),dusk)*mix(vec3(1.),vec3(.52,.64,.78),cover);
   // A crest runs up the beach as a broken sheet. Leave islands of bubbles
   // on the return, opening windows onto the sand and reflected sky.
   float swash=tidal*(1.-smoothstep(.23,.95,depth));
   if(swash>0.){
     float incoming=smoothstep(-.8,.55,-sin(phase));
     float frothy=smoothstep(.39,.83,noise+.74*cells+.11*incoming);
     foam*=mix(1.,(.12+.74*frothy)*(.42+.58*incoming),swash);
   }
   col=mix(col,white*(.69+.38*lace.r),min(foam,1.));
   // A thin, less opaque leading edge dissolves into wet sand.
   col=mix(seabed*.55+col*.21,col,mix(1.,smoothstep(.002,.041+.035*noise,depth),local));
   vec2 dx=dFdx(waterLocal.xz),dy=dFdy(waterLocal.xz);
   if(tidal>0. && depth<.24)
     col=mix(col,swashEdge(bottom,col,p,depth,phase,time,sun,cover,eye,dx,dy),tidal);
   col*=1.-.67*wake*(1.-smoothstep(.12,.54,length(feet)));
   // Project the reflected hull and sails into the rippled surface. The
   // direction is relative to the eye so the highlight follows an orbit.
   for(int i=0;i<2;i++){
     vec4 boat=hulls[i];
     if(boat.z<=0.)continue;
     vec2 rayBoat=boat.xy-cameraPosition.xz;
     vec2 dir=rayBoat/max(1.,length(rayBoat));
     vec2 offset=(p-boat.xy)/boat.z;
     float across=dot(offset,vec2(-dir.y,dir.x));
     float spread=dot(offset,-dir);
     float beam=1.64+4.14*abs(dot(vec2(cos(boat.w),-sin(boat.w)),vec2(-dir.y,dir.x)));
     float shade=length(vec2(across/beam,spread*.38));
     col*=1.-.88*(1.-smoothstep(.48,1.64,shade+.37*(field.r-.5)));
     if(spread>0.&&spread<49.){
        float taper=1.-spread/49.;
        float mask=1.-smoothstep(.27,1.,abs(across+(lace.b-.5)*(6.+spread*.32))/beam/max(.18,taper));
        col=mix(col,vec3(.62,.58,.51),mask*taper*.4*smoothstep(.28,.68,small.b));
     }
   }
   vec2 pier=mat2(.875,.483,-.483,.875)*(p-vec2(-16281.63,-2922.66));
   float width=pier.y>180.?17.:5.6;
   col*=.41+.59*smoothstep(width-1.,width+4.,abs(pier.x)+max(0.,pier.y-222.)+max(0.,-pier.y)+a*1.2);
   // Reflections of the narrow repeating piles break up with the waves.
   if(pier.y>17.&&pier.y<183.&&abs(pier.x)<20.){
     vec2 toward=mat2(.875,.483,-.483,.875)*eye.xz;
     float run=(abs(pier.x)-5.45)/max(.15,toward.x*sign(pier.x));
     float post=abs(mod(pier.y-toward.y*run+.5+(b-.5)*(.16+abs(run)*.52),5.)-2.5);
     col*=1.-.34*(1.-smoothstep(.075,.32,post))*(1.-smoothstep(.5,10.,abs(run)));
   }
   float path=pow(max(0.,dot(r,moonDir)),69.);
   vec3 night=col*vec3(.026,.049,.082)+vec3(.001,.004,.013);
   night+=vec3(.29,.44,.64)*path*(1.-cover);
   col=mix(night,col,day);
   float haze=smoothstep(185.-cover*150.,757.-cover*366.,viewDist);
   vec3 distanceWater=horizonWater(-eye,sun,day,dusk);
   col=mix(col,distanceWater,haze);

   gl_FragColor=vec4(col,1.);
   #include <colorspace_fragment>
 }`
}
