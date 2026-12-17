// Opaque architectural glass only. WebGL2, dimensions in metres. Keep the
// reflection in world space and the room and window dressing in the opening.
export const roomShader = `
uniform sampler2D roomA,roomB;
uniform vec3 windowSun;
vec3 streetWindow(vec2 uv,vec2 opening,vec3 eye,vec3 face,float seed,float dark,float footprint,bool shop){
  vec3 V=eye*mat3(viewMatrix),N=face*mat3(viewMatrix);
  vec3 T=normalize(vec3(N.z,0.,-N.x));
  float facing=clamp(dot(V,N),.003,1.);
  vec3 dir=vec3(-dot(V,T),-V.y,facing);
  vec2 offset=(uv-.5)*opening;
  // Intersect the ray with the first side, floor, ceiling or back wall.
  // The panorama was taken inside the room, set back from the glass.
  vec2 extent=max(opening*.62,vec2(1.82,1.53));
  float depth=3.21+1.63*seed;
  vec2 t=(extent-sign(dir.xy)*offset)/max(abs(dir.xy),vec2(.0001));
  vec3 hit=vec3(offset,-depth*.46)+dir*min(min(t.x,t.y),depth/facing);
  vec2 inside=sphereUv(normalize(hit));
  // Sample explicit mips. A wrap in azimuth or a neighbouring closed
  // shutter must not pollute the screen derivatives at oblique angles.
  float lod=log2(max(1.,footprint*136.));
  float roll=fract(seed*7.73);
  vec3 room;
  if(roll<.5){
    // Aim at the studio's furniture, away from the overexposed patio.
    inside.x+=mix(-.38,.27,step(.25,roll))+.13*(seed-.5);
    room=textureLod(roomA,inside,lod).rgb*1.85;
  }else{
    inside.x+=mix(-.35,.22,step(.75,roll))+.21*(seed-.5);
    room=textureLod(roomB,inside,lod).rgb*.46;
  }
  float lit=smoothstep(.51,.54,seed);
  float activity=shop?.59+.41*lit:lit;
  vec3 light=mix(vec3(.62,.73,.82),vec3(1.54,.93,.48)*activity+.018,dark);
  room=(room+.023)*light;
  room+=vec3(.122,.056,.019)*activity*dark;

  // Drapes and roller shades hang just behind the glass. At grazing
  // angles the reveal occludes the view before the far wall is visible.
  vec2 behind=offset+.085*dir.xy/facing;
  vec2 reveal=.5*opening-abs(behind);
  float inset=smoothstep(-.01,.092,min(reveal.x,reveal.y));
  if(!shop){
    float fade=1.-smoothstep(.012,.06,footprint);
    float hem=(.5-.37*smoothstep(.23,.49,seed)*(1.-smoothstep(.52,.78,seed)))*opening.y;
    float blind=smoothstep(hem-.021,hem+.021,behind.y);
    float pleat=.72+fade*(.18*cos(behind.x*39.+seed*7.)+.064*cos(behind.x*78.));
    float slat=.77+fade*.14*cos(behind.y*109.);
    float gather=opening.x*(.09+.13*roll);
    float curtain=smoothstep(.5,.69,seed)*(1.-smoothstep(gather-.048,gather+.012,reveal.x));
    vec3 linen=vec3(.43,.38,.31)*light;
    room=mix(room,linen*slat,blind*.84);
    room=mix(room,linen*pleat,curtain*.94);
  }
  room*=.24+.76*inset;
  // Cool grazing reflections, amber horizon at low sun, direct glint
  // only where the reflected direction actually meets the sun.
  vec3 ray=reflect(-V,N);
  vec3 outside=textureLod(surroundings,sphereUv(ray),lod+.48).rgb;
  float daylight=1.-dark;
  float sunset=(1.-smoothstep(.03,.39,windowSun.y))*daylight;
  vec3 horizon=mix(vec3(.27,.45,.69),vec3(.99,.49,.23),sunset);
  vec3 sky=mix(vec3(.029,.057,.12),horizon,daylight);
  outside=mix(outside*(.07+.93*daylight),sky,.18+.44*smoothstep(-.06,.41,ray.y));
  float f=1.-facing;
  float fresnel=.16+.61*f*f*f*f;
  float spec=max(0.,dot(ray,windowSun));
  vec3 glint=vec3(1.,.82,.61)*daylight*(.18*pow(spec,24.)+1.52*pow(spec,512.));
  return mix(room,outside,fresnel)+glint;
}
`

// Batch.quad emits ABC, ACD. A shopfront may start on an upright and
// a window box on a sill. Recover both from the same six-vertex layout.
export const paneVertex = `
int corner=gl_VertexID%6;
paneCoord=vec2(corner==2||corner>=4?1.:0.,corner==1||corner==2||corner==4?1.:0.);
paneVariant=fract(float(gl_VertexID/6)*.618034+.27);
`
export const paneFragment = `
vec2 dxUV=dFdx(paneCoord),dyUV=dFdy(paneCoord);
vec3 dxP=-dFdx(vViewPosition)*mat3(viewMatrix);
vec3 dyP=-dFdy(vViewPosition)*mat3(viewMatrix);
float jac=dxUV.x*dyUV.y-dxUV.y*dyUV.x;
float inv=(jac<0.?-1.:1.)/max(.0000000001,abs(jac));
vec3 U=(dxP*dyUV.y-dyP*dxUV.y)*inv;
vec3 W=(dyP*dxUV.x-dxP*dyUV.x)*inv;
bool swapAxes=abs(U.y)>abs(W.y);
vec3 upright=swapAxes?U:W;
vec2 measure=vec2(length(swapAxes?W:U),length(upright));
float footprint=max(length(dxUV),length(dyUV));
if(abs(upright.y)>.2 && measure.x>.2){
  float sy=upright.y<0.?-1.:1.;
  float sx=(gl_FrontFacing?-1.:1.)*(swapAxes?-1.:1.)*sy;
  vec2 uv=.5+((swapAxes?paneCoord.yx:paneCoord)-.5)*vec2(sx,sy);
  vec3 base=vec3(.06,.12,.18)*(.88-.79*night)+vec3(.31,.161,.077)*night*(.38+.62*paneVariant);
  if(footprint<.16){
    vec3 furnished=streetWindow(uv,measure,normalize(vViewPosition),normal,paneVariant,night,footprint,true);
    base=mix(furnished,base,smoothstep(.055,.16,footprint));
  }
  vec2 inset=min(uv,1.-uv)*measure;
  float edge=smoothstep(0.,.077,min(inset.x,inset.y));
  float shade=1.-.39*smoothstep(.78,1.,uv.y);
  outgoingLight=outgoingLight*.37+base*shade*(.54+.46*edge);
}
#include <opaque_fragment>
`
