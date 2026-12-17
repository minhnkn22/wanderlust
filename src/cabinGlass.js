import * as T from 'three'

// The reflected ray is local to the vehicle. Intersect the brow and vent,
// illuminated ribbon, and physical screen instead of painting details on
// window UVs. Sample the original sky cube for rays escaping the cabin.
const vertexShader = `
#include <common>
#include <shadowmap_pars_vertex>
varying vec3 eyeRay, glassN;
varying vec2 st;
void main(){
  #include <beginnormal_vertex>
  #include <defaultnormal_vertex>
  #include <begin_vertex>
  #include <project_vertex>
  #include <worldpos_vertex>
  #include <shadowmap_vertex>
  eyeRay = (vec4(mvPosition.xyz,0.)*viewMatrix).xyz;
  glassN = (vec4(transformedNormal,0.)*viewMatrix).xyz;
  st = uv;
}
`
const fragmentShader = `
#include <common>
#include <bsdfs>
#include <lights_pars_begin>
#include <shadowmap_pars_fragment>
#include <shadowmask_pars_fragment>
uniform mat4 carInverse, panelFromCabin;
uniform vec2 screenSize;
uniform vec3 localEye, carSun;
uniform vec4 lightCycle;
uniform samplerCube outside;
uniform sampler2D displayMap;
uniform float density;
varying vec3 eyeRay, glassN;
varying vec2 st;
float interval(float p, float a, float b, float s) {
  return smoothstep(a-s,a+s,p)*(1.-smoothstep(b-s,b+s,p));
}
float dirt(vec2 p) {
  vec3 h=fract(vec3(p.xyx)*vec3(.1031,.1030,.0973));
  h+=dot(h,h.yxz+33.33);
  return fract((h.x+h.y)*h.z);
}
void main(){
  vec3 world = normalize(eyeRay);
  vec3 n = normalize(glassN);
  vec3 reflected = reflect(world,n);
  vec3 ray = mat3(carInverse)*reflected;
  vec3 point = localEye + mat3(carInverse)*eyeRay;
  float incidence = 1.-clamp(abs(dot(world,n)),0.,1.);
  float fresnel = .041+.68*pow(incidence,5.);
  float day=lightCycle.x, dusk=lightCycle.y;
  float direct=lightCycle.z*getShadowMask();
  float facing=max(0.,dot(mat3(carInverse)*world,carSun));
  vec3 warm=mix(vec3(1.,.975,.93),vec3(1.,.58,.27),dusk);
  vec3 radiance=vec3(0.);
  // Only the opposite window and roof see the sky directly.
  float skyT=max(0.,(1.71-point.y)/max(ray.y,.001));
  vec3 roof=point+skyT*ray;
  float roofA=step(.01,ray.y)*interval(roof.x,-.75,.75,.06)*interval(roof.z,-.365,1.27,.085);
  float dx=ray.x<0.?-.9:.9;
  float sideT=(dx-point.x)*sign(ray.x)/max(abs(ray.x),.001);
  vec3 sidePoint=point+ray*sideT;
  float sideA=step(.12,sideT)*interval(sidePoint.y,1.02,1.63,.054)*interval(sidePoint.z,-.83,1.32,.064);
  sideA *= 1.-interval(sidePoint.z,.345,.53,.036);
  vec3 sky=textureCube(outside,reflected,2.).rgb;
  radiance+=min(sky,vec3(1.4))*(.13*roofA+.34*sideA);
  // Parallax at the matte dashboard, defroster and shadowed speaker grille.
  float h=max(0.,point.y-1.069)/max(.001,-ray.y);
  vec3 dash=point+h*ray;
  float brow=step(.005,h)*interval(dash.x,-.895,.895,.027)*interval(dash.z,-1.37,-.665,.047);
  float grille=interval(dash.x,-.75,.75,.023)*interval(dash.z,-1.264,-1.145,.009);
  float vent=interval(dash.x,-.756,.756,.016)*interval(dash.z,-1.128,-1.096,.006);
  float bead=exp(-abs(dash.z+.694+.042*dash.x*dash.x)*125.);
  radiance+=brow*(.94-.46*grille-.84*vent+.42*bead)*
    (vec3(.056,.069,.082)*day+warm*direct*(.185+.42*max(0.,carSun.y)));
  // The touchscreen reflection uses the actual map and night palette.
  vec3 origin=(panelFromCabin*vec4(point,1.)).xyz;
  vec3 toScreen=mat3(panelFromCabin)*ray;
  float d=origin.z/max(.001,-toScreen.z);
  vec2 screenUV=(origin.xy+d*toScreen.xy)/screenSize+.5;
  float screen=step(.01,d)*step(.001,-toScreen.z)*interval(screenUV.x,0.,1.,.05)*interval(screenUV.y,0.,1.,.05);
  radiance+=texture2D(displayMap,clamp(screenUV,.0,1.),2.).rgb*screen*.38;
  float toTrim=(-.638-point.z)*sign(ray.z)/max(.001,abs(ray.z));
  vec2 hit=point.xy+toTrim*ray.xy;
  float ribbon=exp(-abs(hit.y-1.024)*182.)*step(.02,toTrim)*interval(hit.x,-.77,.77,.02);
  radiance+=vec3(1.,.12,.028)*ribbon*(.36-.26*day);
  float alpha;
  vec3 tint;
  #ifdef WIND_SCREEN
    float band=smoothstep(.775,1.,st.y);
    float dist=min(min(st.x,1.-st.x)*1.72,min(st.y,1.-st.y));
    vec2 cell=st*vec2(294.,178.);
    cell.x+=mod(floor(cell.y),2.)*.5;
    float dots=length(fract(cell)-.5);
    float frit=1.-smoothstep(.003,.04,dist+.045*dots);
    alpha=.009+.156*band+.61*fresnel+.86*frit;
    tint=mix(mix(vec3(.066,.118,.118),vec3(.009,.047,.055),band)*(.21+.79*day),vec3(.004),frit);
    // Sunlight scatters on faint wipe residue at glancing angles. Stable
    // glass-space grain fades with clouds and in moving tree shadows.
    vec2 pane=vec2(point.x,(point.y-1.024)*1.619);
    float arc=length(pane-vec2(-.792,.014));
    float micro=.54+.24*sin(arc*421.)+.22*dirt(floor(pane*292.));
    float haze=pow(facing,16.)*.034+pow(facing,86.)*.078;
    float sweep=interval(arc,.198,.917,.006);
    radiance+=warm*direct*haze*(.45+.84*micro-.46*sweep)/fresnel;
    radiance*=1.-frit;
  #else
    bool roofGlass=density>.25;
    alpha=roofGlass ? density+.27*fresnel : .032+.12*density+fresnel*.68;
    tint=(roofGlass ? vec3(.014,.032,.042) : vec3(.018,.052,.062))*(.23+.77*day);
    radiance+=warm*direct*.16*pow(facing,28.);
  #endif
  float a=min(.975,alpha);
  gl_FragColor=vec4(tint+min(radiance*fresnel,vec3(.095))/a,a);
  #include <colorspace_fragment>
}
`

export function cabinPane(isFront, source, shared) {
  const material = new T.ShaderMaterial({
    lights: true,
    vertexShader,
    fragmentShader,
    uniforms: {
      ...T.UniformsUtils.clone(T.UniformsLib.lights),
      ...shared,
      density: {
        get value() {
          return source.opacity
        },
      },
    },
    transparent: true,
    depthWrite: false,
    side: isFront ? T.DoubleSide : T.FrontSide,
    forceSinglePass: true,
    defines: isFront ? { WIND_SCREEN: 1 } : {},
  })
  return material
}
